import 'package:args/command_runner.dart';

import 'bundle_command.dart';
import 'console.dart';
import 'doctor_command.dart';
import 'hook_command.dart';
import 'run_command.dart';

/// Runs the CLI and returns the exit code: 0 ok, 1 failure, 2 usage, doctor 0..3.
Future<int> runCli(List<String> args, {Console? console}) async {
  final c = console ?? Console();
  final runner = CommandRunner<int>(
      'dartTestBundler', 'Speeds up and instruments dart test. Pure Dart.')
    ..addCommand(RunCommand(c))
    ..addCommand(BundleCommand(c))
    ..addCommand(DoctorCommand(c))
    ..addCommand(HookCommand(c));
  try {
    return await runner.run(args) ?? 0;
  } on UsageException catch (e) {
    c.error(e.message);
    if (e.usage.isNotEmpty) c.error(e.usage);
    return 2;
  }
}
