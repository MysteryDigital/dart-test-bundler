/// Runs the files in order; returns true when the last file (the victim) fails.
typedef BisectProbe = Future<bool> Function(List<String> order);

/// Outcome of bisecting a failing file against the files that ran before it.
class BisectResult {
  BisectResult({
    this.culprit,
    this.smallestWindow = const [],
    required this.probes,
    this.exhausted = false,
  });
  final String? culprit;

  /// When there is no single culprit: the smallest failing window found.
  final List<String> smallestWindow;
  final int probes;
  final bool exhausted;
}

class _Budget implements Exception {}

/// Finds the file before [victim] that makes it fail.
/// [predecessors] ran before the victim in the failing order.
Future<BisectResult> findCulprit({
  required String victim,
  required List<String> predecessors,
  required BisectProbe probe,
  List<String> knownCulprits = const [],
  int maxProbes = 60,
}) async {
  var probes = 0;
  Future<bool> run(List<String> files) async {
    if (probes >= maxProbes) throw _Budget();
    probes++;
    return probe([...files, victim]);
  }

  var window = predecessors;
  try {
    for (final k in knownCulprits.where(predecessors.contains)) {
      if (await run([k])) return BisectResult(culprit: k, probes: probes);
    }
    var confirmed = false;
    while (true) {
      if (window.isEmpty) return BisectResult(probes: probes);
      if (window.length == 1) {
        if (confirmed || await run(window)) {
          return BisectResult(culprit: window.first, probes: probes);
        }
        return BisectResult(smallestWindow: window, probes: probes);
      }
      final mid = window.length ~/ 2;
      final left = window.sublist(0, mid);
      final right = window.sublist(mid);
      if (await run(left)) {
        window = left;
        confirmed = left.length == 1;
      } else if (await run(right)) {
        window = right;
        confirmed = right.length == 1;
      } else {
        return BisectResult(smallestWindow: window, probes: probes);
      }
    }
  } on _Budget {
    return BisectResult(
        smallestWindow: window, probes: probes, exhausted: true);
  }
}
