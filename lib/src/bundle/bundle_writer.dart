import 'dart:io';

import 'package:path/path.dart' as p;

import '../util/paths.dart';
import 'bundle_generator.dart';

const bundleDirName = 'test_bundle';

/// Adds [line] to the text file at [path] when absent. Creates the file.
void ensureLine(String path, String line) {
  final f = File(path);
  final text = f.existsSync() ? f.readAsStringSync() : '';
  if (text.split('\n').map((l) => l.trim()).contains(line)) return;
  final sep = text.isEmpty || text.endsWith('\n') ? '' : '\n';
  f.writeAsStringSync('$text$sep$line\n');
}

void ensureIgnoreFiles(String root) {
  ensureLine(p.join(root, '.gitignore'), 'test/$bundleDirName/');
  if (Directory(p.join(root, '.git')).existsSync()) {
    ensureLine(
        p.join(root, '.gitattributes'), '.testRocket/report.csv merge=union');
  }
}

/// Deletes generated `bundle*.dart` and `doctor_*.dart`.
void cleanBundleDir(String root) {
  final dir = Directory(bundleDirOf(root));
  if (!dir.existsSync()) return;
  for (final f in dir.listSync().whereType<File>()) {
    final name = p.basename(f.path);
    if (name.endsWith('.dart') &&
        (name.startsWith('bundle') || name.startsWith('doctor_'))) {
      try {
        f.deleteSync();
      } on PathNotFoundException {
        // Another process removed it first.
      }
    }
  }
}

/// Writes [name] with [source] into the bundle folder; returns its path relative to [root].
String writeBundleFile(String root, String name, String source) {
  final dir = Directory(bundleDirOf(root))..createSync(recursive: true);
  File(p.join(dir.path, name)).writeAsStringSync(source);
  return posix(p.join('test', bundleDirName, name));
}

/// Writes one file per shard. [indexOf] gives the global index of a file.
/// Names: `bundle.dart` for one bundle in plain mode, else `bundle0.dart`...
Future<List<String>> writeBundles(
  String root,
  List<List<String>> shards,
  int Function(String) indexOf, {
  required bool numbered,
  void Function(String)? warn,
}) async {
  cleanBundleDir(root);
  final out = <String>[];
  for (var i = 0; i < shards.length; i++) {
    final src = generateBundle([
      for (final f in shards[i]) BundleEntry(f, indexOf(f)),
    ]);
    out.add(
        writeBundleFile(root, numbered ? 'bundle$i.dart' : 'bundle.dart', src));
  }
  if (out.isNotEmpty) {
    try {
      final r =
          await Process.run('dart', ['format', ...out], workingDirectory: root);
      if (r.exitCode != 0) warn?.call('dart format failed: ${r.stderr}');
    } on ProcessException catch (e) {
      warn?.call('dart format failed: ${e.message}');
    }
  }
  return out;
}
