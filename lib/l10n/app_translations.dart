import 'package:cargo_setu/l10n/hi.dart';
import 'package:get/get.dart';

/// GetX translations. English needs no map: a missing key shows the key, which is the English text.
class AppTranslations extends Translations {
  @override
  Map<String, Map<String, String>> get keys => {
        'en_US': const {},
        'hi_IN': hi,
      };
}
