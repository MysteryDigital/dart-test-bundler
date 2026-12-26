import 'dart:io';

import 'package:dart_test_bundler/dart_test_bundler.dart';
import 'package:dart_test_bundler/src/util/clock.dart';
import 'package:test/test.dart';

ReportRow row(DateTime t, {double? cov, String author = 'A', bool ok = true}) =>
    ReportRow(
        author: author,
        email: 'a@b',
        tests: 3,
        seconds: 1.5,
        success: ok,
        coverage: cov,
        timestamp: t);

void main() {
  late Directory d;
  late ReportRepository repo;
  setUp(() {
    d = Directory.systemTemp.createTempSync('dr_rep_');
    repo = ReportRepository(d.path);
  });
  tearDown(() => d.deleteSync(recursive: true));

  test('header is written once', () {
    repo.append(row(DateTime.utc(2024, 1, 1)));
    repo.append(row(DateTime.utc(2024, 1, 2)));
    final lines = repo.file.readAsLinesSync();
    expect(lines.first, reportHeader);
    expect(lines.where((l) => l == reportHeader).length, 1);
    expect(lines.length, 3);
  });
  test('append after a file without a final newline keeps both rows', () {
    repo.append(row(DateTime.utc(2024, 1, 1), author: 'Bob'));
    final text = repo.file.readAsStringSync();
    repo.file.writeAsStringSync(text.substring(0, text.length - 1));
    repo.append(row(DateTime.utc(2024, 1, 2), author: 'Cy'));
    expect(repo.readAll().map((r) => r.author), ['Bob', 'Cy']);
  });
  test('commas and newlines in author are replaced', () {
    repo.append(row(DateTime.utc(2024, 1, 1), author: 'Doe, John\nJr'));
    final rows = repo.readAll();
    expect(rows.single.author, 'Doe John Jr');
    expect(rows.single.tests, 3);
  });
  test('coverage dash is null, value has one decimal', () {
    repo.append(row(DateTime.utc(2024, 1, 1)));
    repo.append(row(DateTime.utc(2024, 1, 2), cov: 87.456));
    expect(repo.file.readAsStringSync(), contains(',87.5,'));
    expect(repo.readAll().map((r) => r.coverage), [null, 87.5]);
  });
  test('dedupes identical lines and sorts by timestamp', () {
    repo.file.parent.createSync(recursive: true);
    repo.file.writeAsStringSync('$reportHeader\n'
        'A,a@b,1,1.000,\u2705 success,50.0%,02/Jan/2024:00:00:00 +0000\n'
        'A,a@b,1,1.000,\u2705 success,50.0%,02/Jan/2024:00:00:00 +0000\n'
        'A,a@b,2,1.000,\u274C failure,-,2024-01-01T00:00:00Z\n'
        '\nshort,line\n');
    final rows = repo.readAll();
    expect(rows.length, 2);
    expect(rows.first.timestamp, DateTime.utc(2024, 1, 1));
    expect(rows.first.success, isFalse);
    expect(rows.last.coverage, 50.0);
  });
  test('timestamp round trip', () {
    final t = DateTime.utc(2024, 3, 9, 4, 5, 6);
    expect(formatLogTimestamp(t), '09/Mar/2024:04:05:06 +0000');
    expect(parseTimestamp(formatLogTimestamp(t)), t);
    expect(parseTimestamp('2024-03-09T04:05:06Z'), t);
  });
  test('latest row with coverage', () {
    repo.append(row(DateTime.utc(2024, 1, 1), cov: 10));
    repo.append(row(DateTime.utc(2024, 1, 3), cov: 30));
    repo.append(row(DateTime.utc(2024, 1, 4)));
    expect(repo.latestWithCoverage()!.coverage, 30.0);
  });
}
