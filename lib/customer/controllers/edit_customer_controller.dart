import 'dart:developer';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:cargo_setu/customer/controllers/customer_duplicate_guard.dart';
import 'package:cargo_setu/customer/controllers/customer_profile_form.dart';
import 'package:cargo_setu/customer/models/customer_model.dart';
import 'package:cargo_setu/customer/services/customer_service.dart';
import 'package:cargo_setu/customer/widgets/customer_form_fields.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';

class EditCustomerController extends GetxController {
  final CustomerService _service = CustomerService();
  final CustomerModel initialCustomer;

  EditCustomerController(this.initialCustomer);

  final isLoading = false.obs;
  final isSaving = false.obs;

  // Shifting type labels from the server option list SHIFTING_TYPE
  final shiftingTypesList = <String>[...ShiftingTypeHelper.defaultTypes].obs;

  // Personal details controllers
  late final TextEditingController firstNameCtrl;
  late final TextEditingController lastNameCtrl;
  late final TextEditingController mobileCtrl;
  late final TextEditingController altMobileCtrl;
  /// Dial codes (COUNTRY_DIAL_CODE) of the two phones.
  final mobileCode = ''.obs;
  final altMobileCode = ''.obs;
  late final TextEditingController emailCtrl;
  late final TextEditingController workEmailCtrl;

  /// Customer type, business details, billing, terms, roles, tags and branch addresses.
  late final CustomerProfileForm profile;

  // Multiple shiftings list & active tab
  final shiftings = <CustomerShiftingItem>[].obs;
  final activeShiftIndex = 0.obs;

  CustomerShiftingItem get currentShifting =>
      shiftings.isNotEmpty ? shiftings[activeShiftIndex.value] : shiftings.first;

  // Convenience getters forwarding to current active shifting
  TextEditingController get shiftFromCityCtrl => currentShifting.shiftFromCityCtrl;
  TextEditingController get shiftToCityCtrl => currentShifting.shiftToCityCtrl;
  TextEditingController get fromAddressCtrl => currentShifting.fromAddressCtrl;
  TextEditingController get toAddressCtrl => currentShifting.toAddressCtrl;
  RxString get shiftingType => currentShifting.shiftingType;
  RxBool get isShiftCompleted => currentShifting.isShiftCompleted;
  Rx<DateTime?> get shiftingStartDate => currentShifting.shiftingStartDate;
  Rx<DateTime?> get expectedDeliveryDate => currentShifting.expectedDeliveryDate;
  TextEditingController get advancePaidCtrl => currentShifting.advancePaidCtrl;
  TextEditingController get transportChargeCtrl => currentShifting.transportChargeCtrl;
  TextEditingController get packingChargeCtrl => currentShifting.packingChargeCtrl;
  TextEditingController get loadingChargeCtrl => currentShifting.loadingChargeCtrl;
  TextEditingController get unloadingChargeCtrl => currentShifting.unloadingChargeCtrl;
  TextEditingController get unpackingChargeCtrl => currentShifting.unpackingChargeCtrl;
  TextEditingController get carTransportChargeCtrl => currentShifting.carTransportChargeCtrl;
  TextEditingController get riskInsureChargeCtrl => currentShifting.riskInsureChargeCtrl;
  TextEditingController get storageChargeCtrl => currentShifting.storageChargeCtrl;
  TextEditingController get statisticalChargeCtrl => currentShifting.statisticalChargeCtrl;
  TextEditingController get serviceChargeCtrl => currentShifting.serviceChargeCtrl;
  TextEditingController get serviceRateCtrl => currentShifting.serviceRateCtrl;
  TextEditingController get gstRateCtrl => currentShifting.gstRateCtrl;
  RxList<ExtraChargeItem> get extraCharges => currentShifting.extraCharges;
  void addExtraCharge([ExtraCharge? ec]) => currentShifting.addExtraCharge(ec);
  void removeExtraCharge(int index) => currentShifting.removeExtraCharge(index);

  RxDouble get subtotal => currentShifting.subtotal;
  RxDouble get gstAmount => currentShifting.gstAmount;
  RxDouble get totalAmount => currentShifting.totalAmount;
  RxDouble get netPayable => currentShifting.netPayable;
  RxDouble get gstApplicable => currentShifting.gstApplicable;
  RxString get fromCityError => currentShifting.fromCityError;
  RxString get toCityError => currentShifting.toCityError;

  @override
  void onInit() {
    super.onInit();
    _initFromCustomer(initialCustomer);
    profile = CustomerProfileForm(initialCustomer);
    profile.loadOptions().then((_) => _applyDefaultDialCodes());
    loadFullCustomerDetails();
    loadShiftingTypes();
  }

  Future<void> loadShiftingTypes() async {
    try {
      final types = await _service.getShiftingTypes();
      if (types.isNotEmpty) {
        shiftingTypesList.assignAll(types.toSet().toList());
        for (var s in shiftings) {
          s.shiftingType.value = ShiftingTypeHelper.normalize(s.shiftingType.value, shiftingTypesList);
        }
      }
    } catch (e) {
      log('⚠️ Error loading shifting types: $e');
    }
  }

  void _initFromCustomer(CustomerModel c) {
    firstNameCtrl = TextEditingController(text: c.firstName);
    lastNameCtrl = TextEditingController(text: c.lastName);
    mobileCtrl = TextEditingController(text: c.mobileNo);
    altMobileCtrl = TextEditingController(text: c.alternateMobileNo);
    mobileCode.value = c.mobileCountryCode ?? '';
    altMobileCode.value = c.alternateMobileCountryCode ?? '';
    emailCtrl = TextEditingController(text: c.email);
    workEmailCtrl = TextEditingController(text: c.workEmail);

    shiftings.clear();
    if (c.shiftings.isNotEmpty) {
      for (var s in c.shiftings) {
        shiftings.add(CustomerShiftingItem.fromShifting(s));
      }
    } else {
      shiftings.add(CustomerShiftingItem(
        fromCity: c.shiftFromCity,
        toCity: c.shiftToCity,
        fromAddr: c.fromAddress ?? '',
        toAddr: c.toAddress ?? '',
        type: c.shiftingType ?? 'household',
        isCompleted: c.isShiftCompleted,
        startDate: c.shiftingStartDate,
        deliveryDate: c.shiftReachedDate,
      ));
    }
  }

  /// Returns an error when [number] doesn't have the digit count of dial code [code].
  static String? phoneError(String code, String number, {String what = 'Mobile number'}) {
    final digits = dialCodeDigits(code);
    final n = number.replaceAll(RegExp(r'\D'), '');
    if (digits != null && n.length != digits) return '$what must be $digits digits for $code';
    return null;
  }

  void _applyDefaultDialCodes() {
    final def = OptionController.to.defaultCode(OptionLists.countryDialCode) ?? '';
    if (mobileCode.value.isEmpty) mobileCode.value = def;
    if (altMobileCode.value.isEmpty) altMobileCode.value = def;
  }

  void addShifting() {
    shiftings.add(CustomerShiftingItem());
    activeShiftIndex.value = shiftings.length - 1;
  }

  void removeShifting(int index) {
    if (shiftings.length <= 1) return;
    shiftings[index].dispose();
    shiftings.removeAt(index);
    if (activeShiftIndex.value >= shiftings.length) {
      activeShiftIndex.value = shiftings.length - 1;
    }
  }

  void setActiveShift(int index) {
    if (index >= 0 && index < shiftings.length) {
      activeShiftIndex.value = index;
    }
  }

  /// If uuid is available, fetch full customer object with full charges from server
  Future<void> loadFullCustomerDetails() async {
    final uuid = initialCustomer.uuid;
    if (uuid == null || uuid.isEmpty) return;

    try {
      isLoading.value = true;
      final fullCustomer = await _service.getCustomerByUuid(uuid);
      if (fullCustomer != null && fullCustomer.shiftings.isNotEmpty) {
        for (var s in shiftings) {
          s.dispose();
        }
        shiftings.clear();
        for (var s in fullCustomer.shiftings) {
          shiftings.add(CustomerShiftingItem.fromShifting(s));
        }
        activeShiftIndex.value = 0;
      }
    } catch (e) {
      log('⚠️ Could not fetch full customer by UUID: $e');
    } finally {
      isLoading.value = false;
    }
  }

  void calculateTotals() {
    currentShifting.calculateTotals();
  }

  void _showFastTopError(String message) {
    if (Get.isSnackbarOpen) {
      Get.closeCurrentSnackbar();
    }
    AppSnackbar.warning(message);
  }

  Future<void> updateCustomer() async {
    if (!profile.isBusiness && firstNameCtrl.text.trim().isEmpty) {
      _showFastTopError('Please enter customer first name');
      return;
    }
    final profileError = profile.validate(hasPersonName: firstNameCtrl.text.trim().isNotEmpty);
    if (profileError != null) {
      _showFastTopError(profileError);
      return;
    }
    if (mobileCtrl.text.trim().isEmpty) {
      _showFastTopError('Please enter customer mobile number');
      return;
    }
    final phoneProblem = phoneError(mobileCode.value, mobileCtrl.text.trim()) ??
        (altMobileCtrl.text.trim().isEmpty
            ? null
            : phoneError(altMobileCode.value, altMobileCtrl.text.trim(), what: 'Alternate mobile'));
    if (phoneProblem != null) {
      _showFastTopError(phoneProblem);
      return;
    }

    String? firstErrorMessage;
    for (int i = 0; profile.showShifting && i < shiftings.length; i++) {
      final s = shiftings[i];
      s.fromCityError.value = '';
      s.toCityError.value = '';
      if (s.shiftFromCityCtrl.text.trim().isEmpty) {
        s.fromCityError.value = 'Origin city is required';
        if (firstErrorMessage == null) {
          activeShiftIndex.value = i;
          firstErrorMessage = shiftings.length > 1
              ? 'Please enter Pickup Origin City (From) for Shifting ${i + 1}'
              : 'Please enter Pickup Origin City (From)';
        }
      }
      if (s.shiftToCityCtrl.text.trim().isEmpty) {
        s.toCityError.value = 'Destination city is required';
        if (firstErrorMessage == null) {
          activeShiftIndex.value = i;
          firstErrorMessage = shiftings.length > 1
              ? 'Please enter Destination City (To) for Shifting ${i + 1}'
              : 'Please enter Destination City (To)';
        }
      }
    }

    if (firstErrorMessage != null) {
      _showFastTopError(firstErrorMessage);
      return;
    }

    isSaving.value = true;
    try {
      final ok = await confirmNoDuplicateCustomer(
        _service,
        mobileCode: mobileCode.value,
        mobile: (mobileCtrl.text.trim() != initialCustomer.mobileNo ||
                mobileCode.value != (initialCustomer.mobileCountryCode ?? mobileCode.value))
            ? mobileCtrl.text.trim()
            : null,
        gstin: profile.gstinCtrl.text.trim(),
        excludeCustomerId: initialCustomer.customerId,
      );
      if (!ok) return;

      final withShifting = profile.showShifting;
      final shiftingModels = withShifting ? shiftings.map((s) => s.toShiftingModel()).toList() : <Shifting>[];
      final firstShift = shiftings.first;

      final updatedCustomer = CustomerModel(
        customerId: initialCustomer.customerId,
        uuid: initialCustomer.uuid,
        firstName: firstNameCtrl.text.trim(),
        lastName: lastNameCtrl.text.trim(),
        mobileNo: mobileCtrl.text.trim(),
        alternateMobileNo: altMobileCtrl.text.trim(),
        mobileCountryCode: mobileCode.value.isEmpty ? null : mobileCode.value,
        alternateMobileCountryCode: altMobileCode.value.isEmpty ? null : altMobileCode.value,
        email: emailCtrl.text.trim(),
        workEmail: workEmailCtrl.text.trim(),
        isShiftCompleted: shiftings.every((s) => s.isShiftCompleted.value),
        shiftFromCity: firstShift.shiftFromCityCtrl.text.trim(),
        shiftToCity: firstShift.shiftToCityCtrl.text.trim(),
        fromAddress: firstShift.fromAddressCtrl.text.trim(),
        toAddress: firstShift.toAddressCtrl.text.trim(),
        shiftingType: firstShift.shiftingType.value,
        shiftingStartDate: firstShift.shiftingStartDate.value,
        shiftReachedDate: firstShift.expectedDeliveryDate.value,
        shiftings: shiftingModels,
      );
      updatedCustomer.customerCode = initialCustomer.customerCode;
      profile.applyTo(updatedCustomer);

      final result = await _service.updateCustomer(updatedCustomer);
      if (result.ok) {
        Get.back(result: true);
        AppSnackbar.success('Customer updated successfully!');
      } else {
        _showFastTopError(result.message ?? 'Failed to update customer');
      }
    } catch (e) {
      _showFastTopError(e.toString());
    } finally {
      isSaving.value = false;
    }
  }

  @override
  void onClose() {
    firstNameCtrl.dispose();
    lastNameCtrl.dispose();
    mobileCtrl.dispose();
    altMobileCtrl.dispose();
    emailCtrl.dispose();
    workEmailCtrl.dispose();
    profile.dispose();
    for (var s in shiftings) {
      s.dispose();
    }
    super.onClose();
  }
}
