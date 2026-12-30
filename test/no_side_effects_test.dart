@Timeout(Duration(minutes: 10))
library;

import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import 'helpers.dart';

/// Everything in the package apart from the documented outputs
/// (coverage/, .testRocket/) and the git-ignored .dart_tool/.
Map<String, List<int>> snapshot(Directory d) {
  const ignored = ['.dart_tool/', 'coverage/', '.testRocket/', 'pubspec.lock'];
  return {
    for (final e in d.listSync(recursive: true, followLinks: false))
      if (e is File &&
          !ignored.any((i) => p.relative(e.path, from: d.path).startsWith(i)))
        p.relative(e.path, from: d.path): e.readAsBytesSync(),
  };
}

void main() {
  tearDownAll(cleanFixtures);

  test('run leaves the working tree byte-identical', () async {
    final d = await makeFixture();
    Directory(p.join(d.path, '.git')).createSync();
    final before = snapshot(d);
    for (final args in [
      <String>[],
      ['--faster', '-c', '2', '--coverage'],
      ['--no-bundle'],
    ]) {
      final r = await rocket(['run', ...args, d.path]);
      expect(r.code, 0, reason: '${r.out}\n${r.err}');
      expect(snapshot(d), before, reason: args.join(' '));
    }
    expect(fx(d, '.gitignore').existsSync(), isFalse);
    expect(fx(d, '.gitattributes').existsSync(), isFalse);
    expect((await rocket(['run', d.path])).out, contains('merge=union'));
  }, skip: skipNoDart);

  test('doctor and bundle do not edit .gitignore or .gitattributes', () async {
    final d = await makeFixture();
    Directory(p.join(d.path, '.git')).createSync();
    expect((await rocket(['bundle', d.path])).code, 0);
    await rocket(['doctor', d.path]);
    expect(fx(d, '.gitignore').existsSync(), isFalse);
    expect(fx(d, '.gitattributes').existsSync(), isFalse);
  }, skip: skipNoDart);
}
