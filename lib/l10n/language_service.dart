import 'dart:async';
import 'dart:developer';
import 'dart:ui';

import 'package:cargo_setu/network/api_request.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/util/url_const.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

/// The language the whole app runs in: English or Hindi (APP_LANGUAGE codes EN, HI).
///
/// The choice is kept on the phone and on the user's profile, so it follows them to
/// another phone. Every API call sends it as Accept-Language, so option labels and
/// server messages come back in the same language.
class LanguageService extends GetxService {
  static const storageKey = 'app_language';
  static const en = 'EN';
  static const hi = 'HI';

  static const english = Locale('en', 'US');
  static const hindi = Locale('hi', 'IN');

  final RxString code = en.obs;

  static LanguageService get to =>
      Get.isRegistered<LanguageService>() ? Get.find() : Get.put(LanguageService(), permanent: true);

  GetStorage? get _storage {
    try {
      return GetStorage();
    } catch (_) {
      return null; // tests without storage
    }
  }

  Locale get locale => localeOf(code.value);

  bool get isHindi => code.value == hi;

  static Locale localeOf(String? code) => code == hi ? hindi : english;

  /// Accept-Language for a stored code; with nothing stored, the phone's language.
  static String headerValueFrom(Object? stored) {
    final c = stored?.toString();
    if (c == hi) return 'hi';
    if (c == en) return 'en';
    return PlatformDispatcher.instance.locale.languageCode == 'hi' ? 'hi' : 'en';
  }

  @override
  void onInit() {
    super.onInit();
    final saved = _storage?.read(storageKey)?.toString();
    if (saved == en || saved == hi) {
      code.value = saved!;
    } else {
      // First start: Hindi phones start in Hindi.
      code.value = PlatformDispatcher.instance.locale.languageCode == 'hi' ? hi : en;
    }
  }

  /// Switches the whole app now. With [saveToProfile] the choice is stored on the user's profile.
  Future<void> change(String newCode, {bool saveToProfile = true}) async {
    final c = newCode == hi ? hi : en;
    code.value = c;
    _storage?.write(storageKey, c);
    await Get.updateLocale(localeOf(c));
    // Option labels come from the server in the chosen language.
    OptionController.to.clearAll();
    if (saveToProfile) unawaited(_saveToProfile(c));
  }

  /// After login: the profile's language wins; with none saved, save this phone's choice.
  void afterLogin(String? profileLanguage) {
    if (profileLanguage == en || profileLanguage == hi) {
      if (profileLanguage != code.value) unawaited(change(profileLanguage!, saveToProfile: false));
    } else {
      _storage?.write(storageKey, code.value);
      unawaited(_saveToProfile(code.value));
    }
  }

  Future<void> _saveToProfile(String c) async {
    try {
      await ApiRequest().put(url: Urls.profileLanguage, data: {'language': c});
    } catch (e) {
      log('Could not save language to profile: $e');
    }
  }
}
