@Timeout(Duration(minutes: 10))
library;

import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  tearDownAll(cleanFixtures);

  test('the leak pair fails in a bundle and doctor names both files', () async {
    final d = await makeFixture(leak: true);
    final run = await rocket(['run', d.path]);
    expect(run.code, 1);
    expect(run.out, contains('leak_b_test.dart'));

    final r = await rocket(['doctor', '--json', d.path]);
    expect(r.code, 1, reason: '${r.out}\n${r.err}');
    final md = fx(d, '.testRocket/doctor.md').readAsStringSync();
    expect(md, contains('leak_b_test.dart'));
    expect(md, contains('leak_a_test.dart'));
    final j =
        json.decode(fx(d, '.testRocket/doctor.json').readAsStringSync()) as Map;
    expect(j['schema'], 1);
    final v = (j['victims'] as List).single as Map;
    expect(v['file'], 'leak_b_test.dart');
    expect(v['culprit'], 'leak_a_test.dart');
    expect(v['failsAlone'], isFalse);
    expect(
        Directory('${d.path}/.dart_tool/dart_test_bundler')
            .listSync()
            .map((e) => e.path)
            .where((e) => e.contains('doctor_')),
        isEmpty);
  }, skip: skipNoDart);

  test('a standalone --suspect that passes alone is no leak', () async {
    final d = await makeFixture(leak: true);
    final r =
        await rocket(['doctor', '--suspect', 'async_main_test.dart', d.path]);
    expect(r.code, 0, reason: '${r.out}\n${r.err}');
    expect(r.out, isNot(contains('leak; culprit')));
  }, skip: skipNoDart);

  test('--suspect skips the baseline', () async {
    final d = await makeFixture(leak: true);
    final r = await rocket(
        ['doctor', '--json', '--suspect', 'leak_b_test.dart', d.path]);
    expect(r.code, 1, reason: r.out);
    final j =
        json.decode(fx(d, '.testRocket/doctor.json').readAsStringSync()) as Map;
    expect(j['baseline'], isNull);
    expect((j['victims'] as List).single['culprit'], 'leak_a_test.dart');
  }, skip: skipNoDart);

  test('a real bug exits 2', () async {
    final d = await makeFixture(realBug: true);
    final r = await rocket(['doctor', d.path]);
    expect(r.code, 2, reason: '${r.out}\n${r.err}');
    expect(fx(d, '.testRocket/doctor.md').readAsStringSync(),
        contains('real bug'));
  }, skip: skipNoDart);

  test('a clean fixture exits 0', () async {
    final d = await makeFixture();
    final r = await rocket(['doctor', d.path]);
    expect(r.code, 0, reason: '${r.out}\n${r.err}');
  }, skip: skipNoDart);

  test('order probes run when a seed is given', () async {
    final d = await makeFixture();
    final r = await rocket(['doctor', '--json', '--seed', '5', d.path]);
    expect(r.code, 0, reason: '${r.out}\n${r.err}');
    final j =
        json.decode(fx(d, '.testRocket/doctor.json').readAsStringSync()) as Map;
    expect((j['orders'] as List).length, 3);
    expect(j['seed'], 5);
  }, skip: skipNoDart);

  test('a compile error is inconclusive (exit 3)', () async {
    final d = await makeFixture();
    fx(d, 'test/broken_test.dart')
        .writeAsStringSync('void main() { this is not dart }\n');
    final r = await rocket(['doctor', d.path]);
    expect(r.code, 3, reason: '${r.out}\n${r.err}');
  }, skip: skipNoDart);
}
