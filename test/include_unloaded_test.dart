@Timeout(Duration(minutes: 10))
library;

import 'dart:io';

import 'package:test/test.dart';

import 'helpers.dart';

(int lf, int lh) totals(Directory d) {
  var lf = 0, lh = 0;
  for (final l in fx(d, 'coverage/lcov.info').readAsLinesSync()) {
    if (l.startsWith('LF:')) lf += int.parse(l.substring(3));
    if (l.startsWith('LH:')) lh += int.parse(l.substring(3));
  }
  return (lf, lh);
}

String lcovText(Directory d) => fx(d, 'coverage/lcov.info').readAsStringSync();

void main() {
  tearDownAll(cleanFixtures);

  test('unloaded lib files count only with --include-unloaded', () async {
    final d = await makeFixture();
    expect(
        (await rocket(['run', '--no-report', '--coverage', d.path])).code, 0);
    final (baseLf, baseLh) = totals(d);

    fx(d, 'lib/never_imported.dart').writeAsStringSync(
        'int a() => 1;\nint b() => 2;\nint c() {\n  return 3;\n}\n');

    final plain = await rocket(['run', '--no-report', '--coverage', d.path]);
    expect(plain.code, 0, reason: plain.out);
    expect(lcovText(d), isNot(contains('never_imported')));
    expect(totals(d), (baseLf, baseLh));

    final all = await rocket(
        ['run', '--no-report', '--coverage', '--include-unloaded', d.path]);
    expect(all.code, 0, reason: '${all.out}\n${all.err}');
    expect(lcovText(d), contains('SF:lib/never_imported.dart'));
    final (lf, lh) = totals(d);
    expect(lf, greaterThan(baseLf));
    expect(lh, baseLh);
  }, skip: skipNoDart);

  test('the gate uses the same definition as the lcov file', () async {
    final d = await makeFixture();
    fx(d, 'lib/never_imported.dart')
        .writeAsStringSync('int a() => 1;\nint b() => 2;\nint c() => 3;\n');
    final plain = await rocket(['run', '--no-report', '--coverage', d.path]);
    final pct = double.parse(
        RegExp(r'Coverage: ([\d.]+)%').firstMatch(plain.out)!.group(1)!);
    // The default passes at its own percent; counting the unloaded file fails.
    expect(
        (await rocket(['run', '--no-report', '--min-coverage', '$pct', d.path]))
            .code,
        0);
    final strict = await rocket([
      'run',
      '--no-report',
      '--include-unloaded',
      '--min-coverage',
      '$pct',
      d.path
    ]);
    expect(strict.code, 1, reason: strict.out);
    expect(strict.out, contains('below the minimum'));
  }, skip: skipNoDart);
}
