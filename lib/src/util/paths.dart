import 'package:path/path.dart' as p;

/// Path with `/` separators, whatever the platform.
String posix(String path) => path.replaceAll(r'\', '/');

/// Converts a glob (`**`, `*`, `?`) to a regular expression over `/` paths.
RegExp globToRegExp(String glob) {
  final b = StringBuffer('^');
  for (var i = 0; i < glob.length; i++) {
    final c = glob[i];
    if (c == '*') {
      if (i + 1 < glob.length && glob[i + 1] == '*') {
        b.write('.*');
        i++;
        if (i + 1 < glob.length && glob[i + 1] == '/') i++;
      } else {
        b.write('[^/]*');
      }
    } else if (c == '?') {
      b.write('[^/]');
    } else {
      b.write(RegExp.escape(c));
    }
  }
  b.write(r'$');
  return RegExp(b.toString());
}

bool matchesAnyGlob(String path, Iterable<String> globs) {
  final norm = posix(path);
  return globs.any((g) => globToRegExp(g).hasMatch(norm));
}

String testDirOf(String root) => p.join(root, 'test');
String bundleDirOf(String root) =>
    p.join(root, '.dart_tool', 'dart_test_bundler');
