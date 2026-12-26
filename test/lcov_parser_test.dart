import 'package:dart_test_bundler/dart_test_bundler.dart';
import 'package:test/test.dart';

const lcov = '''
SF:lib/a.dart
DA:1,1
LF:10
LH:5
end_of_record
SF:lib/b.g.dart
LF:100
LH:0
end_of_record
SF:lib/sub/c.dart
LF:3
LH:3
end_of_record
''';

void main() {
  test('sums LF and LH', () => expect(lcovPercent(lcov), 7.1));
  test('exclude globs drop records', () {
    final f = filterLcov(lcov, ['lib/**.g.dart']);
    expect(f, isNot(contains('b.g.dart')));
    expect(f, contains('lib/sub/c.dart'));
    expect(lcovPercent(f), 61.5);
  });
  test('zero LF gives null',
      () => expect(lcovPercent('SF:x\nLF:0\nLH:0\nend_of_record\n'), isNull));
  test('one decimal rounding', () {
    expect(lcovPercent('LF:3\nLH:1\n'), 33.3);
    expect(lcovPercent('LF:3\nLH:2\n'), 66.7);
  });
}
