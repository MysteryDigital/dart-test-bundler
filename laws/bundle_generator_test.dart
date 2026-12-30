import 'package:dart_test_bundler/dart_test_bundler.dart';
import 'package:lexlegis/lexlegis.dart';
import 'package:lexlegis/test.dart';

/// Every bundle imports each test file once, from outside test/, and never
/// reuses an import prefix.
class BundleImportsLaw extends Law {
  late List<BundleEntry> entries;

  @override
  void given() => entries = [];

  @override
  List<Action> actions() => [
        action('add', {'d': Gen.int(0, 3), 'i': Gen.int(0, 700)}, (a) {
          final i = a['i']! as int;
          if (entries.any((e) => e.index == i)) return;
          entries.add(BundleEntry("d${a['d']}/we'ird \$$i/x_test.dart", i));
        }),
      ];

  @override
  void check(C c) {
    final src = generateBundle(entries);
    final imports = src
        .split('\n')
        .where((l) => l.startsWith('import ') && l.contains('../'))
        .toList();
    c.verify(imports.length == entries.length, 'wrong number of imports');
    c.verify(imports.every((l) => l.startsWith("import '../../test/")),
        'an import does not point into test/');
    c.verify(
        RegExp(r'^\s+_\w+\.main\(\);$', multiLine: true)
                .allMatches(src)
                .length ==
            entries.length,
        'main() not called once per file');
    c.verify(
        RegExp(r"^    group\('", multiLine: true).allMatches(src).length ==
            entries.length,
        'a group is missing');
    c.verify(src.contains("group('tests'"), 'no root group');
    c.verify(entries.map((e) => e.prefix).toSet().length == entries.length,
        'a prefix was reused');
  }

  @override
  List<Rejection> rejections() => const [];
}

void main() => lawTest(() => BundleImportsLaw());
