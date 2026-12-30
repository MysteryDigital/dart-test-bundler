import 'dart:io';

import 'package:lexlegis/lexlegis.dart';
import 'package:lexlegis/test.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart' show tearDownAll;

import '../test/helpers.dart';

/// End to end: drive the real CLI on a fixture package through random
/// sequences of runs, bug injection and fixes. Whatever the mode, the exit
/// code follows the bug, the test total does not depend on the mode, and the
/// failed list and the report match what ran.
class RunModesLaw extends Law {
  late Directory dir;
  late bool bug;
  int? lastCode;
  late Map<bool, int> totals; // bug present -> tests seen
  late int fullRuns;
  late bool lastFullFailed;
  late int unloadedFiles;
  late bool bundleLeft; // `bundle` leaves its files by design
  late Map<bool, int> lhByBug; // lines hit do not depend on the mode
  String? covProblem;

  @override
  Future<void> given() async {
    dir = await makeFixture();
    bug = false;
    lastCode = null;
    totals = {};
    fullRuns = 0;
    lastFullFailed = false;
    unloadedFiles = 0;
    bundleLeft = false;
    lhByBug = {};
    covProblem = null;
  }

  Future<void> full(List<String> flags) async {
    final r = await rocket(['run', ...flags, dir.path]);
    lastCode = r.code;
    fullRuns++;
    bundleLeft = false;
    lastFullFailed = r.code != 0;
    final m = RegExp(r'Tests: (\d+)').firstMatch(r.out);
    final total = int.parse(m!.group(1)!);
    final seen = totals.putIfAbsent(bug, () => total);
    if (seen != total) lastCode = -1; // flagged in check
  }

  Map<String, (int, int)> lcov() {
    final out = <String, (int, int)>{};
    String? sf;
    var lf = 0;
    for (final l
        in File(p.join(dir.path, 'coverage', 'lcov.info')).readAsLinesSync()) {
      if (l.startsWith('SF:')) sf = l.substring(3);
      if (l.startsWith('LF:')) lf = int.parse(l.substring(3));
      if (l.startsWith('LH:')) out[sf!] = (lf, int.parse(l.substring(3)));
    }
    return out;
  }

  Future<void> coverage(bool unloaded, List<String> mode) async {
    await full([...mode, '--coverage', if (unloaded) '--include-unloaded']);
    final rec = lcov();
    final mine = [for (var i = 0; i < unloadedFiles; i++) 'lib/unl_$i.dart'];
    for (final f in mine) {
      if (rec.containsKey(f) != unloaded) {
        covProblem = '$f in lcov is ${rec.containsKey(f)}, '
            'include-unloaded is $unloaded';
      }
      if (unloaded && rec[f] != (1, 0)) covProblem = '$f counted as ${rec[f]}';
    }
    var lh = 0;
    for (final v in rec.values) {
      lh += v.$2;
    }
    final seen = lhByBug.putIfAbsent(bug, () => lh);
    if (seen != lh) covProblem = 'lines hit $lh differ from $seen';
  }

  @override
  List<Action> actions() => [
        action('run', {
          'mode': Gen.int(0, 2), // plain, faster, no-bundle
          'c': Gen.int(1, 4),
          'cov': Gen.int(0, 2), // none, coverage, coverage + unloaded
        }, (a) async {
          final cov = a['cov']! as int;
          final flags = [
            <String>[],
            ['--faster', '-c', '${a['c']}'],
            ['--no-bundle'],
          ][a['mode']! as int];
          if (cov == 0) return full(flags);
          return coverage(cov == 2, flags);
        }),
        action('add_unloaded_lib_file', {}, (_) {
          File(p.join(dir.path, 'lib', 'unl_$unloadedFiles.dart'))
              .writeAsStringSync('int u$unloadedFiles() => 1;\n');
          unloadedFiles++;
          lastCode = null;
        }),
        action('bundle_only', {'c': Gen.int(1, 3)}, (a) async {
          final r =
              await rocket(['bundle', '--faster', '-c', '${a['c']}', dir.path]);
          if (r.code != 0) covProblem = 'bundle exited ${r.code}';
          bundleLeft = true;
          lastCode = null;
        }),
        action('inject_bug', {}, (_) {
          File(p.join('test', 'fixtures', 'sample_pkg', 'test',
                  'real_bug_test.dart.disabled'))
              .copySync(p.join(dir.path, 'test', 'real_bug_test.dart'));
          bug = true;
          lastCode = null;
        }).when(() => !bug),
        action('fix_bug', {}, (_) {
          File(p.join(dir.path, 'test', 'real_bug_test.dart')).deleteSync();
          bug = false;
          lastCode = null;
        }).when(() => bug),
        action('run_failed', {}, (_) async {
          final r = await rocket(['run', '--failed', dir.path]);
          lastCode = null; // partial: no claim on the exit code of a full run
          // Only the files that failed run: it fails exactly when the bug is
          // still there and the store still lists the failing file.
          if (!lastFullFailed) {
            if (r.code != 0) lastCode = -2;
          } else if (bug && r.code != 1) {
            lastCode = -2;
          }
        }).when(() => fullRuns > 0),
      ];

  @override
  void check(C c) {
    c.verify(lastCode != -1, 'test total changed with the mode');
    c.verify(covProblem == null, '$covProblem');
    c.verify(lastCode != -2, '--failed gave the wrong exit code');
    if (lastCode != null && lastCode! >= 0) {
      c.verify((lastCode == 1) == bug, 'exit $lastCode with bug=$bug');
    }
    final report = File(p.join(dir.path, '.testRocket', 'report.csv'));
    final rows = report.existsSync() ? report.readAsLinesSync().length - 1 : 0;
    c.verify(rows == fullRuns, 'report has $rows rows after $fullRuns runs');
    final left = Directory(p.join(dir.path, '.dart_tool', 'dart_test_bundler'));
    c.verify(
        bundleLeft ||
            !left.existsSync() ||
            left
                .listSync()
                .every((e) => !p.basename(e.path).startsWith('bundle')),
        'a bundle file was left behind');
    for (final f in ['.gitignore', '.gitattributes', 'test/test_bundle']) {
      c.verify(
          FileSystemEntity.typeSync(p.join(dir.path, f)) ==
              FileSystemEntityType.notFound,
          '$f was created');
    }
  }

  @override
  List<Rejection> rejections() => const [];
  @override
  int runs() => 10;
  @override
  int maxActions() => 7;
}

void main() {
  tearDownAll(cleanFixtures);
  lawTest(() => RunModesLaw());
}
