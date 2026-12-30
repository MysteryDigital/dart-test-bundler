import 'dart:io';

import 'package:path/path.dart' as p;

import 'paths.dart';

/// Runs [body] while holding an exclusive lock on the package, so two runs
/// never swap each other's generated bundle files. The lock file lives in the
/// bundle folder under `.dart_tool/`.
Future<T> withPackageLock<T>(String root, Future<T> Function() body) async {
  final dir = Directory(bundleDirOf(root))..createSync(recursive: true);
  final raf =
      File(p.join(dir.path, 'run.lock')).openSync(mode: FileMode.append);
  try {
    raf.lockSync(FileLock.blockingExclusive);
    return await body();
  } finally {
    raf.closeSync();
  }
}
