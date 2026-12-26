import 'package:args/command_runner.dart';

import '../config/config.dart';
import '../discovery/project_files.dart';
import 'console.dart';
import 'plan.dart';
import 'run_command.dart';

class BundleCommand extends Command<int> {
  BundleCommand(this.console) {
    addSharedRunFlags(argParser);
  }
  final Console console;

  @override
  String get name => 'bundle';
  @override
  String get description =>
      'Write the bundle files and format them. Runs no tests.';

  @override
  Future<int> run() async {
    final r = argResults!;
    final (root, _) = splitPositional(r);
    final err = checkPackage(root);
    if (err != null) usageException(err);
    final cfg = Config.load(root);
    cfg.warnings.forEach(console.warn);
    final project = loadProject(root, exclude: [
      ...cfg.exclude,
      ...(r['exclude'] as List<String>)
    ], standaloneGlobs: [
      ...cfg.standalone,
      ...(r['standalone'] as List<String>)
    ]);
    if (project.all.isEmpty) {
      console.line('No tests found');
      return 0;
    }
    final plan = await makePlan(
        root: root,
        project: project,
        faster: r['faster'] as bool,
        concurrency: parseConcurrency(r['concurrency'] as String),
        noBundle: false,
        console: console);
    for (final b in plan.bundleFiles) {
      console.line('wrote $b');
    }
    return 0;
  }
}
