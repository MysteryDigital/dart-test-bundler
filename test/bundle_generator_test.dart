import 'package:dart_test_bundler/dart_test_bundler.dart';
import 'package:test/test.dart';

void main() {
  test('golden output for three files', () {
    final src = generateBundle(const [
      BundleEntry('a/foo_test.dart', 0),
      BundleEntry('b/bar_test.dart', 1),
      BundleEntry('c_test.dart', 2),
    ]);
    expect(src, '''
// GENERATED CODE - DO NOT MODIFY BY HAND (dart_test_bundler)
// ignore_for_file: library_prefixes, no_leading_underscores_for_library_prefixes
import 'package:test/test.dart';

import '../../test/a/foo_test.dart' as _a;
import '../../test/b/bar_test.dart' as _b;
import '../../test/c_test.dart' as _c;

void main() {
  group('tests', () {
    group('a/foo_test.dart', () {
      _a.main();
    });
    group('b/bar_test.dart', () {
      _b.main();
    });
    group('c_test.dart', () {
      _c.main();
    });
  });
}
''');
  });

  test('files with the same top-level names get different prefixes', () {
    final src = generateBundle(
        const [BundleEntry('x_test.dart', 5), BundleEntry('y_test.dart', 6)]);
    expect(src, contains('as _f;'));
    expect(src, contains('as _g;'));
  });

  test(r"escapes ' and $", () {
    final src =
        generateBundle(const [BundleEntry(r"we'ird $dir/a_test.dart", 0)]);
    expect(src, contains(r"'../../test/we\'ird \$dir/a_test.dart'"));
  });

  test('uses ../../test/ imports, package:test, no flutter', () {
    final src = generateBundle(const [BundleEntry('a_test.dart', 0)]);
    expect(src, contains("import '../../test/a_test.dart'"));
    expect(src, contains("import 'package:test/test.dart';"));
    expect(src.toLowerCase(), isNot(contains('flutter')));
  });
}
