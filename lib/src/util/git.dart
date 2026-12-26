import 'dart:io';

/// Value of `git config <key>` in [root], or null when git or the key is missing.
Future<String?> gitConfig(String root, String key) async {
  try {
    final r = await Process.run('git', ['config', key], workingDirectory: root);
    if (r.exitCode != 0) return null;
    final v = (r.stdout as String).trim();
    return v.isEmpty ? null : v;
  } on ProcessException {
    return null;
  }
}
