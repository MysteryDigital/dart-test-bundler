import 'dart:convert';

/// Doctor exit code. A leak wins, then failures that reproduce alone,
/// then an inconclusive run.
int doctorExitCode({
  required bool leakFound,
  required bool failsAlone,
  required bool inconclusive,
}) {
  if (leakFound) return 1;
  if (failsAlone) return 2;
  if (inconclusive) return 3;
  return 0;
}

/// Findings for one test file that fails after another file ran.
class VictimReport {
  VictimReport({
    required this.file,
    required this.failsAlone,
    this.culprit,
    this.smallestWindow = const [],
    this.patterns = const [],
    this.probes = 0,
    this.exhausted = false,
  });
  final String file;
  final bool failsAlone;
  final String? culprit;
  final List<String> smallestWindow;

  /// Lines such as `leak_a_test.dart:3: top-level mutable state -> fix`.
  final List<String> patterns;
  final int probes;
  final bool exhausted;

  Map<String, Object?> toJson() => {
        'file': file,
        'failsAlone': failsAlone,
        'culprit': culprit,
        'smallestWindow': smallestWindow,
        'patterns': patterns,
        'probes': probes,
      };
}

/// Result of running the test files in one order.
class OrderReport {
  OrderReport(this.name, this.exitCode, this.failedFiles);
  final String name;
  final int exitCode;
  final List<String> failedFiles;
  Map<String, Object?> toJson() =>
      {'name': name, 'exitCode': exitCode, 'failedFiles': failedFiles};
}

/// The full result of a `doctor` run.
class DoctorReport {
  DoctorReport({
    required this.exitCode,
    required this.baseline,
    required this.victims,
    required this.orders,
    required this.seed,
    this.note,
  });
  final int exitCode;
  final OrderReport? baseline;
  final List<VictimReport> victims;
  final List<OrderReport> orders;
  final int seed;
  final String? note;

  Map<String, Object?> toJson() => {
        'schema': 1,
        'exitCode': exitCode,
        'baseline': baseline?.toJson(),
        'victims': [for (final v in victims) v.toJson()],
        'orders': [for (final o in orders) o.toJson()],
        'seed': seed,
      };

  String toJsonText() => const JsonEncoder.withIndent('  ').convert(toJson());

  String toMarkdown() {
    final b = StringBuffer()
      ..writeln('# dart_test_bundler doctor')
      ..writeln()
      ..writeln('## Summary')
      ..writeln()
      ..writeln('Exit code: $exitCode (${_meaning(exitCode)})')
      ..writeln('Seed: $seed');
    if (note != null) b.writeln(note);
    b
      ..writeln()
      ..writeln('## Victims')
      ..writeln();
    if (victims.isEmpty) {
      b.writeln('No victims.');
    } else {
      b
        ..writeln('| Victim | Alone | Culprit | Probes |')
        ..writeln('|---|---|---|---|');
      for (final v in victims) {
        final culprit = v.failsAlone
            ? '-'
            : v.culprit ??
                (v.exhausted
                    ? 'probe budget used up'
                    : 'no single culprit (multi-file leak)');
        b.writeln(
            '| ${v.file} | ${v.failsAlone ? 'fails (real bug)' : 'passes'} '
            '| $culprit | ${v.probes} |');
      }
      for (final v in victims) {
        b
          ..writeln()
          ..writeln('### ${v.file}')
          ..writeln();
        if (v.failsAlone) {
          b.writeln(
              'It fails when run alone. This is a real failure, not a leak.');
        } else if (v.culprit != null) {
          b.writeln(
              'It fails only after `${v.culprit}` ran in the same isolate.');
        } else if (v.smallestWindow.isNotEmpty) {
          b.writeln('Smallest failing window: ${v.smallestWindow.join(', ')}');
        }
        if (v.patterns.isNotEmpty) {
          b
            ..writeln()
            ..writeln('Evidence and suggested fixes:');
          for (final l in v.patterns) {
            b.writeln('- $l');
          }
        }
        b
          ..writeln()
          ..writeln('Rerun:')
          ..writeln('- `dart test test/${v.file}`');
        if (v.culprit != null) {
          b.writeln('- `dart test test/${v.culprit} test/${v.file}`');
        }
      }
    }
    return b.toString();
  }
}

String _meaning(int c) => switch (c) {
      0 => 'no problem found',
      1 => 'isolation leak found',
      2 => 'failures reproduce alone',
      _ => 'inconclusive',
    };
