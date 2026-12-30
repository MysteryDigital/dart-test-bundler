@Timeout(Duration(minutes: 10))
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import 'helpers.dart';

List<String> leftovers(Directory d) {
  final dir = Directory(p.join(d.path, '.dart_tool', 'dart_test_bundler'));
  return dir.existsSync()
      ? [
          for (final e in dir.listSync())
            if (p.basename(e.path).startsWith('bundle')) e.path
        ]
      : [];
}

void main() {
  tearDownAll(cleanFixtures);

  test('bundles are deleted after a failing run', () async {
    final d = await makeFixture(realBug: true);
    final r = await rocket(['run', '--faster', '-c', '2', d.path]);
    expect(r.code, 1);
    expect(leftovers(d), isEmpty);
  }, skip: skipNoDart);

  for (final sig in [ProcessSignal.sigterm, ProcessSignal.sigint]) {
    test('a run killed with $sig deletes its bundles', () async {
      final d = await makeFixture();
      fx(d, 'test/zz_slow_test.dart').writeAsStringSync(
          "import 'package:test/test.dart';\n"
          "void main() { test('slow', () async { await Future<void>.delayed(const Duration(seconds: 60)); }); }\n");
      final script =
          p.join(Directory.current.path, 'bin', 'dart_test_bundler.dart');
      final proc =
          await Process.start('dart', [script, 'run', '--no-report', d.path]);
      final launched = Completer<void>();
      proc.stdout.transform(utf8.decoder).listen((s) {
        if (s.contains('Launching') && !launched.isCompleted) {
          launched.complete();
        }
      });
      proc.stderr.drain<void>();
      await launched.future.timeout(const Duration(seconds: 60));
      expect(leftovers(d), isNotEmpty);
      proc.kill(sig);
      await proc.exitCode.timeout(const Duration(seconds: 30));
      expect(leftovers(d), isEmpty);
    }, skip: skipNoDart);
  }
}
