import 'dart:async';
import 'dart:convert';
import 'dart:io';

class ProcessOutcome {
  ProcessOutcome(this.exitCode, this.stderrText, this.wallClockMs);
  final int exitCode;
  final String stderrText;
  final int wallClockMs;
}

/// Argument list for `dart test`. [paths] are never split on spaces.
List<String> buildTestArgv({
  int? jobs,
  String? coverageDir,
  List<String> passthrough = const [],
  required List<String> paths,
}) =>
    [
      'test',
      if (jobs != null) ...['-j', '$jobs'],
      '--reporter',
      'json',
      if (coverageDir != null) '--coverage=$coverageDir',
      ...passthrough,
      ...paths,
    ];

/// Runs `dart <argv>` in [root]. Each stdout line goes to [onLine]; stderr is captured.
Future<ProcessOutcome> runDart(
  String root,
  List<String> argv, {
  required void Function(String line) onLine,
  void Function(String line)? onStderrLine,
}) async {
  final sw = Stopwatch()..start();
  final proc = await Process.start('dart', argv, workingDirectory: root);
  final err = StringBuffer();
  final outDone = proc.stdout
      .transform(utf8.decoder)
      .transform(const LineSplitter())
      .forEach(onLine);
  final errDone = proc.stderr
      .transform(utf8.decoder)
      .transform(const LineSplitter())
      .forEach((l) {
    err.writeln(l);
    onStderrLine?.call(l);
  });
  final code = await proc.exitCode;
  await Future.wait([outDone, errDone]);
  return ProcessOutcome(code, err.toString(), sw.elapsedMilliseconds);
}

/// Whether `dart` can be started.
bool dartAvailable() {
  try {
    return Process.runSync('dart', ['--version']).exitCode == 0;
  } on ProcessException {
    return false;
  }
}
