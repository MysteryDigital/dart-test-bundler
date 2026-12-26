import 'package:dart_test_bundler/dart_test_bundler.dart';
import 'package:test/test.dart';

void main() {
  test('equal passes, below fails', () {
    expect(evaluateGate(pct: 80, min: 80).ok, isTrue);
    expect(evaluateGate(pct: 79.9, min: 80).ok, isFalse);
  });
  test('fail-on-drop: no baseline passes, drop fails, equal passes', () {
    final first = evaluateGate(pct: 50, failOnDrop: true);
    expect(first.ok, isTrue);
    expect(first.messages, contains('baseline set'));
    expect(evaluateGate(pct: 49.9, failOnDrop: true, previous: 50).ok, isFalse);
    expect(evaluateGate(pct: 50, failOnDrop: true, previous: 50).ok, isTrue);
  });
  test('unobtainable fails with a threshold, passes without', () {
    expect(evaluateGate(pct: null, min: 10).ok, isFalse);
    expect(evaluateGate(pct: null, failOnDrop: true).ok, isFalse);
    expect(evaluateGate(pct: null).ok, isTrue);
  });
  test('CLI beats pubspec', () {
    expect(effectiveMin(cli: 10, pubspec: 90), 10);
    expect(effectiveMin(pubspec: 90), 90);
  });
  test('pubspec alone does not enable coverage', () {
    expect(coverageEnabled(coverage: false, cliMin: null, failOnDrop: false),
        isFalse);
    expect(
        coverageEnabled(coverage: false, cliMin: 0, failOnDrop: false), isTrue);
    expect(coverageEnabled(coverage: false, cliMin: null, failOnDrop: true),
        isTrue);
  });
}
