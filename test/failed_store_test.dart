import 'dart:io';

import 'package:dart_test_bundler/dart_test_bundler.dart';
import 'package:test/test.dart';

void main() {
  late Directory d;
  late FailedStore store;
  setUp(() {
    d = Directory.systemTemp.createTempSync('dr_store_');
    store = FailedStore(d.path);
  });
  tearDown(() => d.deleteSync(recursive: true));

  test('writes sorted unique paths', () {
    store.write(['b_test.dart', 'a_test.dart', 'b_test.dart'],
        DateTime.utc(2024, 1, 2, 3, 4, 5));
    expect(store.read(), ['a_test.dart', 'b_test.dart']);
    expect(store.file.readAsStringSync(),
        contains('"updatedAt":"2024-01-02T03:04:05.000Z"'));
  });
  test('delete removes the file; missing reads as empty', () {
    store.write(['a'], DateTime.now());
    store.delete();
    expect(store.file.existsSync(), isFalse);
    expect(store.read(), isEmpty);
  });
  test('malformed JSON reads as empty', () {
    store.file.parent.createSync(recursive: true);
    store.file.writeAsStringSync('{nope');
    expect(store.read(), isEmpty);
  });
}
