import 'package:cargo_setu/business_card/model/card_config_model.dart';
import 'package:cargo_setu/business_card/services/card_config_service.dart';
import 'package:cargo_setu/network/api_request.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:get/get.dart';

enum CardOwnerType { company, staff }

/// Loads and saves one business card's config — construct one per owner
/// (company card vs. a staff member's personal card), not shared across both.
class CardConfigController extends GetxController {
  CardConfigController(this.ownerType);

  final CardOwnerType ownerType;
  final CardConfigService _service = CardConfigService();

  final Rx<CardConfigModel?> card = Rx<CardConfigModel?>(null);
  final RxBool isLoading = false.obs;
  final RxBool isSaving = false.obs;

  @override
  void onInit() {
    super.onInit();
    load();
  }

  Future<void> load() async {
    isLoading.value = true;
    try {
      final response = ownerType == CardOwnerType.company
          ? await _service.getCompanyCard()
          : await _service.getMyCard();
      final body = response.data;
      final dynamic raw = body is Map ? (body['data'] ?? body['dataList'] ?? body) : body;
      if (raw is Map) {
        card.value = CardConfigModel.fromJson(Map<String, dynamic>.from(raw));
      }
    } catch (e) {
      final msg = ApiRequest.formatErrorMessage(e, defaultMessage: 'Could not load the card');
      AppSnackbar.error(msg);
    } finally {
      isLoading.value = false;
    }
  }

  /// Saves the given look (layout + accent color + visible fields) over the current card.
  Future<bool> save({
    required String template,
    required String accentColor,
    required Set<String> visibleFields,
  }) async {
    final current = card.value;
    if (current == null) return false;
    isSaving.value = true;
    try {
      final updated = current.copyWith(template: template, accentColor: accentColor, visibleFields: visibleFields);
      final payload = updated.toUpdateJson();
      final response = ownerType == CardOwnerType.company
          ? await _service.updateCompanyCard(payload)
          : await _service.updateMyCard(payload);
      if (response.statusCode == 200) {
        card.value = updated;
        return true;
      }
      AppSnackbar.error('Could not save the card');
      return false;
    } catch (e) {
      final msg = ApiRequest.formatErrorMessage(e, defaultMessage: 'Could not save the card');
      AppSnackbar.error(msg);
      return false;
    } finally {
      isSaving.value = false;
    }
  }
}
