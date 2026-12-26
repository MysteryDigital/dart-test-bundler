/// Bundles, runs and checks `dart test` suites: coverage gates, failure
/// cards and leak detection (`doctor`) for pure Dart packages.
library;

export 'src/bundle/bundle_generator.dart';
export 'src/bundle/sharding.dart';
export 'src/cli/runner.dart' show runCli;
export 'src/config/config.dart';
export 'src/coverage/coverage_gate.dart';
export 'src/coverage/lcov_parser.dart';
export 'src/discovery/file_classifier.dart';
export 'src/discovery/test_discovery.dart';
export 'src/doctor/bisect.dart';
export 'src/doctor/doctor_report.dart';
export 'src/doctor/leak_patterns.dart';
export 'src/runner/failure_formatter.dart';
export 'src/runner/json_events.dart';
export 'src/runner/result_collector.dart';
export 'src/store/failed_store.dart';
export 'src/store/report_repository.dart';
export 'src/util/ids.dart';
