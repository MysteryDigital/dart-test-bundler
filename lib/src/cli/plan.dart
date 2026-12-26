import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../bundle/bundle_writer.dart';
import '../bundle/sharding.dart';
import '../discovery/project_files.dart';
import 'console.dart';

class Plan {
  Plan(this.project, this.paths, this.jobs, this.bundleFiles);
  final ProjectFiles project;

  /// Arguments for `dart test`, relative to the package root.
  final List<String> paths;
  final int? jobs;
  final List<String> bundleFiles;
}

Map<String, double> readTimings(String root) {
  final f = File(p.join(root, '.testRocket', 'timings.json'));
  if (!f.existsSync()) return {};
  try {
    final m = json.decode(f.readAsStringSync()) as Map;
    return {
      for (final e in m.entries) e.key as String: (e.value as num).toDouble()
    };
  } on Object {
    return {};
  }
}

void writeTimings(String root, Map<String, double> fresh) {
  if (fresh.isEmpty) return;
  final merged = {...readTimings(root), ...fresh};
  final f = File(p.join(root, '.testRocket', 'timings.json'));
  f.parent.createSync(recursive: true);
  f.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(merged));
}

/// Writes the bundle files and works out the `dart test` paths.
/// [only] narrows the run to these files (for `--failed`).
Future<Plan> makePlan({
  required String root,
  required ProjectFiles project,
  required bool faster,
  required int concurrency,
  required bool noBundle,
  required Console console,
  Set<String>? only,
}) async {
  bool keep(String f) => only == null || only.contains(f);
  final bundleable = project.bundleable.where(keep).toList();
  final standalone = project.standalone.where(keep).toList();
  for (final f in project.partOf) {
    console.line('note: test/$f is a part file; it runs through its owner');
  }
  final c = clampConcurrency(concurrency);

  if (noBundle) {
    final all = [...bundleable, ...standalone]..sort();
    return Plan(
        project,
        [for (final f in all) 'test/$f'],
        faster ? clampConcurrency(c < all.length ? c : all.length) : null,
        const []);
  }

  console.line('${bundleable.length} bundled, ${standalone.length} standalone');
  ensureIgnoreFiles(root);
  final shards = faster
      ? shard(bundleable, c, timings: readTimings(root))
      : (bundleable.isEmpty ? <List<String>>[] : [bundleable]);
  final bundles = await writeBundles(root, shards, project.indexOf,
      numbered: faster, warn: console.warn);
  final jobs = faster ? clampConcurrency(shards.length) : null;
  return Plan(project, [...bundles, for (final f in standalone) 'test/$f'],
      jobs, bundles);
}
