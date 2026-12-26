/// Verdict of the coverage gate, with a message to show.
class GateResult {
  GateResult(this.ok, this.messages);
  final bool ok;
  final List<String> messages;
}

/// A CLI threshold wins over the pubspec one.
double? effectiveMin({double? cli, double? pubspec}) => cli ?? pubspec;

/// The pubspec `min_coverage` alone does not turn coverage on.
bool coverageEnabled(
        {required bool coverage,
        required double? cliMin,
        required bool failOnDrop}) =>
    coverage || cliMin != null || failOnDrop;

/// Checks coverage against a minimum and, optionally, against the previous run.
GateResult evaluateGate(
    {required double? pct,
    double? min,
    bool failOnDrop = false,
    double? previous}) {
  final needed = min != null || failOnDrop;
  if (pct == null) {
    return needed
        ? GateResult(false, ['coverage could not be measured'])
        : GateResult(true, []);
  }
  final messages = <String>[];
  var ok = true;
  if (min != null && pct < min) {
    ok = false;
    messages.add('coverage ${pct.toStringAsFixed(1)}% is below the minimum '
        '${min.toStringAsFixed(1)}%');
  }
  if (failOnDrop) {
    if (previous == null) {
      messages.add('baseline set');
    } else if (pct < previous) {
      ok = false;
      messages.add('coverage dropped from ${previous.toStringAsFixed(1)}% '
          'to ${pct.toStringAsFixed(1)}%');
    }
  }
  return GateResult(ok, messages);
}
