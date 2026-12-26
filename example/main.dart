import 'package:dart_test_bundler/dart_test_bundler.dart';

/// Runs the same code as `dartTestBundler run` on the current package.
Future<void> main(List<String> args) async {
  final code = await runCli(['run', ...args]);
  print('exit code: $code');
}
