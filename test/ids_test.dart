import 'package:dart_test_bundler/dart_test_bundler.dart';
import 'package:test/test.dart';

void main() {
  test('sequence', () {
    expect(importPrefix(0), '_a');
    expect(importPrefix(25), '_z');
    expect(importPrefix(26), '_A');
    expect(importPrefix(51), '_Z');
    expect(importPrefix(52), '_aa');
    expect(importPrefix(53), '_ab');
  });
  test('3000 ids are unique', () {
    expect({for (var i = 0; i < 3000; i++) importPrefix(i)}.length, 3000);
  });
}
