import 'dart:io';

import 'package:dart_test_bundler/dart_test_bundler.dart';
import 'package:dart_test_bundler/src/util/paths.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  test('filters, sorts, skips bundle and fixtures, applies exclude', () {
    final d = Directory.systemTemp.createTempSync('dr_disc_');
    addTearDown(() => d.deleteSync(recursive: true));
    for (final f in [
      'b_test.dart',
      'a_test.dart',
      'Z_test.dart',
      'sub/c_test.dart',
      'sub/helper.dart',
      'test_bundle/bundle_test.dart',
      'fixtures/x/y_test.dart',
      'integration/i_test.dart',
    ]) {
      final file = File(p.join(d.path, 'test', f))..createSync(recursive: true);
      file.writeAsStringSync('void main() {}');
    }
    expect(discoverTests(d.path), [
      'Z_test.dart',
      'a_test.dart',
      'b_test.dart',
      'integration/i_test.dart',
      'sub/c_test.dart',
    ]);
    expect(discoverTests(d.path, exclude: ['integration/**']),
        isNot(contains('integration/i_test.dart')));
  });
  test('backslashes become slashes in globs and paths', () {
    expect(matchesAnyGlob(r'sub\c_test.dart', ['sub/*']), isTrue);
    expect(posix(r'a\b\c.dart'), 'a/b/c.dart');
  });
}
