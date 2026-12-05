import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:get/get.dart';

import '../models/quotation_model.dart';
import '../services/quotation_api.dart';

/// Saved quotations, newest first, with status chips and search.
class QuotationListController extends GetxController {
  QuotationListController({this.customerId, this.shiftingId, QuotationApi? api}) : _api = api ?? QuotationApi();

  /// Limits the list to one customer or shifting (from the customer screens).
  final int? customerId;
  final int? shiftingId;
  final QuotationApi _api;

  final RxList<QuotationModel> items = <QuotationModel>[].obs;
  final RxString status = ''.obs;
  final RxString query = ''.obs;
  final RxBool isLoading = false.obs;
  final RxBool hasMore = true.obs;
  final RxnString error = RxnString();
  final RxInt total = 0.obs;

  int _page = 0;
  int _seq = 0;
  static const _pageSize = 20;

  @override
  void onInit() {
    super.onInit();
    OptionController.to.load(OptionLists.quotation);
    debounce(query, (_) => refreshList(), time: const Duration(milliseconds: 450));
    refreshList();
  }

  List<OptionItem> get statuses => OptionController.to.list(OptionLists.quotationStatus);

  void setStatus(String s) {
    if (status.value == s) return;
    status.value = s;
    refreshList();
  }

  Future<void> refreshList() => _load(reset: true);

  Future<void> loadMore() async {
    if (isLoading.value || !hasMore.value) return;
    await _load(reset: false);
  }

  Future<void> _load({required bool reset}) async {
    final seq = ++_seq;
    if (reset) {
      _page = 0;
      hasMore.value = true;
    }
    isLoading.value = true;
    error.value = null;
    try {
      final page = await _api.list(
        status: status.value,
        customerId: customerId,
        shiftingId: shiftingId,
        query: query.value,
        page: _page,
        size: _pageSize,
      );
      if (seq != _seq) return;
      if (reset) {
        items.assignAll(page.items);
      } else {
        items.addAll(page.items);
      }
      total.value = page.totalRecords;
      _page++;
      hasMore.value = _page < page.totalPages;
    } catch (e) {
      if (seq == _seq) error.value = QuotationApi.messageOf(e);
    } finally {
      if (seq == _seq) isLoading.value = false;
    }
  }

  /// Puts a changed quotation in place (or at the top if new) without a reload.
  void upsert(QuotationModel q) {
    final i = items.indexWhere((e) => e.uuid == q.uuid);
    if (i >= 0) {
      items[i] = q;
    } else {
      items.insert(0, q);
      total.value++;
    }
  }

  void removeByUuid(String uuid) {
    final before = items.length;
    items.removeWhere((e) => e.uuid == uuid);
    if (items.length < before) total.value--;
  }
}
