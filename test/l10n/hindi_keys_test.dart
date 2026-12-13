import 'dart:io';

import 'package:cargo_setu/l10n/hi.dart';
import 'package:flutter_test/flutter_test.dart';

/// Every literal 'text'.tr in the translated screens needs a Hindi entry in lib/l10n/hi.dart.
void main() {
  const files = [
    'lib/widgets/app_drawer.dart',
    'lib/widgets/settings_screen.dart',
    'lib/dashboard/main_dashboard_screen.dart',
    'lib/dashboard/dashboard.dart',
    'lib/profile/profile_screen.dart',
    'lib/auth/login_screen.dart',
    'lib/l10n/language_picker.dart',
  ];
  final literal = RegExp(r"""(['"])((?:(?!\1)[^\\]|\\.)+)\1\.tr(?:Params)?\b""");

  test('translated screens have Hindi for every .tr text', () {
    final missing = <String>{};
    for (final f in files) {
      for (final m in literal.allMatches(File(f).readAsStringSync())) {
        final key = m.group(2)!.replaceAll(r'\n', '\n').replaceAll(r"\'", "'");
        if (!hi.containsKey(key)) missing.add('$f: $key');
      }
    }
    expect(missing, isEmpty, reason: 'Add these to lib/l10n/hi.dart');
  });
}
