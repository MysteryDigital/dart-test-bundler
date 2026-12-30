import 'dart:io';

import 'package:lexlegis/lexlegis.dart';
import 'package:lexlegis/test.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart' show tearDownAll;

import '../test/helpers.dart';

/// End to end: drive the real CLI on a fixture package through random
/// sequences of runs, bug injection and fixes. Whatever the mode, the exit
/// code follows the bug, the test total does not depend on the mode, and the
/// failed list and the report match what ran.
class RunModesLaw extends Law {
  late Directory dir;
  late bool bug;
  int? lastCode;
  late Map<bool, int> totals; // bug present -> tests seen
  late int fullRuns;
  late bool lastFullFailed;

  @override
  Future<void> given() async {
    dir = await makeFixture();
    bug = false;
    lastCode = null;
    totals = {};
    fullRuns = 0;
    lastFullFailed = false;
  }

  Future<void> full(List<String> flags) async {
    final r = await rocket(['run', ...flags, dir.path]);
    lastCode = r.code;
    fullRuns++;
    lastFullFailed = r.code != 0;
    final m = RegExp(r'Tests: (\d+)').firstMatch(r.out);
    final total = int.parse(m!.group(1)!);
    final seen = totals.putIfAbsent(bug, () => total);
    if (seen != total) lastCode = -1; // flagged in check
  }

  @override
  List<Action> actions() => [
        action('run', {}, (_) => full([])),
        action('run_faster', {'c': Gen.int(1, 4)},
            (a) => full(['--faster', '-c', '${a['c']}'])),
        action('run_no_bundle', {}, (_) => full(['--no-bundle'])),
        action('inject_bug', {}, (_) {
          File(p.join('test', 'fixtures', 'sample_pkg', 'test',
                  'real_bug_test.dart.disabled'))
              .copySync(p.join(dir.path, 'test', 'real_bug_test.dart'));
          bug = true;
          lastCode = null;
        }).when(() => !bug),
        action('fix_bug', {}, (_) {
          File(p.join(dir.path, 'test', 'real_bug_test.dart')).deleteSync();
          bug = false;
          lastCode = null;
        }).when(() => bug),
        action('run_failed', {}, (_) async {
          final r = await rocket(['run', '--failed', dir.path]);
          lastCode = null; // partial: no claim on the exit code of a full run
          // Only the files that failed run: it fails exactly when the bug is
          // still there and the store still lists the failing file.
          if (!lastFullFailed) {
            if (r.code != 0) lastCode = -2;
          } else if (bug && r.code != 1) {
            lastCode = -2;
          }
        }).when(() => fullRuns > 0),
      ];

  @override
  void check(C c) {
    c.verify(lastCode != -1, 'test total changed with the mode');
    c.verify(lastCode != -2, '--failed gave the wrong exit code');
    if (lastCode != null && lastCode! >= 0) {
      c.verify((lastCode == 1) == bug, 'exit $lastCode with bug=$bug');
    }
    final report = File(p.join(dir.path, '.testRocket', 'report.csv'));
    final rows = report.existsSync() ? report.readAsLinesSync().length - 1 : 0;
    c.verify(rows == fullRuns, 'report has $rows rows after $fullRuns runs');
    final left = Directory(p.join(dir.path, '.dart_tool', 'dart_test_bundler'));
    c.verify(
        !left.existsSync() ||
            left
                .listSync()
                .every((e) => !p.basename(e.path).startsWith('bundle')),
        'a bundle file was left behind');
    for (final f in ['.gitignore', '.gitattributes', 'test/test_bundle']) {
      c.verify(
          FileSystemEntity.typeSync(p.join(dir.path, f)) ==
              FileSystemEntityType.notFound,
          '$f was created');
    }
  }

  @override
  List<Rejection> rejections() => const [];
  @override
  int runs() => 6;
  @override
  int maxActions() => 5;
}

void main() {
  tearDownAll(cleanFixtures);
  lawTest(() => RunModesLaw());
}
