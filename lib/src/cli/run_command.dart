import 'dart:io';

import 'package:args/args.dart';
import 'package:args/command_runner.dart';
import 'package:path/path.dart' as p;

import '../bundle/bundle_writer.dart';
import '../config/config.dart';
import '../coverage/coverage_gate.dart';
import '../coverage/coverage_runner.dart';
import '../discovery/project_files.dart';
import '../runner/dart_test_process.dart';
import '../runner/failure_formatter.dart';
import '../runner/json_events.dart';
import '../runner/progress_printer.dart';
import '../runner/result_collector.dart';
import '../store/failed_store.dart';
import '../store/report_repository.dart';
import '../util/git.dart';
import '../util/package_lock.dart';
import 'console.dart';
import 'plan.dart';

class RunOptions {
  RunOptions({
    required this.root,
    this.faster = false,
    this.concurrency = 3,
    this.coverage = false,
    this.minCoverage,
    this.failOnDrop = false,
    this.includeUnloaded = false,
    this.failed = false,
    this.noBundle = false,
    this.report = true,
    this.reportPartial = false,
    this.exclude = const [],
    this.standalone = const [],
    this.verbosity = Verbosity.normal,
    this.passthrough = const [],
  });
  final String root;
  final bool faster;
  final int concurrency;
  final bool coverage;
  final double? minCoverage;
  final bool failOnDrop;
  final bool includeUnloaded;
  final bool failed;
  final bool noBundle;
  final bool report;
  final bool reportPartial;
  final List<String> exclude;
  final List<String> standalone;
  final Verbosity verbosity;
  final List<String> passthrough;

  RunOptions withoutBundle() => RunOptions(
        root: root,
        faster: faster,
        concurrency: concurrency,
        coverage: coverage,
        minCoverage: minCoverage,
        failOnDrop: failOnDrop,
        includeUnloaded: includeUnloaded,
        failed: failed,
        noBundle: true,
        report: report,
        reportPartial: reportPartial,
        exclude: exclude,
        standalone: standalone,
        verbosity: verbosity,
        passthrough: passthrough,
      );
}

bool _hasUnionRule(String root) {
  final f = File(p.join(root, '.gitattributes'));
  return FileSystemEntity.typeSync(p.join(root, '.git')) ==
          FileSystemEntityType.notFound || // .git may be a file (worktree)

      (f.existsSync() && f.readAsStringSync().contains('report.csv'));
}

String _tail(String s, [int n = 25]) {
  final lines = s.trimRight().split('\n');
  return lines.sublist(lines.length > n ? lines.length - n : 0).join('\n');
}

Future<int> executeRun(RunOptions o, Console c) =>
    withPackageLock(o.root, () => _executeRun(o, c));

Future<int> _executeRun(RunOptions o, Console c) async {
  final root = o.root;
  final cfg = Config.load(root);
  cfg.warnings.forEach(c.warn);
  final project = loadProject(root,
      exclude: [...cfg.exclude, ...o.exclude],
      standaloneGlobs: [...cfg.standalone, ...o.standalone]);
  if (project.all.isEmpty) {
    c.line('No tests found');
    return 0;
  }

  final store = FailedStore(root);
  Set<String>? only;
  if (o.failed) {
    final previous = store.read();
    if (previous.isEmpty) {
      c.line(
          'No previous test failures recorded. All tests passed in the last run.');
      return 0;
    }
    only = {};
    for (final f in previous) {
      if (project.all.contains(f)) {
        only.add(f);
      } else {
        c.warn('test/$f no longer exists; dropped from the failed list');
      }
    }
    if (only.isEmpty) {
      store.delete();
      c.line(
          'No previous test failures recorded. All tests passed in the last run.');
      return 0;
    }
  }
  final partial = o.failed;
  final wantCoverage = coverageEnabled(
      coverage: o.coverage, cliMin: o.minCoverage, failOnDrop: o.failOnDrop);

  final plan = await makePlan(
      root: root,
      project: project,
      faster: o.faster,
      concurrency: o.concurrency,
      noBundle: o.noBundle,
      console: c,
      only: only);
  if (plan.paths.isEmpty) {
    c.line('No tests found');
    return 0;
  }
  if (wantCoverage) cleanCoverage(root);

  Process? child;
  final stopWatching = onTerminate(() {
    child?.kill();
    cleanBundleDir(root);
  });
  try {
    final collector = ResultCollector(root, project.all);
    final printer = ProgressPrinter(c, o.verbosity, collector);
    final argv = buildTestArgv(
      jobs: plan.jobs,
      coverageDir: wantCoverage ? rawCoverageDir : null,
      passthrough: o.passthrough,
      paths: plan.paths,
    );
    if (o.verbosity != Verbosity.quiet) c.line(c.bold('Launching your tests'));
    final raw = <String>[];
    final outcome = await runDart(root, argv,
        onLine: (l) {
          final e = parseEventLine(l);
          if (e == null) {
            raw.add(l);
            if (o.verbosity == Verbosity.verbose) c.line(l);
            return;
          }
          collector.add(e);
          printer.onEvent(e);
        },
        onStderrLine: o.verbosity == Verbosity.verbose ? c.error : null,
        onStart: (proc) => child = proc);
    printer.finish();
    collector.finish(outcome.wallClockMs);
    final res = collector.result;

    // One file that fails to compile fails the whole bundle. Run the files
    // directly so the broken file is named and the others still run.
    if (plan.bundleFiles.isNotEmpty &&
        res.failures.any((f) => f.file == null)) {
      c.warn('The bundle failed to load; running the files one by one.');
      return await _executeRun(o.withoutBundle(), c);
    }

    for (final f in res.failures) {
      c.line(formatFailure(f, color: c.color));
    }
    var ok = outcome.exitCode == 0 && res.failures.isEmpty;
    if (ok && (res.total == 0 || collector.unfinished > 0)) {
      // For example a test called exit(0) and ended the process early.
      ok = false;
      c.error('The test process ended before all tests finished '
          '(${collector.unfinished} unfinished, ${res.total} reported).');
    }
    if (outcome.exitCode != 0 && res.failures.isEmpty) {
      c.error(
          'dart test exited with code ${outcome.exitCode} and reported no test failures.');
      final text = outcome.stderrText.trim().isNotEmpty
          ? outcome.stderrText
          : raw.join('\n');
      if (text.trim().isNotEmpty) c.error(_tail(text));
    }

    // failed store
    if (res.failedFiles.isNotEmpty) {
      store.write(res.failedFiles, DateTime.now());
    } else if (ok) {
      // Only a run of every file can say that the earlier failures are fixed.
      if (o.passthrough.isEmpty && o.exclude.isEmpty) store.delete();
    } else {
      c.warn(
          'The run failed but no failing file could be mapped; the failed list is unchanged.');
    }

    // coverage
    double? pct;
    final repo = ReportRepository(root);
    final gateMessages = <String>[];
    if (wantCoverage) {
      try {
        pct = await buildLcov(root, cfg.coverageExclude,
            includeUnloaded: o.includeUnloaded);
      } on Object catch (e) {
        c.error('Could not build coverage: $e');
        c.error(
            'Add coverage as a dev dependency, or run: dart pub global activate coverage');
      }
      final gate = evaluateGate(
        pct: pct,
        min: effectiveMin(cli: o.minCoverage, pubspec: cfg.minCoverage),
        failOnDrop: o.failOnDrop,
        previous: o.failOnDrop ? repo.latestWithCoverage()?.coverage : null,
      );
      gateMessages.addAll(gate.messages);
      if (!gate.ok) ok = false;
    }

    // report row
    var reportNote = 'report row skipped';
    if (partial && !o.reportPartial) {
      reportNote = 'partial run, report row skipped';
    } else if (o.report) {
      repo.append(ReportRow(
        author: await gitConfig(root, 'user.name') ?? 'Unknown',
        email: await gitConfig(root, 'user.email') ?? 'unknown@local',
        tests: res.total,
        seconds: res.durationMs / 1000,
        success: ok,
        coverage: pct,
        timestamp: DateTime.now().toUtc(),
      ));
      reportNote = 'report row added to .testRocket/report.csv';
      if (!_hasUnionRule(root)) {
        reportNote += '\nhint: add ".testRocket/report.csv merge=union" '
            'to .gitattributes to avoid merge conflicts in the report';
      }
    }
    if (o.report) writeTimings(root, res.fileSeconds);

    // summary
    c.line('Tests: ${res.total}  Passed: ${res.passed}  Failed: ${res.failed}  '
        'Skipped: ${res.skipped}  Duration: ${(res.durationMs / 1000).toStringAsFixed(1)}s');
    if (wantCoverage) {
      c.line(pct == null
          ? 'Coverage: unavailable'
          : 'Coverage: ${pct.toStringAsFixed(1)}%');
    }
    gateMessages.forEach(c.line);
    c.line(reportNote);
    c.line(ok ? c.green('PASSED') : c.red('FAILED'));
    return ok ? 0 : 1;
  } finally {
    stopWatching();
    cleanBundleDir(root);
  }
}

class RunCommand extends Command<int> {
  final Console console;
  RunCommand(this.console) {
    addSharedRunFlags(argParser);
    argParser
      ..addFlag('coverage', help: 'Collect coverage.')
      ..addOption('min-coverage',
          help: 'Fail below this percent. Implies --coverage.')
      ..addFlag('fail-on-drop',
          help: 'Fail when coverage drops. Implies --coverage.')
      ..addFlag('include-unloaded',
          help: 'Count lib/ files that no test loads (zero hits). '
              'Default: only loaded files, like coverage:test_with_coverage.')
      ..addFlag('failed', help: 'Run only the files that failed last time.')
      ..addFlag('bundle',
          defaultsTo: true,
          help: 'Bundle the test files (--no-bundle runs them directly).')
      ..addFlag('report',
          defaultsTo: true, help: 'Append a row to .testRocket/report.csv.')
      ..addFlag('report-partial', help: 'Also append a row for partial runs.')
      ..addFlag('quiet', abbr: 'q', help: 'Failures and summary only.')
      ..addFlag('verbose',
          abbr: 'v', help: 'One line per test, with print output.');
  }

  @override
  String get name => 'run';
  @override
  String get description => 'Run the tests.';
  @override
  String get invocation =>
      '${runner!.executableName} run [path] [-- dart test args]';

  @override
  Future<int> run() async {
    final r = argResults!;
    final (root, pass) = splitPositional(r);
    final err = checkPackage(root);
    if (err != null) usageException(err);
    final min = r['min-coverage'] as String?;
    final minValue = min == null ? null : double.tryParse(min);
    if (min != null && minValue == null) {
      usageException('--min-coverage needs a number');
    }
    return executeRun(
      RunOptions(
        root: root,
        faster: r['faster'] as bool,
        concurrency: parseConcurrency(r['concurrency'] as String),
        coverage: r['coverage'] as bool,
        minCoverage: minValue,
        failOnDrop: r['fail-on-drop'] as bool,
        includeUnloaded: r['include-unloaded'] as bool,
        failed: r['failed'] as bool,
        noBundle: !(r['bundle'] as bool),
        report: r['report'] as bool,
        reportPartial: r['report-partial'] as bool,
        exclude: r['exclude'] as List<String>,
        standalone: r['standalone'] as List<String>,
        verbosity: r['verbose'] as bool
            ? Verbosity.verbose
            : (r['quiet'] as bool ? Verbosity.quiet : Verbosity.normal),
        passthrough: pass,
      ),
      console,
    );
  }
}

// Shared by run and bundle commands.

void addSharedRunFlags(ArgParser parser) {
  parser
    ..addFlag('faster',
        abbr: 'f', help: 'Split into shard bundles and run in parallel.')
    ..addOption('concurrency',
        abbr: 'c', defaultsTo: '3', help: 'Shard count and -j (1 to 16).')
    ..addMultiOption('exclude',
        help: 'Glob of test files to skip, relative to test/.')
    ..addMultiOption('standalone',
        help: 'Glob of test files that are never bundled.');
}

int parseConcurrency(String s) {
  final n = int.tryParse(s);
  if (n == null) {
    throw UsageException('--concurrency needs a whole number, got "$s"', '');
  }
  return n < 1 ? 1 : (n > 16 ? 16 : n);
}

/// Package root (last positional, default `.`) and the arguments after `--`.
(String, List<String>) splitPositional(ArgResults results) {
  final raw = results.arguments;
  final rest = results.rest;
  final dd = raw.indexOf('--');
  final pass = dd < 0 ? <String>[] : raw.sublist(dd + 1);
  final positional = rest.sublist(0, rest.length - pass.length);
  return (p.normalize(positional.isEmpty ? '.' : positional.last), pass);
}

String? checkPackage(String root) {
  if (!File(p.join(root, 'pubspec.yaml')).existsSync()) {
    return 'No pubspec.yaml in $root. Is this a Dart package?';
  }
  if (!Directory(p.join(root, 'test')).existsSync()) {
    return 'No test/ folder in $root.';
  }
  return null;
}
