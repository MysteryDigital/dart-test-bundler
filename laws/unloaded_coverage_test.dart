import 'dart:io';

import 'package:dart_test_bundler/dart_test_bundler.dart';
import 'package:dart_test_bundler/src/coverage/coverage_runner.dart';
import 'package:lexlegis/lexlegis.dart';
import 'package:lexlegis/test.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart' show tearDownAll;

final _temps = <Directory>[];

/// Adding the unloaded lib files (`--include-unloaded`) never changes the
/// lines hit, never removes or duplicates a loaded file, never raises the
/// percent, and adding them twice changes nothing.
class UnloadedFilesLaw extends Law {
  late Directory root;
  late Map<String, (int, int)> loaded; // path -> LF, LH
  late Set<String> libFiles;
  late int expectedAdded; // code lines in the unloaded files

  @override
  void given() {
    root = Directory.systemTemp.createTempSync('dr_unl_');
    _temps.add(root);
    Directory(p.join(root.path, 'lib')).createSync();
    loaded = {};
    libFiles = {};
    expectedAdded = 0;
  }

  void lib(String name, String body) {
    final f = File(p.join(root.path, 'lib', name))
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(body);
    libFiles.add(p.posix.joinAll(p.split(p.relative(f.path, from: root.path))));
  }

  @override
  List<Action> actions() => [
        action('loaded_file', {'n': Gen.int(0, 4), 'hit': Gen.int(0, 10)}, (a) {
          final name = 'lib/l${a['n']}.dart';
          loaded[name] = (10, a['hit']! as int);
          lib('l${a['n']}.dart', 'int f() => 1;\n' * 10);
        }),
        action('unloaded_file', {
          'n': Gen.int(0, 4),
          'lines': Gen.int(0, 8),
          'dir': Gen.int(0, 2)
        }, (a) {
          final dir = ['', 'src/', 'src/deep/'][a['dir']! as int];
          final name = '${dir}u${a['n']}.dart';
          if (libFiles.contains('lib/$name')) return;
          final n = a['lines']! as int;
          lib(name,
              "import 'a.dart';\n// c\n/* b\n x */\n${'var x = 1;\n' * n}}\n");
          expectedAdded += n;
        }),
        action('comment_only_file', {'n': Gen.int(0, 4)}, (a) {
          final name = 'c${a['n']}.dart';
          if (libFiles.contains('lib/$name')) return;
          lib(name, "library;\nexport 'a.dart';\n// nothing\n/* x */\n");
        }),
      ];

  String lcov() => [
        for (final e in loaded.entries)
          'SF:${e.key}\nLF:${e.value.$1}\nLH:${e.value.$2}\nend_of_record\n'
      ].join();

  (int, int) sums(String t) {
    var lf = 0, lh = 0;
    for (final l in t.split('\n')) {
      if (l.startsWith('LF:')) lf += int.parse(l.substring(3));
      if (l.startsWith('LH:')) lh += int.parse(l.substring(3));
    }
    return (lf, lh);
  }

  @override
  void check(C c) {
    final base = lcov();
    final out = addUnloadedFiles(base, root.path);
    final (blf, blh) = sums(base);
    final (olf, olh) = sums(out);
    c.verify(olh == blh, 'lines hit changed: $blh -> $olh');
    c.verify(olf >= blf, 'lines found shrank');
    final bp = lcovPercent(base), op = lcovPercent(out);
    c.verify(bp == null || op == null || op <= bp, 'percent rose');
    for (final f in loaded.keys) {
      c.verify('SF:$f\n'.allMatches(out).length == 1, '$f not kept once');
    }
    c.verify(addUnloadedFiles(out, root.path) == out, 'not idempotent');
    c.verify(olf - blf == expectedAdded,
        'added ${olf - blf} lines, expected $expectedAdded');
    c.verify(!out.contains('SF:lib/c'), 'a file with no code was added');
  }

  @override
  List<Rejection> rejections() => const [];
}

void main() {
  tearDownAll(() {
    for (final d in _temps) {
      if (d.existsSync()) d.deleteSync(recursive: true);
    }
  });
  lawTest(() => UnloadedFilesLaw());
}
