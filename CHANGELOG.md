# Changelog

## Unreleased

- Coverage now counts only the `lib/` files that tests load, like `coverage:test_with_coverage`. Before, every unloaded `lib/` file was added with zero hits, which lowered the percent. The README said the opposite. Add `--include-unloaded` to get the old behavior. The gate uses the same lcov file in both modes.
- Generated bundle files now go to `.dart_tool/dart_test_bundler/` instead of `test/test_bundle/`. A test that scans `test/` no longer sees them. The failed list and the lock file moved there too.
- `run` deletes its bundle files when it ends, also when the tests fail or when SIGINT or SIGTERM stops it. It then stops the `dart test` process it started.
- `run` and `doctor` no longer edit `.gitignore` or `.gitattributes`. `run` prints a hint when the report has no `merge=union` rule. The pre-commit hook no longer runs `git add .gitattributes`.

## 0.0.2

- Fix the package archive: `lib/src/coverage/` is now included.
- Add API documentation and an `example/`.

## 0.0.1

- Commands: `run`, `bundle`, `doctor`, `hook install`.
- Bundling with sharding. Timing based balancing uses `.testRocket/timings.json` when it exists.
- Failed file list and `run --failed`.
- Coverage with `--coverage`, `--min-coverage` and `--fail-on-drop`.
- `doctor` finds files that leak state into other files.
- `.testRocket/report.csv` is compatible with the report of test_rocket.
- Not in this version: `trends`, `activate`, an MCP server, CI sharding, one process per shard.
