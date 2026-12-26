/// Why a file is not bundled, or null when it can be bundled.
enum Standalone { annotation, asyncOrArgsMain, noMain, browser, glob }

/// Whether a test file can be bundled, and why not if it cannot.
class Classification {
  const Classification({this.standalone, this.partOf = false});
  final Standalone? standalone;
  final bool partOf;
  bool get bundleable => standalone == null && !partOf;
}

/// Removes comments. With [blankStrings], string contents become spaces too.
/// Newlines stay, so line numbers are kept.
/// shortcut: string interpolation with nested quotes is not parsed; fine for headers.
String stripSource(String s, {required bool blankStrings}) {
  final out = StringBuffer();
  var i = 0;
  while (i < s.length) {
    final c = s[i];
    if (s.startsWith('//', i)) {
      while (i < s.length && s[i] != '\n') {
        i++;
      }
    } else if (s.startsWith('/*', i)) {
      var depth = 0;
      while (i < s.length) {
        if (s.startsWith('/*', i)) {
          depth++;
          i += 2;
        } else if (s.startsWith('*/', i)) {
          depth--;
          i += 2;
          if (depth == 0) break;
        } else {
          if (s[i] == '\n') out.write('\n');
          i++;
        }
      }
      out.write(' ');
    } else if (c == "'" || c == '"') {
      final raw = i > 0 && s[i - 1] == 'r';
      final triple = s.startsWith(c * 3, i);
      final q = triple ? c * 3 : c;
      out.write(q);
      i += q.length;
      while (i < s.length && !s.startsWith(q, i)) {
        if (s[i] == r'\' && !raw && i + 1 < s.length) {
          out.write(blankStrings ? '  ' : s.substring(i, i + 2));
          i += 2;
          continue;
        }
        if (!triple && s[i] == '\n') break;
        out.write(blankStrings && s[i] != '\n' ? ' ' : s[i]);
        i++;
      }
      if (i < s.length && s.startsWith(q, i)) {
        out.write(q);
        i += q.length;
      }
    } else {
      out.write(c);
      i++;
    }
  }
  return out.toString();
}

final _libAnnotation = RegExp(
    r'^[ \t]*@(TestOn|Tags|Timeout|Skip|OnPlatform|Retry)\b',
    multiLine: true);
final _headerDecl = RegExp(
    r'^[ \t]*(import|export|part)\b|^(void|Future|FutureOr)\b[^\n]*\bmain\b',
    multiLine: true);
final _partOf = RegExp(r'^[ \t]*part[ \t]+of\b', multiLine: true);
final _main = RegExp(
    r'^(?:(Future[ \t]*<[^>]*>|FutureOr[ \t]*<[^>]*>|void|dynamic)[ \t]+)?main[ \t]*\(([^)]*)\)[ \t\n]*(async)?',
    multiLine: true);
final _browserImport = RegExp(
    r'''^[ \t]*(import|export)[ \t]+['"]dart:(html|js|js_interop|js_interop_unsafe)['"]''',
    multiLine: true);

/// Decides from the source text whether a test file can join a bundle.
Classification classifySource(String source,
    {bool matchesStandaloneGlob = false}) {
  final noComments = stripSource(source, blankStrings: false);
  final blank = stripSource(source, blankStrings: true);

  if (_partOf.hasMatch(blank)) return const Classification(partOf: true);
  if (matchesStandaloneGlob) {
    return const Classification(standalone: Standalone.glob);
  }

  // Library-level annotation: it comes before any import, part or main.
  for (final m in _libAnnotation.allMatches(blank)) {
    final before = blank.substring(0, m.start);
    if (!_headerDecl.hasMatch(before)) {
      return const Classification(standalone: Standalone.annotation);
    }
  }
  if (_browserImport.hasMatch(noComments)) {
    return const Classification(standalone: Standalone.browser);
  }
  final main = _main.firstMatch(blank);
  if (main == null) return const Classification(standalone: Standalone.noMain);
  final type = main[1] ?? '';
  if (type.startsWith('Future') ||
      main[2]!.trim().isNotEmpty ||
      main[3] != null) {
    return const Classification(standalone: Standalone.asyncOrArgsMain);
  }
  return const Classification();
}
