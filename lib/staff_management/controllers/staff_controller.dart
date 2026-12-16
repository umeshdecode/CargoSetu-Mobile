import 'package:cargo_setu/network/api_request.dart';
import 'package:cargo_setu/profile/model/staff_model.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:get/get.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import '../services/staff_service.dart';

class StaffController extends GetxController {
  final StaffService _service = StaffService();

  final RxList<StaffModel> staffList = <StaffModel>[].obs;
  final RxList<StaffRole> availableRoles = <StaffRole>[].obs;
  final RxList<StaffDepartment> availableDepartments = <StaffDepartment>[].obs;

  final RxBool isLoading = false.obs;
  final RxBool isSaving = false.obs;
  final RxBool isDeleting = false.obs;
  final RxBool isLoadingLookups = false.obs;
  final RxString error = ''.obs;

  final RxString searchText = ''.obs;
  final RxString statusFilter = 'ACTIVE'.obs; // ALL, ACTIVE (working), LEFT

  /// The staff member returned by the most recent successful [saveStaff] call.
  StaffModel? lastSaved;

  @override
  void onInit() {
    super.onInit();
    loadStaff();
    loadLookups();
    OptionController.to.load(OptionLists.staff);
  }

  Future<void> loadStaff() async {
    isLoading.value = true;
    error.value = '';
    try {
      final list = await _service.getStaff();
      staffList.value = list;
    } catch (e) {
      final msg = ApiRequest.formatErrorMessage(e, defaultMessage: 'Failed to load staff'.tr);
      error.value = msg;
      AppSnackbar.error(msg);
    } finally {
      isLoading.value = false;
    }
  }

  /// Loads roles & departments for the form's pickers. Non-fatal on failure —
  /// the form still works, just with empty pickers, so errors are swallowed.
  Future<void> loadLookups() async {
    isLoadingLookups.value = true;
    try {
      final results = await Future.wait([_service.getRoles(), _service.getDepartments()]);
      availableRoles.value = results[0] as List<StaffRole>;
      availableDepartments.value = results[1] as List<StaffDepartment>;
    } finally {
      isLoadingLookups.value = false;
    }
  }

  List<StaffModel> get filteredStaff {
    final query = searchText.value.trim().toLowerCase();
    final filter = statusFilter.value;

    return staffList.where((s) {
      final matchesSearch =
          query.isEmpty ||
          s.fullName.toLowerCase().contains(query) ||
          (s.userName ?? '').toLowerCase().contains(query) ||
          (s.email ?? '').toLowerCase().contains(query) ||
          (s.mobileNumber ?? '').toLowerCase().contains(query) ||
          (s.employeeCode ?? '').toLowerCase().contains(query);

      final matchesStatus = filter == 'ALL' || (filter == 'ACTIVE' && !s.hasLeft) || (filter == 'LEFT' && s.hasLeft);

      return matchesSearch && matchesStatus;
    }).toList();
  }

  /// [extra] overrides fields of the payload (HR fields, and empty values that clear a field).
  Future<bool> saveStaff(
    StaffModel staff, {
    required bool isEdit,
    String? password,
    Map<String, dynamic>? extra,
  }) async {
    isSaving.value = true;
    try {
      final payload = staff.toJson();
      if (extra != null) payload.addAll(extra);
      if (!isEdit && password != null && password.isNotEmpty) {
        payload['password'] = password;
      }

      if (isEdit && staff.staffId != null) {
        final res = await _service.updateStaff(staff.staffId!, payload);
        if (res != null) {
          lastSaved = res;
          await loadStaff();
          return true;
        }
      } else {
        final res = await _service.createStaff(payload);
        if (res != null) {
          lastSaved = res;
          await loadStaff();
          return true;
        }
      }
      AppSnackbar.error('Failed to save staff member'.tr);
      return false;
    } catch (e) {
      final msg = ApiRequest.formatErrorMessage(e, defaultMessage: 'Failed to save staff member'.tr);
      AppSnackbar.error(msg);
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  Future<bool> deleteStaffMember(int staffId) async {
    isDeleting.value = true;
    try {
      final success = await _service.deleteStaff(staffId);
      if (success) {
        AppSnackbar.success('Staff member deleted successfully'.tr);
        await loadStaff();
        return true;
      } else {
        AppSnackbar.error('Failed to delete staff member'.tr);
        return false;
      }
    } catch (e) {
      final msg = ApiRequest.formatErrorMessage(e, defaultMessage: 'Failed to delete staff member'.tr);
      AppSnackbar.error(msg);
      return false;
    } finally {
      isDeleting.value = false;
    }
  }
}
