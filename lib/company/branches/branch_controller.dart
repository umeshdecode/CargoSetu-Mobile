import 'dart:developer';

import 'package:cargo_setu/company/branches/branch_model.dart';
import 'package:cargo_setu/network/api_request.dart';
import 'package:cargo_setu/util/url_const.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:get/get.dart';

/// Loads and saves the company's branches.
class BranchController extends GetxController {
  final ApiRequest _api = ApiRequest();

  final RxList<BranchModel> branches = <BranchModel>[].obs;
  final RxBool isLoading = false.obs;
  final RxBool isSaving = false.obs;

  @override
  void onInit() {
    super.onInit();
    fetchBranches();
  }

  Future<void> fetchBranches() async {
    isLoading.value = true;
    try {
      final response = await _api.get(url: Urls.branches);
      final data = response.data;
      final list = data is Map ? (data['dataList'] ?? data['data']) : null;
      if (list is List) {
        branches.assignAll(list
            .whereType<Map>()
            .map((e) => BranchModel.fromJson(Map<String, dynamic>.from(e))));
      }
    } catch (e) {
      log('❌ Fetch branches error: $e');
      AppSnackbar.error('Could not load branches'.tr);
    } finally {
      isLoading.value = false;
    }
  }

  /// Creates or updates [branch]. Returns true on success.
  Future<bool> save(BranchModel branch) async {
    isSaving.value = true;
    try {
      final response = branch.branchId == null
          ? await _api.post(url: Urls.branches, data: branch.toJson())
          : await _api.put(
              url: '${Urls.branches}/${branch.branchId}', data: branch.toJson());
      final data = response.data;
      final code = data is Map ? data['responseCode'] : null;
      if (code == 200 || code == 201) {
        await fetchBranches();
        AppSnackbar.success(branch.branchId == null ? 'Branch added'.tr : 'Branch updated'.tr);
        return true;
      }
      AppSnackbar.error(
          (data is Map ? data['responseMessege'] : null)?.toString() ?? 'Could not save branch'.tr);
      return false;
    } catch (e) {
      log('❌ Save branch error: $e');
      AppSnackbar.error('Could not save branch'.tr);
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  Future<void> remove(BranchModel branch) async {
    if (branch.branchId == null) return;
    try {
      await _api.delete(url: '${Urls.branches}/${branch.branchId}');
      branches.removeWhere((b) => b.branchId == branch.branchId);
      AppSnackbar.success('Branch removed'.tr);
    } catch (e) {
      log('❌ Delete branch error: $e');
      AppSnackbar.error('Could not remove branch'.tr);
    }
  }
}
