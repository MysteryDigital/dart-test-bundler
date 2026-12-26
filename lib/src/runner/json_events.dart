import 'dart:convert';

/// Event of the `dart test --reporter json` stream. [time] is ms since start.
sealed class TestEvent {
  const TestEvent(this.time);
  final int time;
}

/// The `start` event of a `dart test` JSON run.
class StartEvent extends TestEvent {
  const StartEvent(super.time);
}

/// A `suite` event: a test file was loaded.
class SuiteEvent extends TestEvent {
  const SuiteEvent(super.time, this.id, this.path);
  final int id;
  final String? path;
}

/// A `group` event: a test group was declared.
class GroupEvent extends TestEvent {
  const GroupEvent(super.time, this.id, this.name, this.suiteId, this.parentId);
  final int id;
  final String? name;
  final int? suiteId;
  final int? parentId;
}

/// A `testStart` event: a test began.
class TestStartEvent extends TestEvent {
  const TestStartEvent(super.time,
      {required this.id,
      required this.name,
      required this.suiteId,
      required this.groupIds,
      required this.skip,
      this.url,
      this.line,
      this.column,
      this.rootUrl,
      this.rootLine,
      this.rootColumn});
  final int id;
  final String name;
  final int? suiteId;
  final List<int> groupIds;
  final bool skip;
  final String? url;
  final int? line;
  final int? column;
  final String? rootUrl;
  final int? rootLine;
  final int? rootColumn;
}

/// A `print` event: a test wrote output.
class PrintEvent extends TestEvent {
  const PrintEvent(super.time, this.testId, this.message);
  final int testId;
  final String message;
}

/// An `error` event: a test threw or failed.
class ErrorEvent extends TestEvent {
  const ErrorEvent(
      super.time, this.testId, this.error, this.stackTrace, this.isFailure);
  final int testId;
  final String error;
  final String stackTrace;
  final bool isFailure;
}

/// A `testDone` event: a test finished with a result.
class TestDoneEvent extends TestEvent {
  const TestDoneEvent(
      super.time, this.testId, this.result, this.skipped, this.hidden);
  final int testId;
  final String result;
  final bool skipped;
  final bool hidden;
}

/// The `done` event: the whole run finished.
class DoneEvent extends TestEvent {
  const DoneEvent(super.time, this.success);
  final bool? success;
}

/// Parses one stdout line. Returns null for non-JSON lines and unknown event types.
TestEvent? parseEventLine(String line) {
  final Object? decoded;
  try {
    decoded = json.decode(line);
  } on FormatException {
    return null;
  }
  if (decoded is! Map<String, dynamic>) return null;
  final time = (decoded['time'] as num?)?.toInt() ?? 0;
  try {
    switch (decoded['type']) {
      case 'start':
        return StartEvent(time);
      case 'suite':
        final s = decoded['suite'] as Map<String, dynamic>;
        return SuiteEvent(time, s['id'] as int, s['path'] as String?);
      case 'group':
        final g = decoded['group'] as Map<String, dynamic>;
        return GroupEvent(time, g['id'] as int, g['name'] as String?,
            g['suiteID'] as int?, g['parentID'] as int?);
      case 'testStart':
        final t = decoded['test'] as Map<String, dynamic>;
        final meta = (t['metadata'] as Map?) ?? const {};
        return TestStartEvent(time,
            id: t['id'] as int,
            name: (t['name'] as String?) ?? '',
            suiteId: t['suiteID'] as int?,
            groupIds: [
              for (final g in (t['groupIDs'] as List? ?? const [])) g as int
            ],
            skip: meta['skip'] == true,
            url: t['url'] as String?,
            line: t['line'] as int?,
            column: t['column'] as int?,
            rootUrl: t['root_url'] as String?,
            rootLine: t['root_line'] as int?,
            rootColumn: t['root_column'] as int?);
      case 'print':
        return PrintEvent(time, decoded['testID'] as int,
            (decoded['message'] as String?) ?? '');
      case 'error':
        return ErrorEvent(
            time,
            decoded['testID'] as int,
            (decoded['error'] as String?) ?? '',
            (decoded['stackTrace'] as String?) ?? '',
            decoded['isFailure'] == true);
      case 'testDone':
        return TestDoneEvent(
            time,
            decoded['testID'] as int,
            (decoded['result'] as String?) ?? 'success',
            decoded['skipped'] == true,
            decoded['hidden'] == true);
      case 'done':
        return DoneEvent(time, decoded['success'] as bool?);
    }
  } on TypeError {
    return null;
  }
  return null;
}
