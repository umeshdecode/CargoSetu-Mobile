import 'dart:developer';

import 'package:cargo_setu/network/api_request.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/util/url_const.dart';
import 'package:get/get.dart';

/// Loads and caches server-managed option lists for dropdowns and choice cards.
class OptionController extends GetxController {
  // Created on first use so the controller can be built without storage (e.g. in tests).
  ApiRequest get _api => ApiRequest();

  final RxMap<String, List<OptionItem>> lists = <String, List<OptionItem>>{}.obs;
  final RxBool isLoading = false.obs;
  final RxnString error = RxnString();

  static OptionController get to =>
      Get.isRegistered<OptionController>() ? Get.find() : Get.put(OptionController(), permanent: true);

  List<OptionItem> list(String listCode) => lists[listCode] ?? const [];

  OptionItem? find(String listCode, String? code) {
    if (code == null) return null;
    for (final o in list(listCode)) {
      if (o.code == code) return o;
    }
    return null;
  }

  String labelOf(String listCode, String? code) => find(listCode, code)?.label ?? (code ?? '');

  String? defaultCode(String listCode) {
    final items = list(listCode);
    if (items.isEmpty) return null;
    return items.firstWhere((o) => o.isDefault, orElse: () => items.first).code;
  }

  /// Drops every loaded list, so screens fetch labels again (after a language change).
  void clearAll() => lists.clear();

  /// Loads APP_LANGUAGE through the public endpoint, for the language picker on login.
  Future<bool> loadAppLanguages() async {
    if (lists.containsKey(OptionLists.appLanguage)) return true;
    try {
      final response = await _api.get(url: '${Urls.options}/${OptionLists.appLanguage}');
      final rows = (response.data as Map)['dataList'] as List?;
      if (rows == null) throw Exception('No languages');
      lists[OptionLists.appLanguage] =
          rows.map((e) => OptionItem.fromJson(Map<String, dynamic>.from(e as Map))).toList();
      return true;
    } catch (e) {
      log('Failed to load languages: $e');
      return false;
    }
  }

  /// Loads COUNTRY_DIAL_CODE through the public single-list endpoint, so login and
  /// signup can show it before the user has a token.
  Future<bool> loadDialCodes() async {
    if (lists.containsKey(OptionLists.countryDialCode)) return true;
    try {
      final response = await _api.get(url: '${Urls.options}/${OptionLists.countryDialCode}');
      final rows = (response.data as Map)['dataList'] as List?;
      if (rows == null) throw Exception('No dial codes');
      lists[OptionLists.countryDialCode] =
          rows.map((e) => OptionItem.fromJson(Map<String, dynamic>.from(e as Map))).toList();
      return true;
    } catch (e) {
      log('Failed to load dial codes: $e');
      return false;
    }
  }

  /// Fetches any of [listCodes] not loaded yet (all of them with [force]).
  Future<bool> load(List<String> listCodes, {bool force = false}) async {
    final missing = force ? listCodes : listCodes.where((c) => !lists.containsKey(c)).toList();
    if (missing.isEmpty) return true;
    // Screens often start this while they are being built (Get.put in a field). Changing
    // isLoading right away would rebuild other Obx widgets mid-build and throw
    // "setState() or markNeedsBuild() called during build", so let the build finish first.
    await Future<void>.delayed(Duration.zero);
    isLoading.value = true;
    error.value = null;
    try {
      final response = await _api.get(url: Urls.options, queryParams: {'lists': missing.join(',')});
      final data = (response.data as Map)['data'] as Map?;
      if (data == null) throw Exception('No option data');
      data.forEach((key, value) {
        lists[key.toString()] = (value as List)
            .map((e) => OptionItem.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      });
      return true;
    } catch (e) {
      log('Failed to load options $missing: $e');
      error.value = 'Could not load options. Check your connection and try again.'.tr;
      return false;
    } finally {
      isLoading.value = false;
    }
  }
}
