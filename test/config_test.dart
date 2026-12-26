import 'package:dart_test_bundler/dart_test_bundler.dart';
import 'package:test/test.dart';

void main() {
  test('reads num and string thresholds', () {
    expect(
        Config.fromPubspec('dart_test_bundler:\n  min_coverage: 80\n')
            .minCoverage,
        80);
    expect(
        Config.fromPubspec("dart_test_bundler:\n  min_coverage: '72.5'\n")
            .minCoverage,
        72.5);
  });
  test('lists and defaults', () {
    final c = Config.fromPubspec(
        "dart_test_bundler:\n  exclude: ['integration/**']\n  coverage_exclude: ['lib/x/**']\n");
    expect(c.exclude, ['integration/**']);
    expect(c.coverageExclude, ['lib/x/**']);
    final d = Config.fromPubspec('name: x\n');
    expect(d.minCoverage, isNull);
    expect(d.coverageExclude, defaultCoverageExclude);
  });
  test('unknown keys warn', () {
    final c = Config.fromPubspec(
        'dart_test_bundler:\n  min_coverage: 1\n  bogus: 2\n');
    expect(c.warnings, ['unknown key in dart_test_bundler: bogus']);
  });
}
