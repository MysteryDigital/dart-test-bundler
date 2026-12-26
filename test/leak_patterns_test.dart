import 'package:dart_test_bundler/dart_test_bundler.dart';
import 'package:test/test.dart';

Set<String> names(String src) =>
    {for (final h in scanForLeaks(src)) h.pattern.name};

void main() {
  final hits = <String, String>{
    'GetIt.I.registerSingleton(x);': 'service locator',
    'HttpOverrides.global = X();': 'global HttpOverrides',
    'IOOverrides.global = X();': 'global IOOverrides',
    'registerFallbackValue(X());': 'registerFallbackValue',
    '  setUpAll(() {});': 'setUpAll/tearDownAll',
    '  tearDownAll(() {});': 'setUpAll/tearDownAll',
    'var counter = 0;': 'top-level mutable state',
    'late String s;': 'top-level mutable state',
    'String? sharedMode = null;': 'top-level mutable state',
    '  static int count = 0;': 'static mutable field',
    'final z = Zone.current;': 'zone values',
    'runZoned(() {});': 'zone values',
    'final e = Platform.environment;': 'process environment',
    'Directory.current = x;': 'process environment',
    'Intl.defaultLocale = "de";': 'default locale',
  };
  hits.forEach((src, name) {
    test('hit: $src', () => expect(names(src), contains(name)));
  });

  test('final and const top-level are not mutable state', () {
    expect(names("final x = 1;\nconst y = 2;\nstatic final z = 3;\n"),
        isNot(contains('top-level mutable state')));
    expect(names('  static final z = 3;\n  static const w = 1;'),
        isNot(contains('static mutable field')));
  });
  test('misses on clean code', () {
    expect(
        scanForLeaks(
            "import 'a.dart';\nvoid main() {\n  test('x', () {});\n}\n"),
        isEmpty);
  });
  test('hits carry line and fix text', () {
    final h = scanForLeaks('\n\nvar a = 1;').single;
    expect(h.line, 3);
    expect(h.pattern.fix, isNotEmpty);
  });
}
