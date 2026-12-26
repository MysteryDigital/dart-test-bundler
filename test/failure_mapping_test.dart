import 'package:dart_test_bundler/dart_test_bundler.dart';
import 'package:test/test.dart';

void main() {
  const known = ['a/foo_test.dart', 'b_test.dart'];
  test('group chain wins', () {
    expect(
        mapTestToFile(
            groupNames: [
              '',
              'tests',
              'tests a/foo_test.dart',
              'tests a/foo_test.dart inner'
            ],
            rootUrl: 'file:///p/test/b_test.dart',
            testDir: '/p/test',
            knownFiles: known),
        'a/foo_test.dart');
  });
  test('root_url when no group matches', () {
    expect(
        mapTestToFile(
            groupNames: const [],
            rootUrl: 'file:///p/test/b_test.dart',
            testDir: '/p/test',
            knownFiles: known),
        'b_test.dart');
  });
  test('url inside the bundle folder is ignored; stack frame is the fallback',
      () {
    expect(
        mapTestToFile(
            groupNames: const [],
            url: 'file:///p/test/test_bundle/bundle.dart',
            stackTrace:
                'test/test_bundle/bundle.dart 3:1 main\ntest/a/foo_test.dart 12:5 main.<fn>',
            testDir: '/p/test',
            knownFiles: known),
        'a/foo_test.dart');
  });
  test('nothing matches', () {
    expect(
        mapTestToFile(
            groupNames: const [], testDir: '/p/test', knownFiles: known),
        isNull);
  });
  test('Windows style paths and separators', () {
    expect(
        mapTestToFile(
            groupNames: const [],
            rootUrl: 'file:///C:/proj/test/sub/x_test.dart',
            testDir: r'C:\proj\test',
            knownFiles: known,
            windows: true),
        'sub/x_test.dart');
    expect(
        mapTestToFile(
            groupNames: const [],
            stackTrace: r'test\sub\y_test.dart 3:4 main',
            testDir: r'C:\proj\test',
            knownFiles: known,
            windows: true),
        'sub/y_test.dart');
  });
}
