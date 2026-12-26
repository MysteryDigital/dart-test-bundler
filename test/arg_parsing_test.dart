import 'dart:io';

import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  late Directory d;
  setUp(() => d = Directory.systemTemp.createTempSync('dr_args_'));
  tearDown(() => d.deleteSync(recursive: true));

  test('not a package exits 2', () async {
    final r = await rocket(['run', d.path]);
    expect(r.code, 2);
    expect(r.err, contains('pubspec.yaml'));
  });
  test('missing test dir exits 2', () async {
    File('${d.path}/pubspec.yaml').writeAsStringSync('name: x\n');
    expect((await rocket(['bundle', d.path])).code, 2);
  });
  test('invalid concurrency exits 2', () async {
    final r = await rocket(['run', '-c', 'many', d.path]);
    expect(r.code, 2);
    expect(r.err, contains('--concurrency'));
  });
  test('unknown flag exits 2', () async {
    expect((await rocket(['run', '--nope'])).code, 2);
  });
  test('every flag is accepted', () async {
    // Fails at the package check (exit 2) only if every flag parsed.
    final r = await rocket([
      'run',
      '--faster',
      '-c',
      '4',
      '--coverage',
      '--min-coverage',
      '10',
      '--fail-on-drop',
      '--failed',
      '--no-bundle',
      '--no-report',
      '--report-partial',
      '--exclude',
      'a/**',
      '--standalone',
      'b/**',
      '-q',
      '-v',
      d.path,
      '--',
      '--name',
      'x'
    ]);
    expect(r.code, 2);
    expect(r.err, contains('pubspec.yaml'));
    expect(r.err, isNot(contains('Could not find')));
  });
  test('bad min-coverage exits 2', () async {
    File('${d.path}/pubspec.yaml').writeAsStringSync('name: x\n');
    Directory('${d.path}/test').createSync();
    expect((await rocket(['run', '--min-coverage', 'x', d.path])).code, 2);
  });
  test('doctor flags parse', () async {
    final r = await rocket([
      'doctor',
      '--suspect',
      'a',
      '--max-victims',
      '2',
      '-o',
      'x.md',
      '--json',
      '--seed',
      '3',
      '--verbose',
      d.path
    ]);
    expect(r.code, 2);
    expect(r.err, contains('pubspec.yaml'));
  });
  test('hook install without .git exits 2', () async {
    expect((await rocket(['hook', 'install', d.path])).code, 2);
  });
}
