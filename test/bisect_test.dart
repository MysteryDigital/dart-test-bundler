import 'package:dart_test_bundler/dart_test_bundler.dart';
import 'package:test/test.dart';

void main() {
  final files = ['a', 'b', 'c', 'd', 'e', 'f', 'g'];
  BisectProbe failsWith(Set<String> needs) =>
      (order) async => needs.every((n) => order.contains(n));

  for (final culprit in files) {
    test('single culprit $culprit', () async {
      final r = await findCulprit(
          victim: 'v', predecessors: files, probe: failsWith({culprit}));
      expect(r.culprit, culprit);
    });
  }

  test('multi-file leak has no single culprit', () async {
    final r = await findCulprit(
        victim: 'v', predecessors: files, probe: failsWith({'a', 'f'}));
    expect(r.culprit, isNull);
    expect(r.smallestWindow, isNotEmpty);
  });

  test('no culprit', () async {
    final r = await findCulprit(
        victim: 'v', predecessors: files, probe: (_) async => false);
    expect(r.culprit, isNull);
  });

  test('probe budget exhausted', () async {
    final r = await findCulprit(
        victim: 'v',
        predecessors: files,
        probe: failsWith({'e'}),
        maxProbes: 2);
    expect(r.exhausted, isTrue);
    expect(r.culprit, isNull);
    expect(r.probes, 2);
  });

  test('known culprit shortcut uses one probe', () async {
    final r = await findCulprit(
        victim: 'v',
        predecessors: files,
        probe: failsWith({'d'}),
        knownCulprits: ['d']);
    expect(r.culprit, 'd');
    expect(r.probes, 1);
  });

  test('wrong known culprit falls back to bisecting', () async {
    final r = await findCulprit(
        victim: 'v',
        predecessors: files,
        probe: failsWith({'d'}),
        knownCulprits: ['a']);
    expect(r.culprit, 'd');
  });
}
