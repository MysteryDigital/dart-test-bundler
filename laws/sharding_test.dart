import 'package:dart_test_bundler/dart_test_bundler.dart';
import 'package:lexlegis/lexlegis.dart';
import 'package:lexlegis/test.dart';

/// Whatever files, concurrency and timings come in, every file lands in
/// exactly one shard, there are never more shards than allowed, and none is empty.
class ShardingPartitionLaw extends Law {
  late List<String> files;
  late int concurrency;
  late Map<String, double> timings;

  @override
  void given() {
    files = [];
    concurrency = 3;
    timings = {};
  }

  @override
  List<Action> actions() => [
        action('add_file', {'n': Gen.int(0, 40)}, (a) {
          final f = 'f${a['n']}_test.dart';
          if (!files.contains(f)) files = [...files, f]..sort();
        }),
        action('set_concurrency', {'c': Gen.int(-2, 20)},
            (a) => concurrency = a['c']! as int),
        action('time_file', {'n': Gen.int(0, 40), 's': Gen.int(0, 300)}, (a) {
          timings['f${a['n']}_test.dart'] = (a['s']! as int) / 10;
        }),
        action('clear_timings', {}, (_) => timings = {}),
      ];

  @override
  void check(C c) {
    final shards = shard(files, concurrency, timings: timings);
    final flat = shards.expand((s) => s).toList()..sort();
    c.verify(flat.join(',') == files.join(','), 'files lost or duplicated');
    c.verify(shards.length <= clampConcurrency(concurrency),
        '${shards.length} shards for concurrency $concurrency');
    c.verify(shards.every((s) => s.isNotEmpty), 'an empty shard');
    c.verify(files.isEmpty == shards.isEmpty, 'shards for no files');
  }
}

void main() => lawTest(() => ShardingPartitionLaw());
