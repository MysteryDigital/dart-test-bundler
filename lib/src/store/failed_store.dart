import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../util/paths.dart';

/// `.dart_tool/dart_test_bundler/failed_tests.json`: files that failed in the last run.
class FailedStore {
  FailedStore(String root)
      : file = File(p.join(bundleDirOf(root), 'failed_tests.json'));
  final File file;

  /// Sorted unique paths. A missing or malformed file reads as empty.
  List<String> read() {
    if (!file.existsSync()) return [];
    try {
      final j = json.decode(file.readAsStringSync());
      final list = (j as Map)['failedFiles'] as List;
      return ({for (final e in list) e as String}.toList())..sort();
    } on Object {
      return [];
    }
  }

  void write(Iterable<String> files, DateTime now) {
    file.parent.createSync(recursive: true);
    final sorted = ({...files}.toList())..sort();
    file.writeAsStringSync(json.encode({
      'updatedAt': now.toUtc().toIso8601String(),
      'failedFiles': sorted,
    }));
  }

  void delete() {
    try {
      file.deleteSync();
    } on PathNotFoundException {
      // Another run removed it first.
    }
  }
}
