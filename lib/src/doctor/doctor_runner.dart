import 'dart:io';
import 'dart:math';

import 'package:path/path.dart' as p;

import '../bundle/bundle_writer.dart';
import '../cli/console.dart';
import '../config/config.dart';
import '../discovery/file_classifier.dart';
import '../discovery/project_files.dart';
import '../util/package_lock.dart';
import '../util/paths.dart';
import 'bisect.dart';
import 'doctor_report.dart';
import 'leak_patterns.dart';
import 'order_probe.dart';

class DoctorOptions {
  DoctorOptions({
    required this.root,
    this.suspects = const [],
    this.maxVictims = 5,
    this.maxProbes = 60,
    this.output,
    this.json = false,
    this.seed,
    this.probeOrders,
    this.exclude = const [],
    this.verbose = false,
  });
  final String root;
  final List<String> suspects;
  final int maxVictims;
  final int maxProbes;
  final String? output;
  final bool json;

  /// Null when not given on the command line.
  final int? seed;
  final bool? probeOrders;
  final List<String> exclude;
  final bool verbose;
}

String _tail(String s, [int n = 20]) {
  final lines = s.trimRight().split('\n');
  return lines.sublist(max(0, lines.length - n)).join('\n');
}

Future<int> runDoctor(DoctorOptions o, Console c) =>
    withPackageLock(o.root, () => _runDoctor(o, c));

Future<int> _runDoctor(DoctorOptions o, Console c) async {
  final root = o.root;
  final cfg = Config.load(root);
  final project = loadProject(root,
      exclude: [...cfg.exclude, ...o.exclude], standaloneGlobs: cfg.standalone);
  final files = project.bundleable;
  final seedGiven = o.seed != null;
  final seed = o.seed ?? DateTime.now().millisecondsSinceEpoch % 1000000;
  c.line('Doctor: ${files.length} bundleable files, seed $seed');

  ensureIgnoreFiles(root);
  cleanBundleDir(root);
  final probe = OrderProbe(root, project.all);
  final orders = <OrderReport>[];
  OrderReport? baseline;
  // victim -> the order in which it failed
  final victimOrder = <String, List<String>>{};
  var inconclusive = false;
  String? note;

  try {
    if (o.suspects.isNotEmpty) {
      for (final s in o.suspects) {
        final f = posix(s).replaceFirst(RegExp(r'^(\./)?test/'), '');
        if (!project.all.contains(f)) {
          c.warn('suspect $f is not a test file');
        } else {
          victimOrder[f] = files;
        }
      }
    } else if (files.isNotEmpty) {
      c.line('Baseline: running ${files.length} files in sorted order');
      final base = await probe.ordered(files);
      baseline = OrderReport(
          'sorted', base.exitCode, base.failedFiles.toList()..sort());
      orders.add(baseline);
      for (final f in base.failedFiles) {
        victimOrder[f] = files;
      }
      if (!base.passed && base.failedFiles.isEmpty) {
        inconclusive = true;
        note =
            'The baseline failed without per-file data (for example a compile error).';
        c.error(_tail(base.stderrText));
      }
      final doProbe = o.probeOrders ?? seedGiven;
      if (base.passed && doProbe) {
        final reversed = files.reversed.toList();
        final shuffled = [...files]..shuffle(Random(seed));
        for (final e in {'reversed': reversed, 'shuffled': shuffled}.entries) {
          c.line('Order probe: ${e.key}');
          final r = await probe.ordered(e.value);
          orders.add(
              OrderReport(e.key, r.exitCode, r.failedFiles.toList()..sort()));
          for (final f in r.failedFiles) {
            victimOrder.putIfAbsent(f, () => e.value);
          }
        }
      } else if (base.passed) {
        note = 'No failures in the baseline.';
      }
    }

    final victims = <VictimReport>[];
    for (final v in victimOrder.keys.take(o.maxVictims)) {
      c.line('Victim $v: running alone');
      final alone = await probe.isolated(v);
      if (!alone.passed) {
        victims.add(VictimReport(
            file: v, failsAlone: true, patterns: _scan(root, [v])));
        continue;
      }
      if (!files.contains(v)) {
        // A standalone file never shares an isolate, so it cannot be a victim.
        c.warn('$v passes alone and is not bundleable; it cannot leak-fail.');
        continue;
      }
      final order = victimOrder[v]!;
      final predecessors =
          order.sublist(0, order.indexOf(v).clamp(0, order.length));
      final known = [
        for (final f in predecessors)
          if (_scan(root, [f]).isNotEmpty) f
      ].take(3).toList();
      final res = await findCulprit(
        victim: v,
        predecessors: predecessors,
        knownCulprits: known,
        maxProbes: o.maxProbes,
        probe: (list) async {
          final r = await probe.ordered(list);
          if (o.verbose) {
            c.line(
                '  probe ${list.length} files -> ${r.passed ? 'pass' : 'fail'}');
          }
          return r.failedFiles.contains(v);
        },
      );
      victims.add(VictimReport(
        file: v,
        failsAlone: false,
        culprit: res.culprit,
        smallestWindow: res.smallestWindow,
        patterns: _scan(root, [if (res.culprit != null) res.culprit!, v]),
        probes: res.probes,
        exhausted: res.exhausted,
      ));
    }

    final code = doctorExitCode(
      leakFound: victims.any((v) => !v.failsAlone),
      failsAlone: victims.any((v) => v.failsAlone),
      inconclusive: inconclusive,
    );
    final report = DoctorReport(
        exitCode: code,
        baseline: baseline,
        victims: victims,
        orders: orders,
        seed: seed,
        note: note);
    final outPath =
        p.join(root, o.output ?? p.join('.testRocket', 'doctor.md'));
    Directory(p.dirname(outPath)).createSync(recursive: true);
    File(outPath).writeAsStringSync(report.toMarkdown());
    if (o.json) {
      File(p.join(p.dirname(outPath), 'doctor.json'))
          .writeAsStringSync(report.toJsonText());
    }
    for (final v in victims) {
      c.line(v.failsAlone
          ? '${v.file}: fails alone (real bug)'
          : '${v.file}: leak; culprit ${v.culprit ?? 'not a single file'}');
    }
    c.line('Report: ${p.relative(outPath, from: root)} (exit $code)');
    return code;
  } finally {
    cleanDoctorFiles(root);
  }
}

void cleanDoctorFiles(String root) {
  final dir = Directory(bundleDirOf(root));
  if (!dir.existsSync()) return;
  for (final f in dir.listSync().whereType<File>()) {
    if (p.basename(f.path).startsWith('doctor_')) f.deleteSync();
  }
}

List<String> _scan(String root, List<String> files) => [
      for (final f in files)
        for (final h in scanForLeaks(stripSource(
            File(p.join(testDirOf(root), f)).readAsStringSync(),
            blankStrings: false)))
          '$f:${h.line}: ${h.pattern.name} (`${h.text}`) - ${h.pattern.fix}'
    ];
