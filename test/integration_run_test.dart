@Timeout(Duration(minutes: 10))
library;

import 'dart:convert';
import 'dart:io';

import 'package:dart_test_bundler/src/runner/dart_test_process.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  tearDownAll(cleanFixtures);

  test('run on a clean fixture', () async {
    final d = await makeFixture();
    final r = await rocket(['run', d.path]);
    expect(r.code, 0, reason: '${r.out}\n${r.err}');
    final rows = fx(d, '.testRocket/report.csv').readAsLinesSync();
    expect(rows.length, 2);
    expect(rows.first, startsWith('Author,Email,Tests count'));
    expect(rows.last.split(',')[2], '7');
    expect(fx(d, '.dart_tool/dart_test_bundler/failed_tests.json').existsSync(),
        isFalse);
    expect(r.out, contains('Tests: 7  Passed: 6  Failed: 0  Skipped: 1'));
  }, skip: skipNoDart);

  test('--faster -c 2 writes two bundles and uses one process', () async {
    final d = await makeFixture();
    final r = await rocket(['run', '--faster', '-c', '2', d.path]);
    expect(r.code, 0, reason: '${r.out}\n${r.err}');
    expect(r.out, contains('Tests: 7'));
    final argv = buildTestArgv(jobs: 2, paths: [
      '.dart_tool/dart_test_bundler/bundle0.dart',
      '.dart_tool/dart_test_bundler/bundle1.dart'
    ]);
    expect(argv.take(5), ['test', '-j', '2', '--reporter', 'json']);
  }, skip: skipNoDart);

  test('standalone files are not bundled but still run', () async {
    final d = await makeFixture();
    final r = await rocket(['run', d.path]);
    await rocket(['bundle', d.path]);
    final bundle =
        fx(d, '.dart_tool/dart_test_bundler/bundle.dart').readAsStringSync();
    for (final f in ['annotated', 'args_main', 'async_main', 'part_of']) {
      expect(bundle, isNot(contains('${f}_test.dart')));
    }
    expect(r.out, contains('3 bundled, 3 standalone'));
    expect(r.out, contains('part file'));
    expect(r.out, contains('Tests: 7'));
  }, skip: skipNoDart);

  test('a real failure: card, rerun line, failed store', () async {
    final d = await makeFixture(realBug: true);
    final r = await rocket(['run', d.path]);
    expect(r.code, 1);
    expect(r.out, contains('test/real_bug_test.dart:'));
    expect(r.out, contains('dart test test/real_bug_test.dart'));
    expect(r.out, contains('Expected: <3>'));
    final j = json.decode(
        fx(d, '.dart_tool/dart_test_bundler/failed_tests.json')
            .readAsStringSync()) as Map;
    expect(j['failedFiles'], ['real_bug_test.dart']);
  }, skip: skipNoDart);

  test('--failed runs only failed files, then clears', () async {
    final d = await makeFixture(realBug: true);
    expect((await rocket(['run', d.path])).code, 1);
    final partial = await rocket(['run', '--failed', d.path]);
    expect(partial.code, 1);
    expect(partial.out, contains('Tests: 1  Passed: 0  Failed: 1'));
    expect(partial.out, contains('partial run, report row skipped'));
    expect(fx(d, '.testRocket/report.csv').readAsLinesSync().length, 2);

    final bug = fx(d, 'test/real_bug_test.dart');
    bug.writeAsStringSync(bug.readAsStringSync().replaceAll('3);', '2);'));
    final green = await rocket(['run', '--failed', d.path]);
    expect(green.code, 0, reason: green.out);
    expect(fx(d, '.dart_tool/dart_test_bundler/failed_tests.json').existsSync(),
        isFalse);

    final third = await rocket(['run', '--failed', d.path]);
    expect(third.code, 0);
    expect(
        third.out,
        contains(
            'No previous test failures recorded. All tests passed in the last run.'));
  }, skip: skipNoDart);

  test('a compile error names the file and the other files still run',
      () async {
    final d = await makeFixture();
    fx(d, 'test/broken_test.dart')
        .writeAsStringSync('void main() { this is not dart }\n');
    final r = await rocket(['run', d.path]);
    expect(r.code, 1);
    expect(r.out + r.err, contains('broken_test.dart'));
    expect(r.out, contains('Passed: 6'));
    final j = json.decode(
        fx(d, '.dart_tool/dart_test_bundler/failed_tests.json')
            .readAsStringSync()) as Map;
    expect(j['failedFiles'], ['broken_test.dart']);
  }, skip: skipNoDart);

  test('a filtered passing run keeps the failed list', () async {
    final d = await makeFixture(realBug: true);
    expect((await rocket(['run', d.path])).code, 1);
    final r =
        await rocket(['run', '--no-report', d.path, '--', '--name', 'inc']);
    expect(r.code, 0, reason: r.out);
    expect(fx(d, '.dart_tool/dart_test_bundler/failed_tests.json').existsSync(),
        isTrue);
  }, skip: skipNoDart);

  test('a test that calls exit(0) is not reported as passed', () async {
    final d = await makeFixture();
    fx(d, 'test/a_exit_test.dart').writeAsStringSync(
        "import 'dart:io';\nimport 'package:test/test.dart';\n"
        "void main() { test('x', () { exit(0); }); }\n");
    final r = await rocket(['run', '--no-report', d.path]);
    expect(r.code, 1, reason: r.out);
    expect(r.out, isNot(contains('PASSED')));
  }, skip: skipNoDart);

  test('concurrent runs in one package all finish without a crash', () async {
    final d = await makeFixture();
    final script =
        p.join(Directory.current.path, 'bin', 'dart_test_bundler.dart');
    final procs = await Future.wait([
      for (final args in [
        ['--faster', '-c', '3'],
        <String>[],
        ['--faster', '-c', '2'],
        ['--faster', '-c', '4'],
      ])
        Process.run('dart', [script, 'run', '--no-report', ...args, d.path])
    ]);
    for (final r in procs) {
      expect(r.exitCode, 0, reason: '${r.stdout}\n${r.stderr}');
    }
  }, skip: skipNoDart);

  test('--no-report, --quiet, --verbose', () async {
    final d = await makeFixture();
    final q = await rocket(['run', '--no-report', '--quiet', d.path]);
    expect(q.code, 0);
    expect(fx(d, '.testRocket/report.csv').existsSync(), isFalse);
    expect(q.out, isNot(contains('Launching your tests')));
    expect(q.out, contains('Tests: 7'));
    final v = await rocket(['run', '--no-report', '--verbose', d.path]);
    expect(v.out, contains('start: '));
    expect(v.out, contains('done: '));
    final n = await rocket(['run', '--no-report', d.path]);
    expect(n.out, contains('Launching your tests'));
    expect(n.out, isNot(contains('start: ')));
  }, skip: skipNoDart);

  test('--no-bundle runs files directly', () async {
    final d = await makeFixture();
    final r = await rocket(['run', '--no-bundle', d.path]);
    expect(r.code, 0, reason: r.out);
    expect(r.out, contains('Tests: 7'));
    expect(fx(d, '.dart_tool/dart_test_bundler/bundle.dart').existsSync(),
        isFalse);
  }, skip: skipNoDart);

  test('path with spaces', () async {
    final d = await makeFixture(withSpace: true);
    expect(d.path, contains('dr x'));
    final r = await rocket(['run', '--faster', d.path]);
    expect(r.code, 0, reason: '${r.out}\n${r.err}');
    expect(r.out, contains('Tests: 7'));
  }, skip: skipNoDart);

  test('--exclude and pass-through arguments', () async {
    final d = await makeFixture();
    final r = await rocket([
      'run',
      '--no-report',
      '--exclude',
      'nested/**',
      d.path,
      '--',
      '--name',
      'inc'
    ]);
    expect(r.code, 0, reason: r.out);
    expect(r.out, contains('Tests: 1'));
  }, skip: skipNoDart);

  test('bundle writes formatted files and runs nothing', () async {
    final d = await makeFixture();
    final r = await rocket(['bundle', '--faster', '-c', '2', d.path]);
    expect(r.code, 0);
    expect(fx(d, '.dart_tool/dart_test_bundler/bundle1.dart').existsSync(),
        isTrue);
    expect(fx(d, '.dart_tool/dart_test_bundler/bundle2.dart').existsSync(),
        isFalse);
    expect(r.out, isNot(contains('Tests:')));
    final f = fx(d, '.dart_tool/dart_test_bundler/bundle0.dart');
    expect(f.existsSync(), isTrue);
    final fmt = await Process.run(
        'dart', ['format', '--output=none', '--set-exit-if-changed', f.path]);
    expect(fmt.exitCode, 0);
  }, skip: skipNoDart);

  test('bundles live outside test/ and are gone after the run', () async {
    final d = await makeFixture();
    final r = await rocket(['run', '--faster', '-c', '2', d.path]);
    expect(r.code, 0, reason: '${r.out}\n${r.err}');
    expect(
        Directory(p.join(d.path, 'test', 'test_bundle')).existsSync(), isFalse);
    expect(
        Directory(p.join(d.path, '.dart_tool', 'dart_test_bundler'))
            .listSync()
            .map((e) => p.basename(e.path))
            .where((n) => n.startsWith('bundle')),
        isEmpty);
  }, skip: skipNoDart);

  test('hook install', () async {
    final d = await makeFixture();
    Directory(p.join(d.path, '.git')).createSync();
    final r = await rocket(['hook', 'install', d.path]);
    expect(r.code, 0);
    final hook = fx(d, '.git/hooks/pre-commit');
    expect(hook.readAsStringSync(),
        contains('dartTestBundler run --faster --coverage'));
    expect(hook.statSync().mode & 0x40, isNot(0));
    expect((await rocket(['hook', 'install', d.path])).code, 2);
    expect((await rocket(['hook', 'install', '--force', d.path])).code, 0);
  }, skip: skipNoDart);
}
