import 'dart:convert';

import 'package:dart_test_bundler/dart_test_bundler.dart';
import 'package:test/test.dart';

String ev(Map<String, Object?> m) => json.encode(m);

RunResult collect(List<String> lines,
    {Iterable<String> known = const ['a_test.dart']}) {
  final c = ResultCollector('/proj', known);
  for (final l in lines) {
    final e = parseEventLine(l);
    if (e != null) c.add(e);
  }
  c.finish(1234);
  return c.result;
}

String suite(int id) => ev({
      'type': 'suite',
      'time': 0,
      'suite': {'id': id, 'platform': 'vm', 'path': '/proj/test/a_test.dart'}
    });
String group(int id, String name) => ev({
      'type': 'group',
      'time': 1,
      'group': {'id': id, 'suiteID': 0, 'parentID': null, 'name': name}
    });
String start(int id, String name,
        {bool skip = false, List<int> groups = const [1], int time = 5}) =>
    ev({
      'type': 'testStart',
      'time': time,
      'test': {
        'id': id,
        'name': name,
        'suiteID': 0,
        'groupIDs': groups,
        'metadata': {'skip': skip},
        'line': 3,
        'column': 3,
        'url': 'file:///proj/test/a_test.dart'
      }
    });
String done(int id,
        {String result = 'success',
        bool skipped = false,
        bool hidden = false,
        int time = 9}) =>
    ev({
      'type': 'testDone',
      'time': time,
      'testID': id,
      'result': result,
      'skipped': skipped,
      'hidden': hidden
    });
String error(int id, String msg, {bool failure = true}) => ev({
      'type': 'error',
      'time': 8,
      'testID': id,
      'error': msg,
      'stackTrace': 'test/a_test.dart 10:5  main.<fn>\n',
      'isFailure': failure
    });

void main() {
  test('pass, skip and failure counts; hidden tests are not counted', () {
    final r = collect([
      suite(0),
      group(1, 'tests a_test.dart'),
      start(2, 'loading', groups: []),
      done(2, hidden: true),
      start(3, 'tests a_test.dart ok'),
      done(3),
      start(4, 'tests a_test.dart skipped', skip: true),
      done(4, skipped: true),
      start(5, 'tests a_test.dart bad'),
      error(5, 'Expected: 1'),
      done(5, result: 'failure'),
      ev({'type': 'done', 'time': 500, 'success': false}),
    ]);
    expect([r.total, r.passed, r.skipped, r.failed], [3, 1, 1, 1]);
    expect(r.failedFiles, {'a_test.dart'});
    expect(r.failures.single.error, 'Expected: 1');
    expect(r.failures.single.line, 10);
    expect(r.durationMs, 500);
  });

  test('first error wins; dedupe by id', () {
    final r = collect([
      suite(0),
      group(1, 'tests a_test.dart'),
      start(3, 'tests a_test.dart t'),
      error(3, 'first'),
      error(3, 'second'),
      done(3, result: 'error'),
    ]);
    expect(r.failures.length, 1);
    expect(r.failures.single.error, 'first');
  });

  test('failure without an error event gets the fallback message', () {
    final r = collect([
      suite(0),
      group(1, 'tests a_test.dart'),
      start(3, 'x'),
      done(3, result: 'failure')
    ]);
    expect(r.failures.single.error, noExceptionMessage);
  });

  test('hidden loading failure marks the file failed', () {
    final r = collect([
      suite(0),
      start(2, 'loading test/a_test.dart', groups: []),
      error(2, 'Failed to load'),
      done(2, result: 'error', hidden: true),
    ]);
    expect(r.total, 0);
    expect(r.failedFiles, {'a_test.dart'});
    expect(r.failures.single.error, startsWith('failed to load'));
  });

  test('print, unknown type and non-JSON lines are tolerated', () {
    final r = collect([
      'not json',
      ev({'type': 'brand-new', 'time': 1}),
      suite(0),
      group(1, 'tests a_test.dart'),
      start(3, 'x'),
      ev({'type': 'print', 'time': 4, 'testID': 3, 'message': 'hello'}),
      error(3, 'boom'),
      done(3, result: 'failure'),
    ]);
    expect(parseEventLine('not json'), isNull);
    expect(parseEventLine(ev({'type': 'brand-new'})), isNull);
    expect(r.failures.single.prints, ['hello']);
  });

  test('done.time of 0 falls back to the wall clock', () {
    final r = collect([
      ev({'type': 'done', 'time': 0, 'success': true})
    ]);
    expect(r.durationMs, 1234);
  });
}
