import 'dart:io';

import 'package:coverage/coverage.dart';
import 'package:path/path.dart' as p;

import 'lcov_parser.dart';

const rawCoverageDir = 'coverage/raw';

void cleanCoverage(String root) {
  final d = Directory(p.join(root, 'coverage'));
  if (d.existsSync()) d.deleteSync(recursive: true);
}

/// Converts the raw coverage into `coverage/lcov.info` and returns the
/// percent. Only files that a test loaded count, unless [includeUnloaded].
/// Throws when there is no raw data.
Future<double?> buildLcov(String root, List<String> exclude,
    {bool includeUnloaded = false}) async {
  final raw = Directory(p.join(root, rawCoverageDir));
  final files = raw.existsSync()
      ? raw
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.json'))
          .toList()
      : <File>[];
  if (files.isEmpty) throw StateError('no raw coverage was written');
  final hits = await HitMap.parseFiles(files,
      checkIgnoredLines: true, packagePath: p.absolute(root));
  final resolver = await Resolver.create(packagePath: p.absolute(root));
  var lcov = hits.formatLcov(resolver,
      basePath: p.absolute(root), reportOn: [p.join(p.absolute(root), 'lib')]);
  lcov = filterLcov(lcov, exclude);
  if (includeUnloaded) {
    lcov = filterLcov(addUnloadedFiles(lcov, root), exclude);
  }
  File(p.join(root, 'coverage', 'lcov.info')).writeAsStringSync(lcov);
  return lcovPercent(lcov);
}

final _directive = RegExp(r'^(import|export|part|library)\b');

/// Adds every `lib/**.dart` file that no test loaded, with all its code
/// lines at zero hits. shortcut: lines are counted by a text heuristic (no
/// comments, directives or lone braces), good enough for a gate.
String addUnloadedFiles(String lcov, String root) {
  final seen = <String>{
    for (final l in lcov.split('\n'))
      if (l.startsWith('SF:')) p.posix.normalize(l.substring(3))
  };
  final lib = Directory(p.join(root, 'lib'));
  if (!lib.existsSync()) return lcov;
  final out = StringBuffer(lcov);
  if (lcov.isNotEmpty && !lcov.endsWith('\n')) out.writeln();
  final files = lib
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  for (final f in files) {
    final rel = p.posix.joinAll(p.split(p.relative(f.path, from: root)));
    if (seen.contains(rel)) continue;
    final lines = f.readAsLinesSync();
    final code = <int>[];
    var inBlock = false;
    for (var i = 0; i < lines.length; i++) {
      final t = lines[i].trim();
      if (inBlock) {
        if (t.contains('*/')) inBlock = false;
        continue;
      }
      if (t.startsWith('/*')) {
        inBlock = !t.contains('*/');
        continue;
      }
      if (t.isEmpty || t.startsWith('//') || _directive.hasMatch(t)) continue;
      if (RegExp(r'^[{}()\[\];,\s]+$').hasMatch(t)) continue;
      code.add(i + 1);
    }
    if (code.isEmpty) continue;
    out.writeln('SF:$rel');
    for (final n in code) {
      out.writeln('DA:$n,0');
    }
    out.writeln('LF:${code.length}');
    out.writeln('LH:0');
    out.writeln('end_of_record');
  }
  return out.toString();
}
