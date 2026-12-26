import 'package:dart_test_bundler/dart_test_bundler.dart';
import 'package:test/test.dart';

void main() {
  final ten = [for (var i = 0; i < 10; i++) 'f$i'];
  test('10 files, 3 shards: 4/4/2 contiguous', () {
    final s = shard(ten, 3);
    expect(s.map((e) => e.length), [4, 4, 2]);
    expect(s.expand((e) => e), ten);
  });
  test('shards are capped by the file count', () {
    expect(shard(['a', 'b'], 8).length, 2);
  });
  test('empty list', () => expect(shard([], 3), isEmpty));
  test('concurrency clamp', () {
    expect(clampConcurrency(0), 1);
    expect(clampConcurrency(99), 16);
    expect(clampConcurrency(5), 5);
  });
  test('untimed files are spread, not piled on one shard', () {
    final files = [for (final c in 'abcdefgh'.split('')) '${c}_test.dart'];
    final s = shard(files, 4, timings: {'a_test.dart': 10.0});
    expect(s.length, 4);
    expect(s.expand((e) => e).toSet(), files.toSet());
    expect(s.map((e) => e.length).reduce((a, b) => a > b ? a : b), lessThan(5));
    final stale = shard(files, 2, timings: {'gone_test.dart': 3.0});
    expect(stale.length, 2);
  });
  test('timing based balancing', () {
    final s = shard(['a', 'b', 'c', 'd'], 2,
        timings: {'a': 10, 'b': 1, 'c': 1, 'd': 1});
    expect(s.firstWhere((e) => e.contains('a')), ['a']);
    expect(s.expand((e) => e).toSet(), {'a', 'b', 'c', 'd'});
  });
}
