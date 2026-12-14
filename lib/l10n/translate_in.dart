import 'package:cargo_setu/l10n/hi.dart';
import 'package:get/get.dart' show Trans;

/// Translate a text into a given language instead of the app's language.
///
/// Used for texts that go to a customer (WhatsApp share texts): they follow the
/// customer's language (EN / HI), not the staff member's. With no language known,
/// the app's own language is used.
extension TranslateIn on String {
  String trIn(String? lang) {
    switch (lang?.toUpperCase()) {
      case 'HI':
        return hi[this] ?? this;
      case 'EN':
        return this;
      default:
        return tr;
    }
  }

  String trParamsIn(String? lang, Map<String, String> params) {
    final code = lang?.toUpperCase();
    if (code != 'HI' && code != 'EN') return trParams(params);
    var text = trIn(code);
    params.forEach((key, value) => text = text.replaceAll('@$key', value));
    return text;
  }
}
