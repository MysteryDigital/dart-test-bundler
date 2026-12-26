import 'dart:io';

import 'package:dart_test_bundler/dart_test_bundler.dart';

Future<void> main(List<String> args) async {
  exitCode = await runCli(args);
}
