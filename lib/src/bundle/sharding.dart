/// Clamps [c] to the supported shard range of 1 to 16.
int clampConcurrency(int c) => c < 1 ? 1 : (c > 16 ? 16 : c);

/// Splits [files] into at most [concurrency] shards.
///
/// Without [timings] the split is contiguous with `ceil(n / S)` files each.
/// With [timings] (seconds per file) files go to the least loaded shard,
/// longest first; each shard keeps the sorted order.
List<List<String>> shard(List<String> files, int concurrency,
    {Map<String, double>? timings}) {
  if (files.isEmpty) return [];
  final s = clampConcurrency(concurrency) < files.length
      ? clampConcurrency(concurrency)
      : files.length;
  if (timings == null || timings.isEmpty) {
    final size = (files.length + s - 1) ~/ s;
    return [
      for (var i = 0; i < files.length; i += size)
        files.sublist(i, i + size > files.length ? files.length : i + size)
    ];
  }
  // An untimed file weighs the mean of the timed ones, so new files spread out.
  final timed = [
    for (final f in files)
      if (timings.containsKey(f)) timings[f]!
  ];
  final fallback =
      timed.isEmpty ? 1.0 : timed.reduce((a, b) => a + b) / timed.length;
  double weight(String f) => timings[f] ?? fallback;
  final shards = List.generate(s, (_) => <String>[]);
  final load = List.filled(s, 0.0);
  final byWeight = [...files]..sort((a, b) {
      final c = weight(b).compareTo(weight(a));
      return c != 0 ? c : a.compareTo(b);
    });
  for (final f in byWeight) {
    var best = 0;
    for (var i = 1; i < s; i++) {
      if (load[i] < load[best]) best = i;
    }
    shards[best].add(f);
    load[best] += weight(f);
  }
  return [
    for (final sh in shards)
      if (sh.isNotEmpty) (sh..sort())
  ];
}
