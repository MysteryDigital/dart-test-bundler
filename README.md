# dart_test_bundler

dart_test_bundler is a command line tool for `dart test`. It needs only the Dart SDK. It does not need Flutter.

It does four jobs:

- It groups your test files into bundles and runs them with `dart test`.
- It shows each failure in a short card, with a command to run the file again.
- It checks coverage against a minimum and against the last run.
- It finds test files that change the result of other test files (`doctor`).

dart_test_bundler makes no network requests. It needs `dart`. If you want your name in the report, it also needs `git`.

## Origin

dart_test_bundler is a port of [test_rocket](https://pub.dev/packages/test_rocket) by Rishab Jaiswal. The original is a test runner for Flutter. We ported its behaviour to pure Dart, so you can use it in packages that do not use Flutter. The idea, the commands, and the report format come from the original work. We wrote the code from the public documentation and behaviour. It has no code from test_rocket. Thank you to Rishab Jaiswal for the original library.

## Install

Run it from a checkout of this package:

    dart pub get
    dart run dart_test_bundler run path/to/your/package

Or activate it:

    dart pub global activate --source path .
    dartTestBundler run

The package you test must have `test` as a dev dependency. For coverage you also need `dart pub get` to have run in that package.

## Commands

The package root is the last argument. The default is the current folder. The folder must have `pubspec.yaml` and `test/`. If not, the exit code is 2.

### run

    dartTestBundler run [path] [flags] [-- extra dart test arguments]

| Flag | Meaning |
|---|---|
| `--faster`, `-f` | Split the files into shard bundles. Run them in parallel. |
| `--concurrency`, `-c <n>` | Shard count and `dart test -j`. From 1 to 16. The default is 3. Used only with `--faster`. |
| `--coverage` | Collect coverage. |
| `--min-coverage <pct>` | If coverage is below this value, the run fails. Turns coverage on. |
| `--fail-on-drop` | If coverage is below the last recorded value, the run fails. Turns coverage on. |
| `--include-unloaded` | Count `lib/` files that no test loads, with zero hits. Off by default. See Coverage. |
| `--failed` | Run only the files that failed last time. |
| `--no-bundle` | Run the files directly. No generated bundle. |
| `--no-report` | Do not add a row to `.testRocket/report.csv`. |
| `--report-partial` | Also add a row for `--failed` runs. |
| `--exclude <glob>` | Skip test files. The glob is relative to `test/`. Can be repeated. |
| `--standalone <glob>` | Never bundle these files. Can be repeated. |
| `--quiet`, `-q` | Show failures and the summary only. |
| `--verbose`, `-v` | Show each test start and end, and the test output. |

Everything after `--` goes to `dart test`. For example: `dartTestBundler run -- --tags fast`.

Exit codes: 0 means all tests passed and all gates passed. 1 means a test failed, `dart test` failed, or a coverage gate failed. 2 means a usage error.

If `dart test` fails and finds no test failure (for example a compile error), dart_test_bundler prints the end of the error output. It exits with 1.

### bundle

    dartTestBundler bundle [path] [--faster -c n] [--exclude glob]

Writes and formats the bundle files in `.dart_tool/dart_test_bundler/`. Runs no tests. The files stay there until the next `run` or `bundle`.

### doctor

    dartTestBundler doctor [path] [flags]

See "Doctor" below. Flags:

- `--suspect <file>`: you can repeat it. It skips the baseline.
- `--max-victims <n>`: the default is 5.
- `--max-probes <n>`: the default is 60.
- `--output`, `-o <file>`: the default is `.testRocket/doctor.md`.
- `--json`: also writes `doctor.json` next to it.
- `--seed <n>`, `--[no-]probe-orders`, `--verbose`.

Exit codes:

- 0: no problem found.
- 1: a leak was found.
- 2: the failures also happen when the file runs alone (a real bug).
- 3: the result is not clear (for example the baseline did not compile).

### hook install

    dartTestBundler hook install [path] [--force]

Writes `.git/hooks/pre-commit`. The hook runs `dartTestBundler run --faster --coverage` and adds `.testRocket/report.csv`. It does not replace an existing hook unless you pass `--force`.

## Configuration

Add a section to the `pubspec.yaml` of the package you test:

    dart_test_bundler:
      min_coverage: 80
      coverage_exclude:
        - 'lib/**.g.dart'
      exclude: ['integration/**']
      standalone: ['special/**']

- `min_coverage` is a default threshold. It does not turn coverage on. Use `--coverage` for that.
- `coverage_exclude` lists globs for the paths in the lcov file. The default is `lib/**.g.dart` and `lib/**.freezed.dart`.
- `exclude` lists test files to skip.
- `standalone` lists test files that are never bundled.

A flag on the command line wins over the pubspec. An unknown key gives a warning.

## How bundling works

dart_test_bundler finds the files that end in `_test.dart` under `test/`. It skips `test/fixtures/`. It writes one Dart file for each shard to `.dart_tool/dart_test_bundler/`, outside `test/`, so a test that scans `test/` never sees the generated files. Each bundle imports its test files by relative path (`../../test/...`) and calls their `main` inside a group. The group name is `tests` followed by the file path. All bundles run in one `dart test` process. `run` deletes the bundle files when it ends, also when the tests fail, and when you stop it with Ctrl+C (SIGINT) or SIGTERM. Files are created with the default umask. dart_test_bundler never changes file modes.

### Files that are not bundled

These files run as their own suite, in the same `dart test` call:

- Files with a library annotation: `@TestOn`, `@Tags`, `@Timeout`, `@Skip`, `@OnPlatform` or `@Retry`. A bundle drops these.
- Files whose `main` takes required arguments, or is `async`, or returns a `Future`.
- Files that import `dart:html` or `dart:js_interop`.
- Files that match `--standalone` or the pubspec `standalone` list.

Files with `part of` are skipped with a note. They run through their owner.

### The price of bundling

All files in one bundle share one isolate. Top-level state, singletons and `setUpAll` are shared between those files. A test can pass alone and fail in a bundle. Use `dartTestBundler doctor` to find the cause. Use `--no-bundle` to run without bundles.

### Speed

For pure Dart, `dart test` already loads each file as its own suite. Bundling mostly reduces the cost of loading many suites. The gain depends on your package. Measure `dartTestBundler run` against `dartTestBundler run --faster` and `--no-bundle` before you rely on it. `--no-bundle` uses the same parser, report, failed list and coverage as the other modes.

## Failed files

After each run dart_test_bundler writes `.dart_tool/dart_test_bundler/failed_tests.json`. It holds the files that failed. If a run passes, the file is deleted. If a run fails and no file can be found for the failure, the old list stays and a warning shows. `run --failed` runs only the listed files. It does not add a report row (use `--report-partial` to add one).

## Coverage

dart_test_bundler runs `dart test --coverage=coverage/raw`. It converts the result in process with the `coverage` package and writes `coverage/lcov.info`. It drops the files that match `coverage_exclude`. The percent is `LH / LF * 100`, with one decimal. By default only the `lib/` files that the tests load appear in the result. This is the same definition as `dart run coverage:test_with_coverage`, so the numbers are comparable. A file that no test imports is not counted. With `--include-unloaded`, every `lib/**.dart` file that no test loaded is added with all its code lines at zero hits. The percent drops, and `--min-coverage` and `--fail-on-drop` use that same lcov file. The count of lines in an unloaded file is a text heuristic (no comments, directives or lone braces). Do not compare a percent from a run with the flag to one from a run without it. `--fail-on-drop` compares with the last report row, so keep the flag the same between runs.

- If the percent is below 80, `--min-coverage 80` fails the run. A value that is equal passes.
- `--fail-on-drop` compares with the newest row in `report.csv` that has a coverage value. If there is none, it passes and prints `baseline set`.
- If coverage is required and cannot be measured, the run fails.

## Files that dart_test_bundler writes

`run` writes only these: `coverage/` (with `--coverage`), `.testRocket/` (the report and the timings, unless `--no-report`) and `.dart_tool/dart_test_bundler/`. It never edits `.gitignore`, `.gitattributes` or any file in your tests. In a git repository, when `.gitattributes` has no rule for the report, `run` prints a hint to add `.testRocket/report.csv merge=union`.

## Report

Each full run adds a row to `.testRocket/report.csv`:

    Author,Email,Tests count,Time(s),Status,Code Coverage,Timestamp

The format matches the report of test_rocket. Author and email come from `git config`. The time stamp is UTC, like `25/Dec/2026:16:00:00 +0000`. We suggest this in `.gitignore`:

    .testRocket/*
    !.testRocket/report.csv

The folder `.testRocket/` also holds `timings.json` (seconds for each file). With `--faster`, dart_test_bundler uses it to balance the shards. Without it the split is by position.

## Doctor

A leak is a file that fails only after another file ran before it in the same isolate. `doctor` works like this:

1. It runs all bundleable files in sorted order as one suite (the baseline).
2. If you pass `--seed`, or `--probe-orders`, it also runs the reversed and a shuffled order.
3. Each file that fails is a victim. dart_test_bundler runs it alone. If it fails alone, it is a real failure.
4. If it passes alone, dart_test_bundler looks for the file before it that causes the failure. It tries the files that match a leak pattern first. Then it halves the list of files until one file is left.
5. It scans the culprit and the victim for common causes, such as global state or `setUpAll`, and suggests a fix.

It writes `.testRocket/doctor.md` and, with `--json`, `.testRocket/doctor.json`. The generated `doctor_*.dart` files are always deleted.

## Attribution

dart_test_bundler is an independent reimplementation of the behaviour of test_rocket. It has no code from test_rocket. dart_test_bundler uses the MIT license. See `LICENSE`.

## Not in this version

`trends`, `activate`, an MCP server, one process per shard, and CI sharding.

## Laws (invariant tests)

`laws/` holds [lexlegis](https://github.com/quodlex/lexlegis-dart) laws. They run random sequences and check invariants: shards partition the files, the lcov percent stays in range, the coverage gate never passes a drop, and (end to end, through the real CLI on a fixture package) the exit code follows the bug, the test total does not depend on the mode, and the report has one row per full run. Run them with `dart run lexlegis`. A pass is not proof, only that the search found nothing.
