import 'dart:io';

import 'package:path/path.dart' as p;

import '../util/clock.dart';

const reportHeader =
    'Author,Email,Tests count,Time(s),Status,Code Coverage,Timestamp';
const statusSuccess = '\u2705 success';
const statusFailure = '\u274C failure';

/// One row of `.testRocket/report.csv`.
class ReportRow {
  ReportRow({
    required this.author,
    required this.email,
    required this.tests,
    required this.seconds,
    required this.success,
    required this.coverage,
    required this.timestamp,
  });
  final String author;
  final String email;
  final int tests;
  final double seconds;
  final bool success;
  final double? coverage;
  final DateTime timestamp;
}

String _clean(String s) => s.replaceAll(RegExp(r'[,\r\n]+\s*'), ' ').trim();

/// Reads and appends `.testRocket/report.csv`.
class ReportRepository {
  ReportRepository(String root)
      : file = File(p.join(root, '.testRocket', 'report.csv'));
  final File file;

  void append(ReportRow r) {
    file.parent.createSync(recursive: true);
    final needHeader = !file.existsSync() || file.lengthSync() == 0;
    // A hand-edited or merged file may lack the final newline.
    final glue = !needHeader && !file.readAsStringSync().endsWith('\n');
    final line = [
      _clean(r.author),
      _clean(r.email),
      '${r.tests}',
      r.seconds.toStringAsFixed(3),
      r.success ? statusSuccess : statusFailure,
      r.coverage == null ? '-' : r.coverage!.toStringAsFixed(1),
      formatLogTimestamp(r.timestamp),
    ].join(',');
    file.writeAsStringSync(
        '${glue ? '\n' : ''}${needHeader ? '$reportHeader\n' : ''}$line\n',
        mode: FileMode.append);
  }

  /// Rows sorted by timestamp; later lines win a tie.
  List<ReportRow> readAll() {
    if (!file.existsSync()) return [];
    final seen = <String>{};
    final rows = <ReportRow>[];
    for (final raw in file.readAsLinesSync()) {
      final line = raw.trim();
      if (line.isEmpty || line.startsWith('Author,')) continue;
      if (!seen.add(line)) continue;
      final parts = line.split(',');
      if (parts.length < 7) continue;
      final ts = parseTimestamp(parts.sublist(6).join(','));
      if (ts == null) continue;
      final covText = parts[5].trim().replaceAll('%', '');
      rows.add(ReportRow(
        author: parts[0],
        email: parts[1],
        tests: int.tryParse(parts[2]) ?? 0,
        seconds: double.tryParse(parts[3]) ?? 0,
        success: parts[4].contains('success'),
        coverage: covText == '-' ? null : double.tryParse(covText),
        timestamp: ts,
      ));
    }
    final indexed = rows.asMap().entries.toList()
      ..sort((a, b) {
        final c = a.value.timestamp.compareTo(b.value.timestamp);
        return c != 0 ? c : a.key.compareTo(b.key);
      });
    return [for (final e in indexed) e.value];
  }

  /// Newest row that has a coverage value.
  ReportRow? latestWithCoverage() {
    final rows = readAll().where((r) => r.coverage != null);
    return rows.isEmpty ? null : rows.last;
  }
}
