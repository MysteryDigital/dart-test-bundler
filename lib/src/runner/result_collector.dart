import 'package:path/path.dart' as p;

import '../util/paths.dart';
import 'json_events.dart';

const noExceptionMessage = 'Test failed without an uncaught exception.';

/// One failed test with its file, name and error text.
class FailedCase {
  FailedCase({
    required this.name,
    required this.file,
    required this.line,
    required this.error,
    required this.stackTrace,
    required this.isFailure,
    required this.prints,
  });
  final String name;

  /// Path relative to `test/`, or null when it cannot be mapped.
  final String? file;
  final int? line;
  final String error;
  final String stackTrace;
  final bool isFailure;
  final List<String> prints;
}

/// Totals and failures collected from one test run.
class RunResult {
  int total = 0;
  int passed = 0;
  int failed = 0;
  int skipped = 0;
  int durationMs = 0;
  bool? doneSuccess;
  final List<FailedCase> failures = [];

  /// Sorted unique paths relative to `test/`.
  final Set<String> failedFiles = {};

  /// Seconds per file, from test start and done times.
  final Map<String, double> fileSeconds = {};
  final List<String> rawStdout = [];
}

final _stackFrame = RegExp(r'test/([^\s:()]+\.dart)[ :](\d+)(?::(\d+))?');

class _Mapped {
  _Mapped(this.file, this.line);
  final String? file;
  final int? line;
}

/// Maps a test back to its file relative to `test/`.
/// Order: group chain (`tests <path>`), then root_url/url, then first stack frame.
String? mapTestToFile({
  required List<String> groupNames,
  String? rootUrl,
  String? url,
  String stackTrace = '',
  required String testDir,
  required Iterable<String> knownFiles,
  bool windows = false,
}) {
  String? best;
  for (final g in groupNames) {
    for (final f in knownFiles) {
      final head = 'tests $f';
      if ((g == head || g.startsWith('$head ')) &&
          (best == null || f.length > best.length)) {
        best = f;
      }
    }
  }
  if (best != null) return best;

  final ctx = windows ? p.windows : p.posix;
  for (final u in [rootUrl, url]) {
    final rel = _relativeToTest(u, testDir, ctx, windows);
    if (rel != null) return rel;
  }
  for (final m in _stackFrame.allMatches(posix(stackTrace))) {
    final rel = m[1]!;
    if (!rel.startsWith('test_bundle/')) return rel;
  }
  return null;
}

String? _relativeToTest(
    String? url, String testDir, p.Context ctx, bool windows) {
  if (url == null || !url.startsWith('file:')) return null;
  final String path;
  try {
    path = Uri.parse(url).toFilePath(windows: windows);
  } on UnsupportedError {
    return null;
  }
  if (!ctx.isWithin(testDir, path)) return null;
  final rel = posix(ctx.relative(path, from: testDir));
  return rel.startsWith('test_bundle/') ? null : rel;
}

/// Folds JSON events into a [RunResult].
class ResultCollector {
  ResultCollector(this.root, this.knownFiles);
  final String root;
  final Iterable<String> knownFiles;
  final result = RunResult();

  final _suites = <int, String?>{};
  final _groups = <int, GroupEvent>{};
  final _tests = <int, TestStartEvent>{};
  final _startTime = <int, int>{};
  final _errors = <int, ErrorEvent>{};
  final _prints = <int, List<String>>{};
  final _reported = <int>{};
  final _done = <int>{};

  /// Tests that started but never finished (the process ended under them).
  int get unfinished => _tests.keys.where((id) => !_done.contains(id)).length;

  String? testName(int id) => _tests[id]?.name;

  String get _testDir => testDirOf(root);

  String? _suiteRel(int? suiteId) {
    final path = _suites[suiteId];
    if (path == null) return null;
    final abs = p.isAbsolute(path) ? path : p.join(root, path);
    if (!p.isWithin(_testDir, abs)) return null;
    final rel = posix(p.relative(abs, from: _testDir));
    return rel.startsWith('test_bundle/') ? null : rel;
  }

  _Mapped _map(TestStartEvent t, String stack) {
    final names = [
      for (final g in t.groupIds)
        if (_groups[g]?.name != null) _groups[g]!.name!
    ];
    var file = mapTestToFile(
        groupNames: names,
        rootUrl: t.rootUrl,
        url: t.url,
        stackTrace: stack,
        testDir: _testDir,
        knownFiles: knownFiles);
    file ??= _suiteRel(t.suiteId);
    int? line;
    final m = _stackFrame.firstMatch(posix(stack));
    if (m != null && m[1] == file) line = int.parse(m[2]!);
    line ??= (t.rootUrl != null && t.rootUrl!.endsWith('/test/$file'))
        ? t.rootLine
        : t.line;
    return _Mapped(file, line);
  }

  void add(TestEvent e) {
    switch (e) {
      case SuiteEvent():
        _suites[e.id] = e.path;
      case GroupEvent():
        _groups[e.id] = e;
      case TestStartEvent():
        _tests[e.id] = e;
        _startTime[e.id] = e.time;
      case PrintEvent():
        _prints.putIfAbsent(e.testId, () => []).add(e.message);
      case ErrorEvent():
        _errors.putIfAbsent(e.testId, () => e);
      case TestDoneEvent():
        _testDone(e);
      case DoneEvent():
        result.doneSuccess = e.success;
        result.durationMs = e.time;
      case StartEvent():
        break;
    }
  }

  void _testDone(TestDoneEvent e) {
    _done.add(e.testId);
    final t = _tests[e.testId];
    final r = result;
    final ok = e.result == 'success';
    if (!e.hidden) {
      r.total++;
      if (e.skipped) {
        r.skipped++;
      } else if (ok) {
        r.passed++;
      } else {
        r.failed++;
      }
    }
    if (t != null && !e.hidden) {
      final secs = (e.time - (_startTime[e.testId] ?? e.time)) / 1000;
      final file = _map(t, _errors[e.testId]?.stackTrace ?? '').file;
      if (file != null) r.fileSeconds[file] = (r.fileSeconds[file] ?? 0) + secs;
    }
    if (ok || !_reported.add(e.testId)) return;

    final err = _errors[e.testId];
    final stack = err?.stackTrace ?? '';
    final mapped = t == null ? _Mapped(null, null) : _map(t, stack);
    final String message;
    if (e.hidden) {
      message = err == null ? 'failed to load' : 'failed to load\n${err.error}';
    } else {
      message = err?.error ?? noExceptionMessage;
    }
    if (mapped.file != null) r.failedFiles.add(mapped.file!);
    r.failures.add(FailedCase(
      name: t?.name ?? 'test ${e.testId}',
      file: mapped.file,
      line: mapped.line,
      error: message,
      stackTrace: stack,
      isFailure: err?.isFailure ?? false,
      prints: _prints[e.testId] ?? const [],
    ));
  }

  /// Duration: the `done` time, else [wallClockMs].
  void finish(int wallClockMs) {
    if (result.durationMs == 0) result.durationMs = wallClockMs;
  }
}
