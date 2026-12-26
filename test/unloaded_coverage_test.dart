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
}
