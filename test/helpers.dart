import 'dart:io';

import 'package:dart_test_bundler/dart_test_bundler.dart';
import 'package:dart_test_bundler/src/cli/console.dart';
import 'package:dart_test_bundler/src/runner/dart_test_process.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

final hasDart = dartAvailable();
final String? skipNoDart = hasDart ? null : 'dart is not on the PATH';

final _source =
    p.join(Directory.current.path, 'test', 'fixtures', 'sample_pkg');
final _temps = <Directory>[];
Directory? _template;

void _copy(Directory from, Directory to, bool Function(String rel) keep,
    String Function(String rel) rename) {
  for (final e in from.listSync(recursive: true, followLinks: false)) {
    final rel = p.relative(e.path, from: from.path);
    if (e is Directory) continue;
    if (!keep(rel)) continue;
    final dest = File(p.join(to.path, rename(rel)));
    dest.parent.createSync(recursive: true);
    (e as File).copySync(dest.path);
  }
}

/// Fixture with `pub get` done once per test file. Names: `*.fixture` lose the suffix.
Future<Directory> _prepareTemplate() async {
  if (_template != null) return _template!;
  final dir = Directory.systemTemp.createTempSync('dr_template_');
  _temps.add(dir);
  _copy(Directory(_source), dir, (_) => true, (r) => r);
  var r = await Process.run('dart', ['pub', 'get', '--offline'],
      workingDirectory: dir.path);
  if (r.exitCode != 0) {
    r = await Process.run('dart', ['pub', 'get'], workingDirectory: dir.path);
  }
  if (r.exitCode != 0) fail('pub get failed in fixture: ${r.stderr}');
  return _template = dir;
}

/// Copy of the fixture package in a new temp dir (removed by [cleanFixtures]).
Future<Directory> makeFixture({
  bool leak = false,
  bool realBug = false,
  bool withSpace = false,
}) async {
  final tpl = await _prepareTemplate();
  final base = Directory.systemTemp.createTempSync('dr_fix_');
  _temps.add(base);
  final dir = withSpace
      ? Directory(p.join(base.path, 'dr x', 'pkg')).absolute
      : Directory(p.join(base.path, 'pkg'));
  dir.createSync(recursive: true);
  _copy(
    tpl,
    dir,
    (rel) {
      if (rel.contains('leak_') && !leak) return false;
      if (rel.endsWith('real_bug_test.dart.disabled') && !realBug) return false;
      return true;
    },
    (rel) => rel.endsWith('.fixture')
        ? rel.substring(0, rel.length - '.fixture'.length)
        : rel.endsWith('real_bug_test.dart.disabled')
            ? rel.substring(0, rel.length - '.disabled'.length)
            : rel,
  );
  return dir;
}

void cleanFixtures() {
  for (final d in _temps) {
    if (d.existsSync()) d.deleteSync(recursive: true);
  }
  _temps.clear();
  _template = null;
}

class Rocket {
  Rocket(this.code, this.out, this.err);
  final int code;
  final String out;
  final String err;
}

/// Runs the CLI in this process with captured output.
Future<Rocket> rocket(List<String> args) async {
  final out = StringBuffer();
  final err = StringBuffer();
  final code = await runCli(args,
      console: Console(out: out, err: err, isTty: false, color: false));
  return Rocket(code, out.toString(), err.toString());
}

File fx(Directory d, String rel) => File(p.join(d.path, rel));
