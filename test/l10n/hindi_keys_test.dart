import 'dart:io';

import 'package:cargo_setu/l10n/hi.dart';
import 'package:flutter_test/flutter_test.dart';

/// Every literal 'text'.tr anywhere in lib/ needs a Hindi entry in lib/l10n/hi.dart,
/// and every Hindi entry keeps the same @placeholders as its English key.
void main() {
  final literal = RegExp(r"""(['"])((?:(?!\1)[^\\]|\\.)+)\1\.tr(?:Params)?\b""");
  final param = RegExp(r'@[A-Za-z_]\w*');

  List<File> dartFiles() => Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart') && !f.path.contains('${Platform.pathSeparator}l10n${Platform.pathSeparator}hi.dart'))
      .toList();

  test('every .tr text in lib has Hindi', () {
    final missing = <String>{};
    for (final f in dartFiles()) {
      for (final m in literal.allMatches(f.readAsStringSync())) {
        final key = m.group(2)!.replaceAll(r'\n', '\n').replaceAll(r"\'", "'").replaceAll(r'\$', r'$');
        if (!hi.containsKey(key)) missing.add('${f.path}: $key');
      }
    }
    expect(missing, isEmpty, reason: 'Add these to lib/l10n/hi.dart');
  });

  test('Hindi keeps every @placeholder of the English text', () {
    final bad = <String>[];
    hi.forEach((en, hindi) {
      // '@secss' is GetX's way of writing "@secs" followed by "s", so compare by prefix.
      final a = param.allMatches(en).map((m) => m[0]!).toSet();
      final b = param.allMatches(hindi).map((m) => m[0]!).toSet();
      final ok = a.every((x) => b.any(x.startsWith)) && b.every((y) => a.any((x) => x.startsWith(y)));
      if (!ok) bad.add(en);
    });
    expect(bad, isEmpty);
  });
}
