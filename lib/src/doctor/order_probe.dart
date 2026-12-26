import 'dart:io';

import 'package:path/path.dart' as p;

import '../bundle/bundle_generator.dart';
import '../bundle/bundle_writer.dart';
import '../runner/dart_test_process.dart';
import '../runner/json_events.dart';
import '../runner/result_collector.dart';

class OrderResult {
  OrderResult(this.exitCode, this.failedFiles, this.stderrText, this.total);
  final int exitCode;
  final Set<String> failedFiles;
  final String stderrText;
  final int total;
  bool get passed => exitCode == 0;
}

/// Runs files in a chosen order (one generated suite) or alone.
class OrderProbe {
  OrderProbe(this.root, this.allFiles);
  final String root;

  /// Global sorted list; fixes import prefixes.
  final List<String> allFiles;
  var _seq = 0;

  Future<OrderResult> _run(List<String> paths, Iterable<String> known) async {
    final c = ResultCollector(root, known);
    final out = await runDart(root, buildTestArgv(paths: paths), onLine: (l) {
      final e = parseEventLine(l);
      if (e != null) c.add(e);
    });
    return OrderResult(
        out.exitCode, c.result.failedFiles, out.stderrText, c.result.total);
  }

  /// Results of the generated suite that imports [files] in this order.
  Future<OrderResult> ordered(List<String> files) async {
    final name = 'doctor_${_seq++}.dart';
    final src = generateBundle([
      for (final f in files) BundleEntry(f, allFiles.indexOf(f)),
    ]);
    final rel = writeBundleFile(root, name, src);
    try {
      return await _run([rel], files);
    } finally {
      final f = File(p.join(root, rel));
      if (f.existsSync()) f.deleteSync();
    }
  }

  /// Result of `dart test <file>` alone.
  Future<OrderResult> isolated(String file) => _run(['test/$file'], [file]);
}
