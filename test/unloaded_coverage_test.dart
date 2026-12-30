import 'dart:io';

import 'package:dart_test_bundler/dart_test_bundler.dart';
import 'package:dart_test_bundler/src/coverage/coverage_runner.dart';
import 'package:test/test.dart';

void main() {
  test('lib files that no test loaded count as zero hits', () {
    final d = Directory.systemTemp.createTempSync('dr_cov_');
    addTearDown(() => d.deleteSync(recursive: true));
    Directory('${d.path}/lib').createSync();
    File('${d.path}/lib/a.dart').writeAsStringSync('int a() => 1;\n');
    File('${d.path}/lib/unused.dart').writeAsStringSync(
        "import 'a.dart';\n// note\nint b() {\n  var x = 1;\n  return x;\n}\n");
    const lcov = 'SF:lib/a.dart\nDA:1,1\nLF:1\nLH:1\nend_of_record\n';
    final out = addUnloadedFiles(lcov, d.path);
    expect(out, contains('SF:lib/unused.dart'));
    expect(out.split('SF:').length, 3);
    expect(lcovPercent(out), lessThan(100));
    expect(lcovPercent(out), 25.0);
  });

  test('files with no code lines are skipped, block comments are not code', () {
    final d = Directory.systemTemp.createTempSync('dr_cov_');
    addTearDown(() => d.deleteSync(recursive: true));
    Directory('${d.path}/lib/src').createSync(recursive: true);
    File('${d.path}/lib/barrel.dart')
        .writeAsStringSync("library;\nexport 'src/x.dart';\n");
    File('${d.path}/lib/src/x.dart')
        .writeAsStringSync('/* a\n b */\nint x = 1;\n// c\n');
    final out = addUnloadedFiles('', d.path);
    expect(out, isNot(contains('barrel.dart')));
    expect(out, contains('SF:lib/src/x.dart'));
    expect(out, contains('LF:1\n'));
  });

  test('coverage_exclude also applies to unloaded files', () {
    final d = Directory.systemTemp.createTempSync('dr_cov_');
    addTearDown(() => d.deleteSync(recursive: true));
    Directory('${d.path}/lib').createSync();
    File('${d.path}/lib/a.g.dart').writeAsStringSync('int a = 1;\n');
    final out = filterLcov(addUnloadedFiles('', d.path), ['**/*.g.dart']);
    expect(out, isNot(contains('a.g.dart')));
  });
}
