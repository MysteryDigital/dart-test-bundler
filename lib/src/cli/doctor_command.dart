import 'package:args/command_runner.dart';

import '../doctor/doctor_runner.dart';
import 'console.dart';
import 'run_command.dart';

class DoctorCommand extends Command<int> {
  DoctorCommand(this.console) {
    argParser
      ..addMultiOption('suspect',
          help: 'Victim candidate (skips the baseline).')
      ..addOption('max-victims', defaultsTo: '5')
      ..addOption('max-probes', defaultsTo: '60')
      ..addOption('output',
          abbr: 'o', help: 'Markdown report (default .testRocket/doctor.md).')
      ..addFlag('json', help: 'Also write doctor.json.')
      ..addOption('seed', help: 'Seed of the random-order probe.')
      ..addFlag('probe-orders',
          defaultsTo: null,
          help: 'Probe reversed and shuffled orders (default: on with --seed).')
      ..addMultiOption('exclude', help: 'Glob of test files to skip.')
      ..addFlag('verbose', abbr: 'v');
  }
  final Console console;

  @override
  String get name => 'doctor';
  @override
  String get description => 'Find test files that leak state into other files.';

  int _int(String key, int min) {
    final v = int.tryParse(argResults![key] as String);
    if (v == null || v < min) {
      usageException('--$key needs a whole number >= $min');
    }
    return v;
  }

  @override
  Future<int> run() async {
    final r = argResults!;
    final (root, _) = splitPositional(r);
    final err = checkPackage(root);
    if (err != null) usageException(err);
    final seed = r['seed'] as String?;
    if (seed != null && int.tryParse(seed) == null) {
      usageException('--seed needs a whole number');
    }
    return runDoctor(
        DoctorOptions(
          root: root,
          suspects: r['suspect'] as List<String>,
          maxVictims: _int('max-victims', 1),
          maxProbes: _int('max-probes', 1),
          output: r['output'] as String?,
          json: r['json'] as bool,
          seed: seed == null ? null : int.parse(seed),
          probeOrders: r['probe-orders'] as bool?,
          exclude: r['exclude'] as List<String>,
          verbose: r['verbose'] as bool,
        ),
        console);
  }
}
