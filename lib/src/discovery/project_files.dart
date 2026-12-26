import 'dart:io';

import 'package:path/path.dart' as p;

import '../util/paths.dart';
import 'file_classifier.dart';
import 'test_discovery.dart';

class ProjectFiles {
  ProjectFiles(this.all, this.bundleable, this.standalone, this.partOf);

  /// Every discovered file, sorted; the index here fixes the import prefix.
  final List<String> all;
  final List<String> bundleable;
  final List<String> standalone;
  final List<String> partOf;

  int indexOf(String f) => all.indexOf(f);
}

/// Discovers and classifies the test files of the package at [root].
ProjectFiles loadProject(String root,
    {List<String> exclude = const [],
    List<String> standaloneGlobs = const []}) {
  final all = discoverTests(root, exclude: exclude);
  final bundleable = <String>[];
  final standalone = <String>[];
  final partOf = <String>[];
  for (final f in all) {
    final src = File(p.join(testDirOf(root), f)).readAsStringSync();
    final c = classifySource(src,
        matchesStandaloneGlob: matchesAnyGlob(f, standaloneGlobs));
    if (c.partOf) {
      partOf.add(f);
    } else if (c.bundleable) {
      bundleable.add(f);
    } else {
      standalone.add(f);
    }
  }
  return ProjectFiles(all, bundleable, standalone, partOf);
}
