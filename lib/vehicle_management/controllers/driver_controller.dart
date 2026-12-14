import 'package:cargo_setu/network/api_request.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:get/get.dart';
import '../models/driver_model.dart';
import '../services/vehicle_service.dart';

class DriverController extends GetxController {
  final VehicleService _service = VehicleService();

  final RxList<DriverModel> drivers = <DriverModel>[].obs;
  final RxBool isLoading = false.obs;
  final RxBool isSaving = false.obs;
  final RxBool isDeleting = false.obs;
  final RxBool isEnablingLogin = false.obs;
  final RxString error = ''.obs;

  final RxString searchText = ''.obs;
  final RxString statusFilter = 'ALL'.obs; // ALL, ACTIVE, INACTIVE, SUSPENDED

  /// The driver returned by the most recent successful [saveDriver] call.
  DriverModel? lastSaved;

  @override
  void onInit() {
    super.onInit();
    loadDrivers();
  }

  Future<void> loadDrivers() async {
    isLoading.value = true;
    error.value = '';
    try {
      final list = await _service.getDrivers();
      drivers.value = list;
    } catch (e) {
      final msg = ApiRequest.formatErrorMessage(e, defaultMessage: 'Failed to load drivers'.tr);
      error.value = msg;
      AppSnackbar.error(msg);
    } finally {
      isLoading.value = false;
    }
  }

  List<DriverModel> get filteredDrivers {
    final query = searchText.value.trim().toLowerCase();
    final filter = statusFilter.value;

    return drivers.where((d) {
      final matchesSearch = query.isEmpty ||
          d.name.toLowerCase().contains(query) ||
          d.phoneNumber.toLowerCase().contains(query) ||
          (d.email ?? '').toLowerCase().contains(query) ||
          (d.licenseNumber ?? '').toLowerCase().contains(query);

      final matchesStatus = filter == 'ALL' || d.status.toUpperCase() == filter.toUpperCase();

      return matchesSearch && matchesStatus;
    }).toList();
  }

  Future<bool> saveDriver({
    int? id,
    required String name,
    required String phoneNumber,
    String? phoneCode,
    String? email,
    String? licenseNumber,
    String? licenseExpiryDate,
    int? experienceYears,
    String? address,
    String status = 'ACTIVE',
    String? joiningDate,
  }) async {
    isSaving.value = true;
    try {
      final payload = {
        'name': name.trim(),
        'phoneNumber': phoneNumber.trim(),
        if (phoneCode != null) 'phoneCountryCode': phoneCode,
        if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
        if (licenseNumber != null && licenseNumber.trim().isNotEmpty)
          'licenseNumber': licenseNumber.trim().toUpperCase(),
        if (licenseExpiryDate != null && licenseExpiryDate.isNotEmpty)
          'licenseExpiryDate': licenseExpiryDate,
        if (experienceYears != null) 'experienceYears': experienceYears,
        if (address != null && address.trim().isNotEmpty) 'address': address.trim(),
        'status': status,
        if (joiningDate != null) 'joiningDate': joiningDate,
      };

      if (id != null) {
        payload['id'] = id;
        final res = await _service.updateDriver(id, payload);
        if (res != null) {
          lastSaved = res;
          await loadDrivers();
          return true;
        }
      } else {
        final res = await _service.createDriver(payload);
        if (res != null) {
          lastSaved = res;
          await loadDrivers();
          return true;
        }
      }
      AppSnackbar.error('Failed to save driver'.tr);
      return false;
    } catch (e) {
      final msg = ApiRequest.formatErrorMessage(e, defaultMessage: 'Failed to save driver'.tr);
      AppSnackbar.error(msg);
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  Future<bool> deleteDriver(int id) async {
    isDeleting.value = true;
    try {
      final success = await _service.deleteDriver(id);
      if (success) {
        AppSnackbar.success('Driver deleted successfully'.tr);
        await loadDrivers();
        return true;
      } else {
        AppSnackbar.error('Failed to delete driver'.tr);
        return false;
      }
    } catch (e) {
      final msg = ApiRequest.formatErrorMessage(e, defaultMessage: 'Failed to delete driver'.tr);
      AppSnackbar.error(msg);
      return false;
    } finally {
      isDeleting.value = false;
    }
  }

  Future<void> enableAppLogin(DriverModel driver) async {
    if (driver.id == null || driver.hasAppLogin) return;

    isEnablingLogin.value = true;
    try {
      final success = await _service.provisionDriverLogin(driver.id!);
      if (success) {
        AppSnackbar.success('App login enabled for @name'.trParams({'name': '${driver.name}'}));
        await loadDrivers();
      } else {
        AppSnackbar.error('Unable to enable app login'.tr);
      }
    } catch (e) {
      final msg = ApiRequest.formatErrorMessage(e, defaultMessage: 'Unable to enable app login'.tr);
      AppSnackbar.error(msg);
    } finally {
      isEnablingLogin.value = false;
    }
  }
}
