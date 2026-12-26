import 'package:dart_test_bundler/dart_test_bundler.dart';
import 'package:lexlegis/lexlegis.dart';
import 'package:lexlegis/test.dart';

/// The lcov percent stays in 0..100, filtering never adds lines, and
/// excluding a file never changes the percent of the others.
class LcovPercentLaw extends Law {
  late List<(String, int, int)> records; // path, LF, LH
  late List<String> exclude;

  @override
  void given() {
    records = [];
    exclude = [];
  }

  String lcov(Iterable<(String, int, int)> rs) => [
        for (final (p, lf, lh) in rs) 'SF:$p\nLF:$lf\nLH:$lh\nend_of_record\n'
      ].join();

  @override
  List<Action> actions() => [
        action('add_record', {
          'n': Gen.int(0, 5),
          'lf': Gen.int(0, 50),
          'hit': Gen.int(0, 100)
        }, (a) {
          final lf = a['lf']! as int;
          records
              .add(('lib/f${a['n']}.dart', lf, lf * (a['hit']! as int) ~/ 100));
        }),
        action('exclude', {'n': Gen.int(0, 5)},
            (a) => exclude.add('lib/f${a['n']}.dart')),
      ];

  @override
  void check(C c) {
    final all = lcov(records);
    final pct = lcovPercent(all);
    c.verify(pct == null || (pct >= 0 && pct <= 100), 'percent $pct');
    final kept = records.where((r) => !exclude.contains(r.$1));
    final filtered = filterLcov(all, exclude);
    c.verify(lcovPercent(filtered) == lcovPercent(lcov(kept)),
        'filter changed the other files');
    for (final e in exclude) {
      c.verify(!filtered.contains('SF:$e\n'), '$e survived the filter');
    }
  }
}

/// A gate that passes with a threshold never lets coverage fall below it.
class CoverageGateLaw extends Law {
  late double? min;
  late double? previous;
  late double? pct;
  late bool failOnDrop;

  @override
  void given() {
    min = null;
    previous = null;
    pct = null;
    failOnDrop = false;
  }

  @override
  List<Action> actions() => [
        action('set_min', {'v': Gen.int(0, 100)},
            (a) => min = (a['v']! as int).toDouble()),
        action('set_previous', {'v': Gen.int(0, 100)},
            (a) => previous = (a['v']! as int).toDouble()),
        action('set_pct', {'v': Gen.int(0, 100)},
            (a) => pct = (a['v']! as int).toDouble()),
        action('unmeasurable', {}, (_) => pct = null),
        action('toggle_drop', {}, (_) => failOnDrop = !failOnDrop),
      ];

  @override
  void check(C c) {
    final g = evaluateGate(
        pct: pct, min: min, failOnDrop: failOnDrop, previous: previous);
    if (g.ok && pct != null) {
      c.verify(min == null || pct! >= min!, 'passed below the minimum');
      c.verify(!failOnDrop || previous == null || pct! >= previous!,
          'passed after a drop');
    }
    if (pct == null) {
      c.verify(g.ok == (min == null && !failOnDrop),
          'unmeasured coverage gate wrong');
    }
    if (!g.ok) c.verify(g.messages.isNotEmpty, 'failed without a message');
  }
}

void main() {
  lawTest(() => LcovPercentLaw());
  lawTest(() => CoverageGateLaw());
}
