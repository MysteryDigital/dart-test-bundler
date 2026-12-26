import '../util/paths.dart';

/// Percent of covered lines (sum of LH over sum of LF), one decimal.
/// Null when no instrumented line exists.
double? lcovPercent(String lcov) {
  var lf = 0, lh = 0;
  for (final l in lcov.split('\n')) {
    if (l.startsWith('LF:')) lf += int.tryParse(l.substring(3).trim()) ?? 0;
    if (l.startsWith('LH:')) lh += int.tryParse(l.substring(3).trim()) ?? 0;
  }
  if (lf == 0) return null;
  return (lh / lf * 1000).round() / 10;
}

/// Drops the records whose `SF:` path matches any of [excludeGlobs].
String filterLcov(String lcov, List<String> excludeGlobs) {
  final out = StringBuffer();
  final record = <String>[];
  var skip = false;
  for (final l in lcov.split('\n')) {
    if (l.isEmpty) continue;
    if (l.startsWith('SF:')) {
      skip = matchesAnyGlob(l.substring(3), excludeGlobs);
    }
    record.add(l);
    if (l == 'end_of_record') {
      if (!skip) out.writeln(record.join('\n'));
      record.clear();
      skip = false;
    }
  }
  // A trailing record without end_of_record is kept as is.
  if (record.isNotEmpty && !skip) out.writeln(record.join('\n'));
  return out.toString();
}
