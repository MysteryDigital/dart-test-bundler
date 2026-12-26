import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:path/path.dart' as p;

import 'console.dart';
import 'run_command.dart';

const hookScript = '''#!/bin/sh
set -e
dartTestBundler run --faster --coverage
git add .testRocket/report.csv .gitattributes
''';

class HookCommand extends Command<int> {
  HookCommand(Console console) {
    addSubcommand(_Install(console));
  }
  @override
  String get name => 'hook';
  @override
  String get description => 'Git hook helpers.';
}

class _Install extends Command<int> {
  _Install(this.console) {
    argParser.addFlag('force', help: 'Overwrite an existing hook.');
  }
  final Console console;

  @override
  String get name => 'install';
  @override
  String get description => 'Write .git/hooks/pre-commit.';

  @override
  Future<int> run() async {
    final (root, _) = splitPositional(argResults!);
    final gitDir = Directory(p.join(root, '.git'));
    if (!gitDir.existsSync()) {
      console.error('No .git folder in $root.');
      return 2;
    }
    final hook = File(p.join(gitDir.path, 'hooks', 'pre-commit'));
    if (hook.existsSync() && !(argResults!['force'] as bool)) {
      console.error('${hook.path} exists. Use --force to overwrite it.');
      return 2;
    }
    hook.parent.createSync(recursive: true);
    hook.writeAsStringSync(hookScript);
    if (!Platform.isWindows) await Process.run('chmod', ['755', hook.path]);
    console.line('wrote ${hook.path}');
    return 0;
  }
}
