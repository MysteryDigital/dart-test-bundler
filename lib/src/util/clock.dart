const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String _two(int n) => n.toString().padLeft(2, '0');

/// `dd/Mon/yyyy:HH:mm:ss +0000`, always UTC, English month names.
String formatLogTimestamp(DateTime t) {
  final u = t.toUtc();
  return '${_two(u.day)}/${_months[u.month - 1]}/${u.year.toString().padLeft(4, '0')}'
      ':${_two(u.hour)}:${_two(u.minute)}:${_two(u.second)} +0000';
}

final _logTs =
    RegExp(r'^(\d{2})/(\w{3})/(\d{4}):(\d{2}):(\d{2}):(\d{2}) \+0000$');

/// Reads the log style or ISO-8601. Returns null when neither fits.
DateTime? parseTimestamp(String s) {
  final text = s.trim();
  final m = _logTs.firstMatch(text);
  if (m != null) {
    final month = _months.indexOf(m[2]!);
    if (month < 0) return null;
    return DateTime.utc(int.parse(m[3]!), month + 1, int.parse(m[1]!),
        int.parse(m[4]!), int.parse(m[5]!), int.parse(m[6]!));
  }
  return DateTime.tryParse(text)?.toUtc();
}
