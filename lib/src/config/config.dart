import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

const _known = {'min_coverage', 'coverage_exclude', 'exclude', 'standalone'};
const defaultCoverageExclude = ['lib/**.g.dart', 'lib/**.freezed.dart'];

/// Settings read from the `dart_test_bundler:` section of `pubspec.yaml`.
class Config {
  Config({
    this.minCoverage,
    this.coverageExclude = defaultCoverageExclude,
    this.exclude = const [],
    this.standalone = const [],
    this.warnings = const [],
  });

  final double? minCoverage;
  final List<String> coverageExclude;
  final List<String> exclude;
  final List<String> standalone;
  final List<String> warnings;

  /// Reads the `dart_test_bundler:` section of a pubspec.
  factory Config.fromPubspec(String text) {
    final Object? doc;
    try {
      doc = loadYaml(text);
    } on YamlException catch (e) {
      return Config(warnings: ['pubspec.yaml is not valid YAML: ${e.message}']);
    }
    final section = doc is Map ? doc['dart_test_bundler'] : null;
    if (section == null) return Config();
    if (section is! Map) {
      return Config(warnings: ['dart_test_bundler: must be a map']);
    }
    final warnings = <String>[
      for (final k in section.keys)
        if (!_known.contains(k)) 'unknown key in dart_test_bundler: $k',
    ];
    List<String>? list(String k) {
      final v = section[k];
      return v is List ? [for (final e in v) '$e'] : null;
    }

    final min = section['min_coverage'];
    return Config(
      minCoverage: min is num
          ? min.toDouble()
          : (min is String ? double.tryParse(min) : null),
      coverageExclude: list('coverage_exclude') ?? defaultCoverageExclude,
      exclude: list('exclude') ?? const [],
      standalone: list('standalone') ?? const [],
      warnings: warnings,
    );
  }

  static Config load(String root) {
    final f = File(p.join(root, 'pubspec.yaml'));
    return f.existsSync() ? Config.fromPubspec(f.readAsStringSync()) : Config();
  }
}
