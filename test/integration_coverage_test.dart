@Timeout(Duration(minutes: 10))
library;

import 'dart:io';

import 'package:test/test.dart';

import 'helpers.dart';

double lcovPct(File f) {
  var lf = 0, lh = 0;
  for (final l in f.readAsLinesSync()) {
    if (l.startsWith('LF:')) lf += int.parse(l.substring(3));
    if (l.startsWith('LH:')) lh += int.parse(l.substring(3));
  }
  return (lh / lf * 1000).round() / 10;
}

void main() {
  tearDownAll(cleanFixtures);

  test('--coverage writes lcov without generated files', () async {
    final d = await makeFixture();
    final r = await rocket(['run', '--coverage', d.path]);
    expect(r.code, 0, reason: '${r.out}\n${r.err}');
    final lcov = fx(d, 'coverage/lcov.info');
    expect(lcov.existsSync(), isTrue);
    final text = lcov.readAsStringSync();
    expect(text, contains('SF:lib/counter.dart'));
    expect(text, isNot(contains('.g.dart')));
    expect(r.out, contains('Coverage: ${lcovPct(lcov).toStringAsFixed(1)}%'));
    expect(fx(d, '.testRocket/report.csv').readAsLinesSync().last,
        contains(',${lcovPct(lcov).toStringAsFixed(1)},'));
  }, skip: skipNoDart);

  test('--min-coverage gates', () async {
    final d = await makeFixture();
    expect((await rocket(['run', '--min-coverage', '100', d.path])).code, 1);
    expect((await rocket(['run', '--min-coverage', '0', d.path])).code, 0);
  }, skip: skipNoDart);

  test('pubspec min_coverage does not enable coverage by itself', () async {
    final d = await makeFixture();
    final pub = fx(d, 'pubspec.yaml');
    pub.writeAsStringSync(
        '${pub.readAsStringSync()}\ndart_test_bundler:\n  min_coverage: 100\n');
    final r = await rocket(['run', d.path]);
    expect(r.code, 0, reason: r.out);
    expect(fx(d, 'coverage/lcov.info').existsSync(), isFalse);
    expect((await rocket(['run', '--coverage', d.path])).code, 1);
  }, skip: skipNoDart);

  test('--fail-on-drop: baseline, then a drop fails', () async {
    final d = await makeFixture();
    final first = await rocket(['run', '--fail-on-drop', d.path]);
    expect(first.code, 0, reason: first.out);
    expect(first.out, contains('baseline set'));
    expect((await rocket(['run', '--fail-on-drop', d.path])).code, 0);
    fx(d, 'test/nested/deep_test.dart').deleteSync();
    final drop = await rocket(['run', '--fail-on-drop', d.path]);
    expect(drop.code, 1, reason: drop.out);
    expect(drop.out, contains('coverage dropped'));
  }, skip: skipNoDart);
}
