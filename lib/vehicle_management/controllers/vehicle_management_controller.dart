import 'package:cargo_setu/network/api_request.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:get/get.dart';
import '../models/vehicle_assignment_model.dart';
import '../services/vehicle_service.dart';

/// Backs the "Assign" tab of the vehicle management hub: the list of
/// vehicle-driver assignments. Vehicle/driver counts shown on the hub's
/// module cards come from [VehicleController]/[DriverController] directly,
/// so this controller only ever fetches assignments.
class VehicleManagementController extends GetxController {
  final VehicleService _service = VehicleService();

  final RxBool isLoading = false.obs;
  final RxBool isUnassigning = false.obs;
  final RxString error = ''.obs;

  final RxInt activeAssignmentCount = 0.obs;

  // Assignments
  final RxList<VehicleAssignmentModel> allAssignments = <VehicleAssignmentModel>[].obs;
  final RxString searchText = ''.obs;
  final RxString statusFilter = 'All'.obs; // All, Active, Inactive

  @override
  void onInit() {
    super.onInit();
    loadAssignments();
  }

  Future<void> loadAssignments() async {
    isLoading.value = true;
    error.value = '';

    try {
      final assignments = await _service.getAssignments();
      allAssignments.value = assignments;
      activeAssignmentCount.value = assignments.where((a) => a.active).length;
    } catch (e) {
      final msg = ApiRequest.formatErrorMessage(e, defaultMessage: 'Failed to load vehicle assignments'.tr);
      error.value = msg;
      AppSnackbar.error(msg);
    } finally {
      isLoading.value = false;
    }
  }

  List<VehicleAssignmentModel> get filteredAssignments {
    final query = searchText.value.trim().toLowerCase();
    final filter = statusFilter.value;

    return allAssignments.where((item) {
      final matchesSearch = query.isEmpty ||
          item.driverName.toLowerCase().contains(query) ||
          item.registrationNumber.toLowerCase().contains(query) ||
          item.driverId.toString().contains(query) ||
          item.vehicleId.toString().contains(query);

      final matchesStatus = filter == 'All' ||
          (filter == 'Active' && item.active) ||
          (filter == 'Inactive' && !item.active);

      return matchesSearch && matchesStatus;
    }).toList();
  }

  Future<void> unassign(int assignmentId) async {
    isUnassigning.value = true;
    try {
      final success = await _service.unassignDriver(assignmentId);
      if (success) {
        AppSnackbar.success('Driver unassigned successfully'.tr);
        await loadAssignments();
      } else {
        AppSnackbar.error('Failed to unassign driver'.tr);
      }
    } catch (e) {
      final msg = ApiRequest.formatErrorMessage(e, defaultMessage: 'Failed to unassign driver'.tr);
      AppSnackbar.error(msg);
    } finally {
      isUnassigning.value = false;
    }
  }
}
