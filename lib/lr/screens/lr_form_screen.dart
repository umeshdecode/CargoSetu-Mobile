import 'package:cargo_setu/customer/models/customer_model.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/quotation/widgets/customer_picker_sheet.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/util/close_screen.dart';
import 'package:cargo_setu/widgets/app_dropdown.dart';
import 'package:cargo_setu/widgets/app_form.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../models/lr_model.dart';
import '../services/lr_api.dart';
import '../widgets/fleet_pickers.dart';
import '../widgets/lr_widgets.dart';

/// Creates or edits an LR. A new LR starts from the server's prefill (blank, an accepted
/// quotation or a shifting). Totals shown here are a preview; the server works them out on save.
class LrFormScreen extends StatefulWidget {
  final String? uuid;
  final String? quotationUuid;
  final int? shiftingId;
  const LrFormScreen({super.key, this.uuid, this.quotationUuid, this.shiftingId});

  @override
  State<LrFormScreen> createState() => _LrFormScreenState();
}

class _PartyFields {
  int? customerId;
  final name = TextEditingController();
  final address = TextEditingController();
  final city = TextEditingController();
  String? stateCode;
  final pincode = TextEditingController();
  final gstin = TextEditingController();
  final phone = TextEditingController();

  void load(LrParty p) {
    customerId = p.customerId;
    name.text = p.name ?? '';
    address.text = p.address ?? '';
    city.text = p.city ?? '';
    stateCode = p.stateCode;
    pincode.text = p.pincode ?? '';
    gstin.text = p.gstin ?? '';
    phone.text = p.phone ?? '';
  }

  void fromCustomer(CustomerModel c) {
    customerId = c.customerId;
    name.text = c.legalName.isNotEmpty && c.gstin.isNotEmpty ? c.legalName : c.fullName;
    address.text = c.billingAddress;
    city.text = c.billingCity;
    stateCode = c.stateCode;
    pincode.text = c.billingPincode;
    gstin.text = c.gstin;
    phone.text = c.mobileNo;
  }

  LrParty toParty() => LrParty(
        customerId: customerId,
        name: _t(name),
        address: _t(address),
        city: _t(city),
        stateCode: stateCode,
        pincode: _t(pincode),
        gstin: _t(gstin)?.toUpperCase(),
        phone: _t(phone),
      );

  void dispose() {
    for (final c in [name, address, city, pincode, gstin, phone]) {
      c.dispose();
    }
  }
}

String? _t(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
double? _num(TextEditingController c) => double.tryParse(c.text.trim());
String _numField(num? v) => v == null ? '' : numText(v);

class _PackageRow {
  final count = TextEditingController();
  String? packingType;
  final description = TextEditingController();
  final hsn = TextEditingController();
  final actual = TextEditingController();
  final charged = TextEditingController();

  _PackageRow([LrPackage? p]) {
    if (p == null) return;
    count.text = p.packageCount?.toString() ?? '';
    packingType = p.packingType;
    description.text = p.description ?? '';
    hsn.text = p.hsnCode ?? '';
    actual.text = _numField(p.actualWeight);
    charged.text = _numField(p.chargedWeight);
  }

  LrPackage toPackage() => LrPackage(
        packageCount: int.tryParse(count.text.trim()),
        packingType: packingType,
        description: _t(description),
        hsnCode: _t(hsn),
        actualWeight: _num(actual),
        chargedWeight: _num(charged),
      );

  void dispose() {
    for (final c in [count, description, hsn, actual, charged]) {
      c.dispose();
    }
  }
}

class _ChargeRow {
  String? chargeCode;
  String? rateBasis;
  final description = TextEditingController();
  final quantity = TextEditingController(text: '1');
  final rate = TextEditingController();

  _ChargeRow([LrCharge? c]) {
    if (c == null) return;
    chargeCode = c.chargeCode;
    rateBasis = c.rateBasis;
    description.text = c.description ?? '';
    quantity.text = _numField(c.quantity ?? 1);
    rate.text = _numField(c.rate);
  }

  LrCharge toCharge() => LrCharge(
        chargeCode: chargeCode,
        rateBasis: rateBasis,
        description: _t(description),
        quantity: _num(quantity) ?? 1,
        rate: _num(rate),
      );

  void dispose() {
    for (final c in [description, quantity, rate]) {
      c.dispose();
    }
  }
}

class _LrFormScreenState extends State<LrFormScreen> {
  final _api = LrApi();
  LrModel? _lr;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  final _consignor = _PartyFields();
  final _consignee = _PartyFields();
  final _billing = _PartyFields();
  String? _billingParty;
  DateTime? _lrDate;
  final _fromCity = TextEditingController();
  String? _fromState;
  final _toCity = TextEditingController();
  String? _toState;
  int? _vehicleId;
  final _vehicleNo = TextEditingController();
  int? _driverId;
  final _driverName = TextEditingController();
  final _driverPhone = TextEditingController();
  final _driverLicense = TextEditingController();
  final _demurrageFreeDays = TextEditingController();
  final _demurragePerDay = TextEditingController();
  final _invoiceNo = TextEditingController();
  DateTime? _invoiceDate;
  final _goodsValue = TextEditingController();
  final _ewayNo = TextEditingController();
  DateTime? _ewayValidTill;
  final _declaredValue = TextEditingController();
  String? _paymentTerm;
  String? _gstPayer;
  String? _riskType;
  final _insuranceCompany = TextEditingController();
  final _insurancePolicy = TextEditingController();
  final _insuranceAmount = TextEditingController();
  final _advance = TextEditingController();
  final _remarks = TextEditingController();
  final _terms = TextEditingController();
  final List<_PackageRow> _packages = [];
  final List<_ChargeRow> _charges = [];

  OptionController get _opt => OptionController.to;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      await _opt.load(OptionLists.lr);
      final lr = widget.uuid != null
          ? await _api.get(widget.uuid!)
          : await _api.prefill(quotationUuid: widget.quotationUuid, shiftingId: widget.shiftingId);
      _fill(lr);
    } catch (e) {
      _error = LrApi.messageOf(e);
    }
    if (mounted) setState(() => _loading = false);
  }

  void _fill(LrModel lr) {
    _lr = lr;
    _consignor.load(lr.consignor);
    _consignee.load(lr.consignee);
    _billing.load(lr.billing);
    _billingParty = lr.billingParty ?? _opt.defaultCode(OptionLists.lrBillingParty);
    _lrDate = lr.lrDate ?? DateTime.now();
    _fromCity.text = lr.fromCity ?? '';
    _fromState = lr.fromStateCode;
    _toCity.text = lr.toCity ?? '';
    _toState = lr.toStateCode;
    _vehicleId = lr.vehicleId;
    _vehicleNo.text = lr.vehicleNo ?? '';
    _driverId = lr.driverId;
    _driverName.text = lr.driverName ?? '';
    _driverPhone.text = lr.driverPhone ?? '';
    _driverLicense.text = lr.driverLicenseNo ?? '';
    _demurrageFreeDays.text = lr.demurrageFreeDays?.toString() ?? '';
    _demurragePerDay.text = _numField(lr.demurragePerDay);
    _invoiceNo.text = lr.goodsInvoiceNo ?? '';
    _invoiceDate = lr.goodsInvoiceDate;
    _goodsValue.text = _numField(lr.goodsValue);
    _ewayNo.text = lr.ewayBillNo ?? '';
    _ewayValidTill = lr.ewayBillValidTill;
    _declaredValue.text = _numField(lr.declaredValue);
    _paymentTerm = lr.paymentTerm ?? _opt.defaultCode(OptionLists.lrPaymentTerm);
    _gstPayer = lr.gstPayer ?? _opt.defaultCode(OptionLists.gstPayer);
    _riskType = lr.riskType ?? _opt.defaultCode(OptionLists.riskType);
    _insuranceCompany.text = lr.insuranceCompany ?? '';
    _insurancePolicy.text = lr.insurancePolicyNo ?? '';
    _insuranceAmount.text = _numField(lr.insuranceAmount);
    _advance.text = _numField(lr.advanceReceived);
    _remarks.text = lr.remarks ?? '';
    _terms.text = lr.terms ?? '';
    _packages
      ..clear()
      ..addAll(lr.packages.map(_PackageRow.new));
    if (_packages.isEmpty) _packages.add(_PackageRow()..packingType = _opt.defaultCode(OptionLists.packingType));
    _charges
      ..clear()
      ..addAll(lr.charges.map(_ChargeRow.new));
  }

  @override
  void dispose() {
    for (final p in [_consignor, _consignee, _billing]) {
      p.dispose();
    }
    for (final c in [
      _fromCity, _toCity, _vehicleNo, _driverName, _driverPhone, _invoiceNo, _goodsValue, _ewayNo,
      _declaredValue, _insuranceCompany, _insurancePolicy, _insuranceAmount, _advance, _remarks, _terms,
      _driverLicense, _demurrageFreeDays, _demurragePerDay,
    ]) {
      c.dispose();
    }
    for (final r in _packages) {
      r.dispose();
    }
    for (final r in _charges) {
      r.dispose();
    }
    super.dispose();
  }

  LrModel _build() {
    final base = _lr ?? LrModel();
    return LrModel(
      uuid: base.uuid,
      lrDate: _lrDate,
      status: base.status,
      quotationId: base.quotationId,
      shiftingId: base.shiftingId,
      tripId: base.tripId,
      customerId: base.customerId,
      consignor: _consignor.toParty(),
      consignee: _consignee.toParty(),
      billingParty: _billingParty,
      billing: _billingParty == 'OTHER' ? _billing.toParty() : LrParty(),
      fromCity: _t(_fromCity),
      fromStateCode: _fromState,
      toCity: _t(_toCity),
      toStateCode: _toState,
      vehicleId: _vehicleId,
      vehicleNo: _vehicleId == null ? _t(_vehicleNo)?.toUpperCase() : null,
      driverId: _driverId,
      driverName: _driverId == null ? _t(_driverName) : null,
      driverPhone: _driverId == null ? _t(_driverPhone) : null,
      driverLicenseNo: _driverId == null ? _t(_driverLicense)?.toUpperCase() : null,
      demurrageFreeDays: int.tryParse(_demurrageFreeDays.text.trim()),
      demurragePerDay: _num(_demurragePerDay),
      goodsInvoiceNo: _t(_invoiceNo),
      goodsInvoiceDate: _invoiceDate,
      goodsValue: _num(_goodsValue),
      ewayBillNo: _t(_ewayNo)?.replaceAll(' ', ''),
      ewayBillValidTill: _ewayValidTill,
      declaredValue: _num(_declaredValue),
      paymentTerm: _paymentTerm,
      gstPayer: _gstPayer,
      riskType: _riskType,
      insuranceCompany: _t(_insuranceCompany),
      insurancePolicyNo: _t(_insurancePolicy),
      insuranceAmount: _num(_insuranceAmount),
      packages: _packages.map((p) => p.toPackage()).toList(),
      charges: _charges.map((c) => c.toCharge()).where((c) => c.rate != null).toList(),
      advanceReceived: _num(_advance),
      remarks: _t(_remarks),
      terms: _terms.text.trim(),
    );
  }

  Future<void> _save() async {
    if (_saving) return;
    final ewb = _ewayNo.text.replaceAll(' ', '');
    if (ewb.isNotEmpty && !RegExp(r'^\d{12}$').hasMatch(ewb)) {
      AppSnackbar.error('An e-way bill number has 12 digits.'.tr);
      return;
    }
    setState(() => _saving = true);
    try {
      final saved = await _api.save(_build());
      // Keep the saved record, so a second tap updates it instead of creating another LR.
      _lr = saved;
      closeScreen(saved);
      AppSnackbar.success(saved.isDraft ? 'LR draft saved'.tr : 'LR saved'.tr);
    } catch (e, st) {
      debugPrint('LR save failed: $e\n$st');
      AppSnackbar.error(_saveError(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Every failed save says so plainly, with the server's reason when it gave one.
  static String _saveError(Object e) {
    final reason = LrApi.messageOf(e).trim();
    return reason.isEmpty ? 'LR not saved. Please try again.'.tr : 'LR not saved. @reason'.trParams({'reason': '$reason'});
  }

  double get _freightPreview => _charges.fold(0.0, (s, c) => s + c.toCharge().localAmount);

  // ── Pickers ──────────────────────────────────────────────────────

  Future<void> _pickCustomer(_PartyFields p) async {
    final c = await CustomerPickerSheet.show(context);
    if (c != null) setState(() => p.fromCustomer(c));
  }

  Future<DateTime?> _pickDate(DateTime? initial) => showDatePicker(
        context: context,
        initialDate: initial ?? DateTime.now(),
        firstDate: DateTime(2020),
        lastDate: DateTime.now().add(const Duration(days: 365)),
      );

  Future<void> _pickVehicle() async {
    final v = await pickFleetVehicle(context);
    if (v != null) {
      setState(() {
        _vehicleId = v.id;
        _vehicleNo.text = v.registrationNumber;
      });
    }
  }

  Future<void> _pickDriver() async {
    final d = await pickFleetDriver(context);
    if (d != null) {
      setState(() {
        _driverId = d.id;
        _driverName.text = d.name;
        _driverPhone.text = d.phoneNumber;
        _driverLicense.clear();
      });
    }
  }

  // ── UI ───────────────────────────────────────────────────────────

  List<AppDropdownItem<String>> _items(String list) =>
      [for (final o in _opt.list(list)) AppDropdownItem(value: o.code, label: o.label)];

  Widget _gap() => const SizedBox(height: 12);

  @override
  Widget build(BuildContext context) {
    final title = _lr?.isSaved == true ? 'Edit ${_lr!.displayNo}' : 'New LR';
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.primary),
        title: Text(title, style: const TextStyle(color: AppColors.primary, fontSize: 18, fontWeight: FontWeight.w700)),
      ),
      bottomNavigationBar: _loading || _error != null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Row(children: [
                  Expanded(
                    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Freight'.tr, style: TextStyle(color: AppColors.onSurfaceVariant, fontSize: 12)),
                      Text(formatInr(_freightPreview), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
                    ]),
                  ),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: AppColors.primary, minimumSize: const Size(140, 48)),
                    onPressed: _saving ? null : _save,
                    icon: _saving
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.save_outlined),
                    label: Text('Save'.tr),
                  ),
                ]),
              ),
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_error!, textAlign: TextAlign.center)))
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  children: [
                    if (_lr?.quotationNo != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Text('From quotation @quotationNo'.trParams({'quotationNo': '${_lr!.quotationNo}'}),
                            style: const TextStyle(color: AppColors.onSurfaceVariant)),
                      ),
                    _partySection('Consignor', 'Who sends the goods', Icons.upload_outlined, _consignor, 1),
                    _gap(),
                    _partySection('Consignee', 'Who receives the goods', Icons.download_outlined, _consignee, 2),
                    _gap(),
                    _routeSection(),
                    _gap(),
                    _goodsSection(),
                    _gap(),
                    _documentsSection(),
                    _gap(),
                    _freightSection(),
                    _gap(),
                    _termsSection(),
                  ],
                ),
    );
  }

  Widget _partySection(String title, String subtitle, IconData icon, _PartyFields p, int step) {
    return AppFormSection(
      icon: icon,
      title: title,
      subtitle: subtitle,
      step: step,
      trailing: TextButton.icon(
        onPressed: () => _pickCustomer(p),
        icon: const Icon(Icons.person_search_outlined, size: 18),
        label: Text(p.customerId != null ? 'Change'.tr : 'Pick customer'.tr),
      ),
      children: _partyFields(p),
    );
  }

  List<Widget> _partyFields(_PartyFields p) => [
        AppTextField(label: 'Name'.tr, controller: p.name, required: true, icon: Icons.badge_outlined,
            onChanged: (_) => p.customerId == null ? null : setState(() {})),
        _gap(),
        AppTextField(label: 'Address'.tr, controller: p.address, optional: true, maxLines: 2),
        _gap(),
        Row(children: [
          Expanded(child: AppTextField(label: 'City'.tr, controller: p.city, optional: true)),
          const SizedBox(width: 10),
          Expanded(
            child: AppTextField(label: 'PIN code'.tr, controller: p.pincode, optional: true, digitsOnly: true, maxLength: 6),
          ),
        ]),
        _gap(),
        AppDropdown<String>(
          label: 'State'.tr,
          items: _items(OptionLists.indianState),
          value: p.stateCode,
          optional: true,
          clearable: true,
          onChanged: (v) => setState(() => p.stateCode = v),
        ),
        _gap(),
        AppTextField(label: 'GSTIN', controller: p.gstin, optional: true, upperCase: true, maxLength: 15),
        _gap(),
        AppTextField(label: 'Phone'.tr, controller: p.phone, optional: true, keyboardType: TextInputType.phone),
      ];

  Widget _routeSection() => AppFormSection(
        icon: Icons.route_outlined,
        title: 'Route and vehicle'.tr,
        step: 3,
        children: [
          AppTapField(
            label: 'LR date'.tr,
            value: formatDay(_lrDate),
            icon: Icons.event_outlined,
            onTap: () async {
              final d = await _pickDate(_lrDate);
              if (d != null) setState(() => _lrDate = d);
            },
          ),
          _gap(),
          Row(children: [
            Expanded(child: AppTextField(label: 'From city'.tr, controller: _fromCity, required: true)),
            const SizedBox(width: 10),
            Expanded(child: AppTextField(label: 'To city'.tr, controller: _toCity, required: true)),
          ]),
          _gap(),
          Row(children: [
            Expanded(
              child: AppDropdown<String>(
                label: 'From state'.tr,
                items: _items(OptionLists.indianState),
                value: _fromState,
                optional: true,
                onChanged: (v) => setState(() => _fromState = v),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AppDropdown<String>(
                label: 'To state'.tr,
                items: _items(OptionLists.indianState),
                value: _toState,
                optional: true,
                onChanged: (v) => setState(() => _toState = v),
              ),
            ),
          ]),
          _gap(),
          AppTextField(
            label: 'Vehicle number'.tr,
            controller: _vehicleNo,
            optional: true,
            upperCase: true,
            hintText: 'MH12AB1234',
            enabled: _vehicleId == null,
            helperText: _vehicleId != null ? 'From your fleet'.tr : 'Type a hired truck number, or pick from your fleet'.tr,
            suffix: IconButton(
              tooltip: _vehicleId != null ? 'Clear'.tr : 'Pick from fleet'.tr,
              icon: Icon(_vehicleId != null ? Icons.close : Icons.local_shipping_outlined),
              onPressed: _vehicleId != null
                  ? () => setState(() {
                        _vehicleId = null;
                        _vehicleNo.clear();
                      })
                  : _pickVehicle,
            ),
          ),
          _gap(),
          Row(children: [
            Expanded(
              child: AppTextField(
                label: 'Driver'.tr,
                controller: _driverName,
                optional: true,
                enabled: _driverId == null,
                suffix: IconButton(
                  tooltip: _driverId != null ? 'Clear'.tr : 'Pick a driver'.tr,
                  icon: Icon(_driverId != null ? Icons.close : Icons.person_search_outlined),
                  onPressed: _driverId != null
                      ? () => setState(() {
                            _driverId = null;
                            _driverName.clear();
                            _driverPhone.clear();
                            _driverLicense.clear();
                          })
                      : _pickDriver,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AppTextField(
                label: 'Driver phone'.tr,
                controller: _driverPhone,
                optional: true,
                enabled: _driverId == null,
                keyboardType: TextInputType.phone,
              ),
            ),
          ]),
          _gap(),
          AppTextField(
            label: 'Driving licence no.'.tr,
            controller: _driverLicense,
            optional: true,
            upperCase: true,
            maxLength: 30,
            enabled: _driverId == null,
            helperText: _driverId != null ? 'Taken from the driver\'s profile'.tr : null,
          ),
        ],
      );

  Widget _goodsSection() => AppFormSection(
        icon: Icons.inventory_2_outlined,
        title: 'Goods'.tr,
        subtitle: 'Packages, said to contain and weight'.tr,
        step: 4,
        trailing: TextButton.icon(
          onPressed: () => setState(() => _packages.add(_PackageRow()..packingType = _opt.defaultCode(OptionLists.packingType))),
          icon: const Icon(Icons.add, size: 18),
          label: Text('Add row'.tr),
        ),
        children: [
          for (var i = 0; i < _packages.length; i++) _packageRow(i),
        ],
      );

  Widget _packageRow(int i) {
    final r = _packages[i];
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(children: [
        Row(children: [
          Expanded(
            flex: 2,
            child: AppTextField(label: 'Packages'.tr, controller: r.count, digitsOnly: true, required: true),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 3,
            child: AppDropdown<String>(
              label: 'Packing'.tr,
              items: _items(OptionLists.packingType),
              value: r.packingType,
              onChanged: (v) => setState(() => r.packingType = v),
            ),
          ),
          if (_packages.length > 1)
            IconButton(
              tooltip: 'Remove'.tr,
              icon: const Icon(Icons.delete_outline, color: Color(0xFFDC2626)),
              onPressed: () => setState(() => _packages.removeAt(i).dispose()),
            ),
        ]),
        _gap(),
        AppTextField(label: 'Said to contain'.tr, controller: r.description, optional: true),
        _gap(),
        Row(children: [
          Expanded(child: AppTextField(label: 'Actual wt (kg)'.tr, controller: r.actual, decimal: true, optional: true)),
          const SizedBox(width: 10),
          Expanded(child: AppTextField(label: 'Charged wt (kg)'.tr, controller: r.charged, decimal: true, optional: true)),
          const SizedBox(width: 10),
          Expanded(child: AppTextField(label: 'HSN', controller: r.hsn, digitsOnly: true, optional: true, maxLength: 8)),
        ]),
      ]),
    );
  }

  Widget _documentsSection() => AppFormSection(
        icon: Icons.receipt_long_outlined,
        title: 'Invoice and e-way bill'.tr,
        step: 5,
        children: [
          Row(children: [
            Expanded(child: AppTextField(label: 'Goods invoice no.'.tr, controller: _invoiceNo, optional: true)),
            const SizedBox(width: 10),
            Expanded(
              child: AppTapField(
                label: 'Invoice date'.tr,
                value: _invoiceDate == null ? null : formatDay(_invoiceDate),
                icon: Icons.event_outlined,
                optional: true,
                onClear: _invoiceDate == null ? null : () => setState(() => _invoiceDate = null),
                onTap: () async {
                  final d = await _pickDate(_invoiceDate);
                  if (d != null) setState(() => _invoiceDate = d);
                },
              ),
            ),
          ]),
          _gap(),
          AppTextField(label: 'Invoice value (₹)'.tr, controller: _goodsValue, decimal: true, optional: true),
          _gap(),
          Row(children: [
            Expanded(
              child: AppTextField(
                label: 'E-way bill no.'.tr,
                controller: _ewayNo,
                digitsOnly: true,
                maxLength: 12,
                optional: true,
                helperText: 'Needed when the goods are worth over ₹50,000'.tr,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AppTapField(
                label: 'Valid till'.tr,
                value: _ewayValidTill == null ? null : formatDay(_ewayValidTill),
                icon: Icons.event_available_outlined,
                optional: true,
                onClear: _ewayValidTill == null ? null : () => setState(() => _ewayValidTill = null),
                onTap: () async {
                  final d = await _pickDate(_ewayValidTill);
                  if (d != null) setState(() => _ewayValidTill = d);
                },
              ),
            ),
          ]),
          _gap(),
          AppTextField(label: 'Declared value (₹)'.tr, controller: _declaredValue, decimal: true, optional: true),
        ],
      );

  Widget _freightSection() => AppFormSection(
        icon: Icons.currency_rupee,
        title: 'Freight'.tr,
        subtitle: 'No GST on the LR; it goes on the tax invoice'.tr,
        step: 6,
        trailing: TextButton.icon(
          onPressed: () => setState(() {
            final row = _ChargeRow()..chargeCode = _opt.defaultCode(OptionLists.lrCharge);
            row.rateBasis = _opt.find(OptionLists.lrCharge, row.chargeCode)?.metaString('basis');
            _charges.add(row);
          }),
          icon: const Icon(Icons.add, size: 18),
          label: Text('Add charge'.tr),
        ),
        children: [
          for (var i = 0; i < _charges.length; i++) _chargeRow(i),
          _gap(),
          AppDropdown<String>(
            label: 'Payment term'.tr,
            items: _items(OptionLists.lrPaymentTerm),
            value: _paymentTerm,
            required: true,
            onChanged: (v) => setState(() => _paymentTerm = v),
          ),
          _gap(),
          AppDropdown<String>(
            label: 'Who pays'.tr,
            items: _items(OptionLists.lrBillingParty),
            value: _billingParty,
            onChanged: (v) => setState(() => _billingParty = v),
          ),
          if (_billingParty == 'OTHER') ...[
            _gap(),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => _pickCustomer(_billing),
                icon: const Icon(Icons.person_search_outlined, size: 18),
                label: Text('Pick billing party'.tr),
              ),
            ),
            ..._partyFields(_billing),
          ],
          _gap(),
          AppDropdown<String>(
            label: 'GST payable by'.tr,
            items: _items(OptionLists.gstPayer),
            value: _gstPayer,
            onChanged: (v) => setState(() => _gstPayer = v),
          ),
          _gap(),
          AppTextField(label: 'Advance received (₹)'.tr, controller: _advance, decimal: true, optional: true,
              onChanged: (_) => setState(() {})),
        ],
      );

  Widget _chargeRow(int i) {
    final r = _charges[i];
    final amount = r.toCharge().localAmount;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(children: [
        Row(children: [
          Expanded(
            child: AppDropdown<String>(
              label: 'Charge'.tr,
              items: _items(OptionLists.lrCharge),
              value: r.chargeCode,
              onChanged: (v) => setState(() {
                r.chargeCode = v;
                r.rateBasis = _opt.find(OptionLists.lrCharge, v)?.metaString('basis') ?? r.rateBasis;
                r.description.clear();
              }),
            ),
          ),
          IconButton(
            tooltip: 'Remove'.tr,
            icon: const Icon(Icons.delete_outline, color: Color(0xFFDC2626)),
            onPressed: () => setState(() => _charges.removeAt(i).dispose()),
          ),
        ]),
        _gap(),
        Row(children: [
          Expanded(
            flex: 3,
            child: AppDropdown<String>(
              label: 'Rate basis'.tr,
              items: _items(OptionLists.rateBasis).where((x) => x.value != 'PERCENT').toList(),
              value: r.rateBasis,
              onChanged: (v) => setState(() => r.rateBasis = v),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: AppTextField(label: 'Qty'.tr, controller: r.quantity, decimal: true, onChanged: (_) => setState(() {})),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 3,
            child: AppTextField(label: 'Rate (₹)'.tr, controller: r.rate, decimal: true, onChanged: (_) => setState(() {})),
          ),
        ]),
        Align(
          alignment: Alignment.centerRight,
          child: Text(formatInr(amount), style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
      ]),
    );
  }

  Widget _termsSection() => AppFormSection(
        icon: Icons.shield_outlined,
        title: 'Risk, insurance and terms'.tr,
        step: 7,
        children: [
          AppDropdown<String>(
            label: 'Risk'.tr,
            items: _items(OptionLists.riskType),
            value: _riskType,
            onChanged: (v) => setState(() => _riskType = v),
          ),
          _gap(),
          AppTextField(label: 'Insurance company'.tr, controller: _insuranceCompany, optional: true),
          _gap(),
          Row(children: [
            Expanded(child: AppTextField(label: 'Policy no.'.tr, controller: _insurancePolicy, optional: true)),
            const SizedBox(width: 10),
            Expanded(child: AppTextField(label: 'Insured amount (₹)'.tr, controller: _insuranceAmount, decimal: true, optional: true)),
          ]),
          _gap(),
          Row(children: [
            Expanded(
              child: AppTextField(
                label: 'Demurrage free days'.tr,
                controller: _demurrageFreeDays,
                digitsOnly: true,
                optional: true,
                maxLength: 2,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AppTextField(
                label: 'Demurrage per day (₹)'.tr,
                controller: _demurragePerDay,
                decimal: true,
                optional: true,
              ),
            ),
          ]),
          _gap(),
          AppTextField(label: 'Remarks'.tr, controller: _remarks, optional: true, maxLines: 2),
          _gap(),
          AppTextField(label: 'Terms printed on the LR'.tr, controller: _terms, optional: true, maxLines: 5),
        ],
      );
}
