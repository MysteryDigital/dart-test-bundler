import 'package:dart_test_bundler/dart_test_bundler.dart';
import 'package:test/test.dart';

void main() {
  final card = formatFailure(FailedCase(
    name: 'tests a_test.dart group does a thing',
    file: 'a_test.dart',
    line: 10,
    error: 'Expected: <2>\n  Actual: <1>\n   Which: is not equal',
    stackTrace: [
      'package:matcher               expect',
      'package:test_api/src/x.dart 1:2  expect',
      'dart:async                    _Zone.run',
      'dart:isolate                  foo',
      'test/a_test.dart 10:5          main.<fn>',
    ].join('\n'),
    isFailure: true,
    prints: const [],
  ));
  test('keeps Expected/Actual/Which', () {
    expect(card, contains('Expected: <2>'));
    expect(card, contains('Actual: <1>'));
    expect(card, contains('Which: is not equal'));
  });
  test('filters framework frames, keeps project frames', () {
    expect(card, isNot(contains('package:matcher')));
    expect(card, isNot(contains('package:test_api')));
    expect(card, isNot(contains('dart:async')));
    expect(card, contains('test/a_test.dart 10:5'));
  });
  test('rerun line and cleaned name', () {
    expect(card, contains('rerun: dart test test/a_test.dart'));
    expect(card, contains('test/a_test.dart:10'));
    expect(card, contains('group does a thing'));
    expect(card, isNot(contains('tests a_test.dart')));
  });
  test('stack is capped at 12 frames', () {
    final frames = filterStack(
        [for (var i = 0; i < 30; i++) 'test/x_test.dart $i:1 f'].join('\n'));
    expect(frames.length, 12);
  });
}
