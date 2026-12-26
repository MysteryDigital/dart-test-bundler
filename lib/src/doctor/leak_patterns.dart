/// A source pattern that often leaks state between test files.
class LeakPattern {
  const LeakPattern(this.name, this.regex, this.fix);
  final String name;
  final String regex;
  final String fix;
}

/// A [LeakPattern] found in one test file.
class PatternHit {
  PatternHit(this.pattern, this.line, this.text);
  final LeakPattern pattern;
  final int line;
  final String text;
}

const leakPatterns = [
  LeakPattern(
      'service locator',
      r'GetIt\.(I|instance)|registerSingleton|registerLazySingleton',
      'Register in setUp and reset the locator in tearDown.'),
  LeakPattern('global HttpOverrides', r'HttpOverrides\.global\s*=',
      'Restore the previous override in tearDown, or use HttpOverrides.runZoned.'),
  LeakPattern('global IOOverrides', r'IOOverrides\.global\s*=',
      'Restore the previous override in tearDown, or use IOOverrides.runZoned.'),
  LeakPattern('registerFallbackValue', r'registerFallbackValue',
      'Register fallback values in setUpAll of each file that needs them.'),
  LeakPattern('setUpAll/tearDownAll', r'\b(setUpAll|tearDownAll)\(',
      'Prefer setUp and tearDown, or make sure tearDownAll undoes setUpAll.'),
  LeakPattern('top-level mutable state', r'^(?:var|late)[ \t]+\w+',
      'Move the state into the test, or reset it in tearDown.'),
  LeakPattern(
      'top-level mutable state',
      r'^(?!final\b|const\b|static\b|typedef\b)\w[\w<>?, \t]*[ \t]+\w+[ \t]*=',
      'Make it final or const, or reset it in tearDown.'),
  LeakPattern(
      'static mutable field',
      r'static[ \t]+(?!final|const)[\w<>?]+[ \t]+\w+[ \t]*(=|;)',
      'Prefer instance state, or reset the field in tearDown.'),
  LeakPattern('zone values', r'Zone\.current|runZoned\(',
      'Do not rely on zone values that outlive the test.'),
  LeakPattern(
      'process environment',
      r'Platform\.environment|Directory\.current[ \t]*=',
      'Restore the working directory in tearDown.'),
  LeakPattern('default locale', r'Intl\.defaultLocale[ \t]*=',
      'Set the locale in setUp and restore it in tearDown.'),
];

/// Scans [source] (comments already removed is best) for leak patterns.
List<PatternHit> scanForLeaks(String source) {
  final hits = <PatternHit>[];
  final seen = <String>{};
  final lines = source.split('\n');
  for (final lp in leakPatterns) {
    final re = RegExp(lp.regex, multiLine: true);
    for (final m in re.allMatches(source)) {
      final line = '\n'.allMatches(source.substring(0, m.start)).length;
      if (seen.add('${lp.name}:$line')) {
        hits.add(PatternHit(lp, line + 1, lines[line].trim()));
      }
    }
  }
  hits.sort((a, b) => a.line.compareTo(b.line));
  return hits;
}
