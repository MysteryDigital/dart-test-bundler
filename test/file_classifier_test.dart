import 'package:dart_test_bundler/dart_test_bundler.dart';
import 'package:test/test.dart';

void main() {
  const plain =
      "import 'package:test/test.dart';\nvoid main() { test('x', () {}); }\n";
  final cases = <String, (String, Standalone?, bool)>{
    'plain void main': (plain, null, false),
    'main without type': ("import 'a.dart';\nmain() {}\n", null, false),
    'TestOn': ("@TestOn('vm')\nlibrary;\n$plain", Standalone.annotation, false),
    'Tags': ("@Tags(['a'])\nlibrary;\n$plain", Standalone.annotation, false),
    'Timeout': (
      '@Timeout(Duration(seconds: 1))\nlibrary;\n$plain',
      Standalone.annotation,
      false
    ),
    'Skip': ("@Skip('no')\nlibrary;\n$plain", Standalone.annotation, false),
    'OnPlatform': (
      "@OnPlatform({})\nlibrary;\n$plain",
      Standalone.annotation,
      false
    ),
    'Retry': ('@Retry(2)\nlibrary;\n$plain', Standalone.annotation, false),
    'annotation before import': (
      "@TestOn('vm')\nimport 'a.dart';\nvoid main() {}\n",
      Standalone.annotation,
      false
    ),
    'annotation in line comment': ("// @TestOn('vm')\n$plain", null, false),
    'annotation in block comment': ("/* @Tags(['x']) */\n$plain", null, false),
    'annotation in string': (
      "const s = '@TestOn(\"vm\")';\n$plain",
      null,
      false
    ),
    'part of': ("part of 'a.dart';\nvoid x() {}\n", null, true),
    'part directive is fine': ("part 'a.g.dart';\n$plain", null, false),
    'main with args': (
      'void main(List<String> args) {}\n',
      Standalone.asyncOrArgsMain,
      false
    ),
    'async main': (
      'Future<void> main() async {}\n',
      Standalone.asyncOrArgsMain,
      false
    ),
    'FutureOr main': (
      'FutureOr<void> main() {}\n',
      Standalone.asyncOrArgsMain,
      false
    ),
    'void async main': (
      'void main() async {}\n',
      Standalone.asyncOrArgsMain,
      false
    ),
    'no main': ('void other() {}\n', Standalone.noMain, false),
    'dart:html': ("import 'dart:html';\n$plain", Standalone.browser, false),
    'dart:js_interop': (
      "import 'dart:js_interop';\n$plain",
      Standalone.browser,
      false
    ),
  };
  cases.forEach((name, c) {
    test(name, () {
      final r = classifySource(c.$1);
      expect(r.standalone, c.$2);
      expect(r.partOf, c.$3);
    });
  });
  test('glob match is standalone', () {
    expect(classifySource(plain, matchesStandaloneGlob: true).standalone,
        Standalone.glob);
  });
}
