import 'dart:convert';

import 'package:dart_test_bundler/dart_test_bundler.dart';
import 'package:test/test.dart';

void main() {
  final report = DoctorReport(
    exitCode: 1,
    baseline: OrderReport('sorted', 1, ['leak_b_test.dart']),
    victims: [
      VictimReport(
          file: 'leak_b_test.dart',
          failsAlone: false,
          culprit: 'leak_a_test.dart',
          probes: 3,
          patterns: ['x']),
      VictimReport(file: 'bug_test.dart', failsAlone: true),
    ],
    orders: [
      OrderReport('sorted', 1, ['leak_b_test.dart'])
    ],
    seed: 7,
  );
  test('json shape', () {
    final j = json.decode(report.toJsonText()) as Map;
    expect(j['schema'], 1);
    expect(j['exitCode'], 1);
    expect(j['seed'], 7);
    expect(j.keys, containsAll(['baseline', 'victims', 'orders']));
    final v = (j['victims'] as List).first as Map;
    expect(
        v.keys,
        containsAll([
          'file',
          'failsAlone',
          'culprit',
          'smallestWindow',
          'patterns',
          'probes'
        ]));
  });
  test('markdown has summary and a victim table', () {
    final md = report.toMarkdown();
    expect(md, contains('## Summary'));
    expect(
        md, contains('| leak_b_test.dart | passes | leak_a_test.dart | 3 |'));
    expect(
        md, contains('dart test test/leak_a_test.dart test/leak_b_test.dart'));
  });
  test('exit code precedence', () {
    int code(bool l, bool a, bool i) =>
        doctorExitCode(leakFound: l, failsAlone: a, inconclusive: i);
    expect(code(true, true, true), 1);
    expect(code(false, true, true), 2);
    expect(code(false, false, true), 3);
    expect(code(false, false, false), 0);
  });
}
