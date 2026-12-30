import '../util/ids.dart';

/// Escapes text for a single-quoted Dart string.
String dartEscape(String s) =>
    s.replaceAll(r'\', r'\\').replaceAll("'", r"\'").replaceAll(r'$', r'\$');

/// A file in a bundle. [index] is its position in the global sorted list.
class BundleEntry {
  const BundleEntry(this.path, this.index);
  final String path;
  final int index;
  String get prefix => importPrefix(index);
}

/// Dart source of one bundle. The bundle lives in `.dart_tool/dart_test_bundler/`,
/// outside `test/`, so every import is `../../test/<path>` and the group name
/// is `tests` then the path.
String generateBundle(List<BundleEntry> entries) {
  final b = StringBuffer()
    ..writeln('// GENERATED CODE - DO NOT MODIFY BY HAND (dart_test_bundler)')
    ..writeln(
        '// ignore_for_file: library_prefixes, no_leading_underscores_for_library_prefixes')
    ..writeln("import 'package:test/test.dart';")
    ..writeln();
  for (final e in entries) {
    b.writeln("import '../../test/${dartEscape(e.path)}' as ${e.prefix};");
  }
  b
    ..writeln()
    ..writeln('void main() {')
    ..writeln("  group('tests', () {");
  for (final e in entries) {
    b
      ..writeln("    group('${dartEscape(e.path)}', () {")
      ..writeln('      ${e.prefix}.main();')
      ..writeln('    });');
  }
  b
    ..writeln('  });')
    ..writeln('}');
  return b.toString();
}
