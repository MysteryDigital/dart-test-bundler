import 'dart:io';

import 'package:dart_test_bundler/src/bundle/bundle_writer.dart';
import 'package:dart_test_bundler/src/util/paths.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory d;
  setUp(() => d = Directory.systemTemp.createTempSync('dr_bw_'));
  tearDown(() => d.deleteSync(recursive: true));

  test('bundles go under .dart_tool, never under test/', () {
    expect(
        bundleDirOf(d.path), p.join(d.path, '.dart_tool', 'dart_test_bundler'));
    final rel = writeBundleFile(d.path, 'bundle0.dart', '// x');
    expect(rel, '.dart_tool/dart_test_bundler/bundle0.dart');
    expect(File(p.join(d.path, rel)).existsSync(), isTrue);
    expect(Directory(p.join(d.path, 'test')).existsSync(), isFalse);
  });

  test('cleanBundleDir removes bundles and doctor files only', () {
    for (final n in [
      'bundle.dart',
      'bundle3.dart',
      'doctor_1.dart',
      'failed_tests.json',
      'run.lock',
      'notes.dart'
    ]) {
      writeBundleFile(d.path, n, '');
    }
    cleanBundleDir(d.path);
    final left = Directory(bundleDirOf(d.path))
        .listSync()
        .map((e) => p.basename(e.path))
        .toList()
      ..sort();
    expect(left, ['failed_tests.json', 'notes.dart', 'run.lock']);
  });

  test('cleanBundleDir is fine when the folder does not exist', () {
    cleanBundleDir(d.path);
  });
}
