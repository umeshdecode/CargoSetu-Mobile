import 'package:cargo_setu/util/dispose_later.dart';
import 'package:cargo_setu/company/company_controller.dart';
import 'package:cargo_setu/company/model/company_model.dart';
import 'package:cargo_setu/customer/models/customer_model.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Editable state of one branch / delivery address.
class CustomerAddressForm {
  final int? addressId;
  final TextEditingController labelCtrl;
  final TextEditingController contactPersonCtrl;
  final TextEditingController contactNoCtrl;
  final RxString contactCode;
  final TextEditingController addressCtrl;
  final TextEditingController cityCtrl;
  final TextEditingController pincodeCtrl;
  final TextEditingController gstinCtrl;
  final RxnString state;
  final RxBool defaultBilling;
  final RxBool defaultDelivery;

  CustomerAddressForm([CustomerAddressModel? a])
      : addressId = a?.addressId,
        labelCtrl = TextEditingController(text: a?.label ?? ''),
        contactPersonCtrl = TextEditingController(text: a?.contactPerson ?? ''),
        contactNoCtrl = TextEditingController(text: a?.contactNo ?? ''),
        contactCode = ((a?.contactCountryCode?.isNotEmpty ?? false)
                ? a!.contactCountryCode!
                : (OptionController.to.defaultCode(OptionLists.countryDialCode) ?? ''))
            .obs,
        addressCtrl = TextEditingController(text: a?.address ?? ''),
        cityCtrl = TextEditingController(text: a?.city ?? ''),
        pincodeCtrl = TextEditingController(text: a?.pincode ?? ''),
        gstinCtrl = TextEditingController(text: a?.gstin ?? ''),
        state = RxnString((a?.state.isNotEmpty ?? false) ? a!.state : null),
        defaultBilling = (a?.defaultBilling ?? false).obs,
        defaultDelivery = (a?.defaultDelivery ?? false).obs;

  CustomerAddressModel toModel() => CustomerAddressModel(
        addressId: addressId,
        label: labelCtrl.text.trim(),
        contactPerson: contactPersonCtrl.text.trim(),
        contactNo: contactNoCtrl.text.trim(),
        contactCountryCode: contactCode.value.isEmpty ? null : contactCode.value,
        address: addressCtrl.text.trim(),
        city: cityCtrl.text.trim(),
        state: state.value ?? '',
        pincode: pincodeCtrl.text.trim(),
        gstin: gstinCtrl.text.trim().toUpperCase(),
        defaultBilling: defaultBilling.value,
        defaultDelivery: defaultDelivery.value,
      );

  void dispose() {
    for (final c in [labelCtrl, contactPersonCtrl, contactNoCtrl, addressCtrl, cityCtrl, pincodeCtrl, gstinCtrl]) {
      c.dispose();
    }
  }
}

/// Party profile of a customer (type, business details, billing, terms, roles,
/// tags, branch addresses), shared by the create and edit screens. Every choice
/// comes from the server option lists.
class CustomerProfileForm {
  static final RegExp gstinPattern = RegExp(r'^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][1-9A-Z]Z[0-9A-Z]$');
  static final RegExp panPattern = RegExp(r'^[A-Z]{5}[0-9]{4}[A-Z]$');
  static final RegExp pincodePattern = RegExp(r'^[1-9][0-9]{5}$');

  final String? customerCode;
  final RxnString customerType = RxnString();
  final legalNameCtrl = TextEditingController();
  final gstinCtrl = TextEditingController();
  final panCtrl = TextEditingController();
  final billingAddressCtrl = TextEditingController();
  final billingCityCtrl = TextEditingController();
  final billingPincodeCtrl = TextEditingController();
  final RxnString billingState = RxnString();
  final creditDaysCtrl = TextEditingController();
  final creditLimitCtrl = TextEditingController();
  final notesCtrl = TextEditingController();
  final RxnString paymentTerm = RxnString();
  /// APP_LANGUAGE code for messages to the customer; null = not chosen.
  final RxnString language = RxnString();
  final RxList<String> roles = <String>[].obs;
  final RxList<String> tags = <String>[].obs;
  final RxList<CustomerAddressForm> addresses = <CustomerAddressForm>[].obs;

  final legalNameError = ''.obs;
  final gstinError = ''.obs;
  final panError = ''.obs;
  final pincodeError = ''.obs;

  /// For a company doing both shifting and freight: whether this customer has a shifting job.
  final RxBool withShifting = true.obs;

  CustomerProfileForm([CustomerModel? c]) : customerCode = c?.customerCode {
    if (c != null) {
      customerType.value = c.customerType;
      legalNameCtrl.text = c.legalName.isNotEmpty ? c.legalName : (isBusiness ? c.displayName : '');
      gstinCtrl.text = c.gstin;
      panCtrl.text = c.pan;
      billingAddressCtrl.text = c.billingAddress;
      billingCityCtrl.text = c.billingCity;
      billingPincodeCtrl.text = c.billingPincode;
      billingState.value = c.billingState.isNotEmpty ? c.billingState : null;
      creditDaysCtrl.text = c.creditDays?.toString() ?? '';
      creditLimitCtrl.text = c.creditLimit == null ? '' : c.creditLimit!.toStringAsFixed(0);
      notesCtrl.text = c.notes;
      paymentTerm.value = c.defaultLrPaymentTerm;
      language.value = c.preferredLanguage;
      roles.assignAll(c.roles);
      tags.assignAll(c.tags);
      addresses.assignAll(c.addresses.map((a) => CustomerAddressForm(a)));
      withShifting.value = c.shiftings.isNotEmpty;
    }
    gstinCtrl.addListener(() {
      if (gstinError.value.isNotEmpty) gstinError.value = '';
    });
    legalNameCtrl.addListener(() {
      if (legalNameError.value.isNotEmpty) legalNameError.value = '';
    });
  }

  OptionController get _options => OptionController.to;

  /// Loads the option lists and picks the default customer type for this company.
  Future<void> loadOptions() async {
    await _options.load(OptionLists.customerForm);
    if (customerType.value == null) {
      customerType.value = defaultTypeForCompany();
      if (shiftingOptional) withShifting.value = !isBusiness;
    }
  }

  /// CUSTOMER_TYPE whose meta "defaultFor" lists the company's business type, else the list default.
  String? defaultTypeForCompany() {
    final businessType = _company?.businessType;
    if (businessType != null) {
      for (final o in _options.list(OptionLists.customerType)) {
        final forList = o.meta['defaultFor'];
        if (forList is List && forList.map((e) => e.toString()).contains(businessType)) return o.code;
      }
    }
    return _options.defaultCode(OptionLists.customerType);
  }

  CompanyModel? get _company =>
      Get.isRegistered<CompanyController>() ? Get.find<CompanyController>().currentCompany.value : null;

  bool _hasModule(String m) => _company?.hasModule(m) ?? true;

  /// The company handles household/office shifting.
  bool get hasShiftingModule => _hasModule('SHIFTING');

  /// The company books freight consignments (transport or both).
  bool get hasFreightModule => _hasModule('CONSIGNMENT');

  /// Both kinds of work: the user chooses per customer whether to add a shifting job.
  bool get shiftingOptional => hasShiftingModule && hasFreightModule;

  /// Whether the shifting section is shown and sent.
  bool get showShifting => hasShiftingModule && (!shiftingOptional || withShifting.value);

  bool get isBusiness =>
      _options.find(OptionLists.customerType, customerType.value)?.metaBool('business') ?? false;

  /// Party roles that apply to this company (meta "module" must be enabled).
  List<OptionItem> get roleOptions => _options
      .list(OptionLists.partyRole)
      .where((o) => o.metaString('module') == null || _hasModule(o.metaString('module')!))
      .toList();

  void toggle(RxList<String> list, String code) {
    list.contains(code) ? list.remove(code) : list.add(code);
  }

  void addAddress() => addresses.add(CustomerAddressForm());

  void removeAddress(int i) {
    final removed = addresses.removeAt(i);
    disposeLater(removed.dispose);
  }

  /// Fills PAN and billing state from a valid GSTIN.
  void onGstinChanged(String value) {
    final g = value.trim().toUpperCase();
    if (!gstinPattern.hasMatch(g)) return;
    if (panCtrl.text.trim().isEmpty) panCtrl.text = g.substring(2, 12);
    final state = _options.find(OptionLists.indianState, g.substring(0, 2));
    if (state != null) billingState.value = state.label;
  }

  /// Checks the profile fields. Returns the first error message, or null.
  String? validate({required bool hasPersonName}) {
    legalNameError.value = '';
    gstinError.value = '';
    panError.value = '';
    pincodeError.value = '';
    String? first;

    if (isBusiness && legalNameCtrl.text.trim().isEmpty) {
      legalNameError.value = 'Business name is required'.tr;
      first ??= 'Please enter the business name'.tr;
    }
    if (!isBusiness && !hasPersonName) {
      first ??= 'Please enter customer name'.tr;
    }
    final gstin = gstinCtrl.text.trim().toUpperCase();
    if (gstin.isNotEmpty && !gstinPattern.hasMatch(gstin)) {
      gstinError.value = 'GSTIN looks wrong (e.g. 24ABCDE1234F1Z5)'.tr;
      first ??= gstinError.value;
    }
    final pan = panCtrl.text.trim().toUpperCase();
    if (pan.isNotEmpty && !panPattern.hasMatch(pan)) {
      panError.value = 'PAN looks wrong (e.g. ABCDE1234F)'.tr;
      first ??= panError.value;
    } else if (gstin.isNotEmpty && pan.isNotEmpty && gstinPattern.hasMatch(gstin) && gstin.substring(2, 12) != pan) {
      panError.value = 'PAN must match the GSTIN (@substring)'.trParams({'substring': '${gstin.substring(2, 12)}'});
      first ??= panError.value;
    }
    final pin = billingPincodeCtrl.text.trim();
    if (pin.isNotEmpty && !pincodePattern.hasMatch(pin)) {
      pincodeError.value = 'Pincode must be 6 digits'.tr;
      first ??= pincodeError.value;
    }
    var billingDefaults = 0;
    for (final a in addresses) {
      if (a.addressCtrl.text.trim().isEmpty) {
        first ??= 'Each extra address needs the address line'.tr;
      }
      final ag = a.gstinCtrl.text.trim().toUpperCase();
      if (ag.isNotEmpty && !gstinPattern.hasMatch(ag)) {
        first ??= 'GSTIN of address "@trim" looks wrong'.trParams({'trim': '${a.labelCtrl.text.trim()}'});
      }
      if (a.defaultBilling.value) billingDefaults++;
    }
    if (billingDefaults > 1) first ??= 'Only one address can be the default billing address'.tr;
    return first;
  }

  /// Copies the profile onto [c] before saving.
  void applyTo(CustomerModel c) {
    c.customerType = customerType.value;
    c.preferredLanguage = language.value ?? '';
    final legal = legalNameCtrl.text.trim();
    c.legalName = isBusiness ? legal : '';
    if (isBusiness) {
      c.displayName = legal;
      // The person's name becomes the contact person.
      c.contactPerson = '${c.firstName} ${c.lastName}'.trim();
    } else {
      c.displayName = '${c.firstName} ${c.lastName}'.trim();
    }
    c.gstin = gstinCtrl.text.trim().toUpperCase();
    c.pan = panCtrl.text.trim().toUpperCase();
    c.billingAddress = billingAddressCtrl.text.trim();
    c.billingCity = billingCityCtrl.text.trim();
    c.billingState = billingState.value ?? '';
    c.billingPincode = billingPincodeCtrl.text.trim();
    c.creditDays = int.tryParse(creditDaysCtrl.text.trim());
    c.creditLimit = double.tryParse(creditLimitCtrl.text.trim());
    c.defaultLrPaymentTerm = paymentTerm.value;
    c.notes = notesCtrl.text.trim();
    c.roles = roles.toList();
    c.tags = tags.toList();
    c.addresses = addresses.map((a) => a.toModel()).toList();
  }

  void dispose() {
    for (final c in [
      legalNameCtrl, gstinCtrl, panCtrl, billingAddressCtrl, billingCityCtrl,
      billingPincodeCtrl, creditDaysCtrl, creditLimitCtrl, notesCtrl,
    ]) {
      c.dispose();
    }
    for (final a in addresses) {
      a.dispose();
    }
  }
}
