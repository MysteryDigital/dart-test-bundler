import 'dart:io';

import 'package:path/path.dart' as p;

import '../util/paths.dart';

/// Test files under `<root>/test`, relative to `test/`, `/` separated, sorted ordinally.
List<String> discoverTests(String root, {List<String> exclude = const []}) {
  final dir = Directory(testDirOf(root));
  if (!dir.existsSync()) return [];
  final out = <String>[];
  for (final e in dir.listSync(recursive: true, followLinks: false)) {
    if (e is! File) continue;
    final rel = posix(p.relative(e.path, from: dir.path));
    if (!rel.endsWith('_test.dart')) continue;
    if (rel.startsWith('test_bundle/') || rel.startsWith('fixtures/')) continue;
    if (matchesAnyGlob(rel, exclude)) continue;
    out.add(rel);
  }
  out.sort();
  return out;
}
