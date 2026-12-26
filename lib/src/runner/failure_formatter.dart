import 'result_collector.dart';

final _framework = RegExp(
    r'package:(test|test_api|test_core|matcher)([/\s]|$)|dart:(async|isolate|_internal)');

/// Drops framework frames and keeps at most [max] lines.
List<String> filterStack(String stack, {int max = 12}) => [
      for (final l in stack.split('\n'))
        if (l.trim().isNotEmpty && !_framework.hasMatch(l)) l.trimRight()
    ].take(max).toList();

/// Removes the leading `tests <path> ` segment of a bundled test name.
String cleanTestName(String name, {String? file}) {
  if (file != null) {
    final head = 'tests $file';
    if (name == head) return name;
    if (name.startsWith('$head ')) return name.substring(head.length + 1);
  }
  return name.replaceFirst(RegExp(r'^tests \S+_test\.dart '), '');
}

/// Text of one failure card.
String formatFailure(FailedCase f, {bool color = false}) {
  final b = StringBuffer();
  final where = f.file == null
      ? '(file unknown)'
      : 'test/${f.file}${f.line != null ? ':${f.line}' : ''}';
  final title = '${color ? '\x1B[31m' : ''}FAILED${color ? '\x1B[0m' : ''}';
  b.writeln('$title $where');
  b.writeln('  ${cleanTestName(f.name, file: f.file)}');
  for (final l in f.error.trimRight().split('\n')) {
    b.writeln('    $l');
  }
  for (final p in f.prints) {
    b.writeln('    print: ${p.trimRight()}');
  }
  final stack = filterStack(f.stackTrace);
  if (stack.isNotEmpty) {
    b.writeln('  stack:');
    for (final l in stack) {
      b.writeln('    $l');
    }
  }
  if (f.file != null) b.writeln('  rerun: dart test test/${f.file}');
  return b.toString();
}
