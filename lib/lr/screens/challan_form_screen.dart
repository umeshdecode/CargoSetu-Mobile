import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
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

/// Creates or edits a draft truck hire challan: the truck (own or hired), driver, hire
/// amounts and the booked LRs loaded on it. Returns the saved challan.
class ChallanFormScreen extends StatefulWidget {
  final String? uuid;

  /// LRs to tick on a new challan (for example the LR the user came from).
  final List<String> preselectLrUuids;
  const ChallanFormScreen({super.key, this.uuid, this.preselectLrUuids = const []});

  @override
  State<ChallanFormScreen> createState() => _ChallanFormScreenState();
}

class _ChallanFormScreenState extends State<ChallanFormScreen> {
  final _api = LrApi();
  ChallanModel? _challan;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  DateTime _date = DateTime.now();
  String? _source;
  int? _vehicleId;
  int? _driverId;
  final _vehicleNo = TextEditingController();
  final _ownerName = TextEditingController();
  final _ownerPhone = TextEditingController();
  final _ownerPan = TextEditingController();
  final _brokerName = TextEditingController();
  final _brokerPhone = TextEditingController();
  final _driverName = TextEditingController();
  final _driverPhone = TextEditingController();
  final _driverLicense = TextEditingController();
  final _fromCity = TextEditingController();
  final _toCity = TextEditingController();
  final _hire = TextEditingController();
  final _advance = TextEditingController();
  final _remarks = TextEditingController();

  /// LRs that can be loaded: booked LRs not on a challan, plus the ones already on this challan.
  final List<LrModel> _available = [];
  final Set<String> _selected = {};

  OptionController get _opt => OptionController.to;

  bool get _hired => _opt.find(OptionLists.vehicleSource, _source ?? '')?.metaBool('hire') ?? false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      await _opt.load(OptionLists.lr);
      final c = widget.uuid == null ? ChallanModel() : await _api.challan(widget.uuid!);
      final free = await _api.list(forChallan: true, size: 100);
      if (!mounted) return;
      setState(() {
        _challan = c;
        _fill(c);
        _available
          ..clear()
          ..addAll(c.lrs)
          ..addAll(free.items.where((lr) => !c.lrUuids.contains(lr.uuid)));
        _selected
          ..clear()
          ..addAll(c.lrUuids);
        if (!c.isSaved) {
          _selected.addAll(widget.preselectLrUuids.where((u) => _available.any((lr) => lr.uuid == u)));
          _fillRouteFromLrs();
        }
      });
    } catch (e) {
      if (mounted) setState(() => _error = LrApi.messageOf(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _fill(ChallanModel c) {
    _date = c.challanDate ?? DateTime.now();
    _source = c.vehicleSource ?? _opt.defaultCode(OptionLists.vehicleSource);
    _vehicleId = c.vehicleId;
    _vehicleNo.text = c.vehicleNo ?? '';
    _ownerName.text = c.ownerName ?? '';
    _ownerPhone.text = c.ownerPhone ?? '';
    _ownerPan.text = c.ownerPan ?? '';
    _brokerName.text = c.brokerName ?? '';
    _brokerPhone.text = c.brokerPhone ?? '';
    _driverId = c.driverId;
    _driverName.text = c.driverName ?? '';
    _driverPhone.text = c.driverPhone ?? '';
    _driverLicense.text = c.driverLicenseNo ?? '';
    _fromCity.text = c.fromCity ?? '';
    _toCity.text = c.toCity ?? '';
    _hire.text = c.hireAmount == null ? '' : numText(c.hireAmount);
    _advance.text = c.advanceAmount == null ? '' : numText(c.advanceAmount);
    _remarks.text = c.remarks ?? '';
  }

  /// Fills empty from/to cities from the first ticked LR.
  void _fillRouteFromLrs() {
    final first = _available.where((lr) => _selected.contains(lr.uuid)).firstOrNull;
    if (first == null) return;
    if (_fromCity.text.trim().isEmpty) _fromCity.text = first.fromCity ?? '';
    if (_toCity.text.trim().isEmpty) _toCity.text = first.toCity ?? '';
    if (_vehicleNo.text.trim().isEmpty && first.vehicleNo != null && _vehicleId == null) _vehicleNo.text = first.vehicleNo!;
  }

  @override
  void dispose() {
    for (final c in [
      _vehicleNo, _ownerName, _ownerPhone, _ownerPan, _brokerName, _brokerPhone, _driverName, _driverPhone, _driverLicense,
      _fromCity, _toCity, _hire, _advance, _remarks,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _t(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
  double? _num(TextEditingController c) => double.tryParse(c.text.replaceAll(',', '').trim());

  Future<void> _save() async {
    if (_saving) return;
    final pan = _ownerPan.text.trim().toUpperCase();
    if (_hired && pan.isNotEmpty && !RegExp(r'^[A-Z]{5}[0-9]{4}[A-Z]$').hasMatch(pan)) {
      AppSnackbar.error('Owner PAN should look like ABCDE1234F.'.tr);
      return;
    }
    final hire = _num(_hire);
    final advance = _num(_advance);
    if (_hired && hire != null && advance != null && advance > hire) {
      AppSnackbar.error('The advance can\'t be more than the hire amount.'.tr);
      return;
    }
    final base = _challan ?? ChallanModel();
    final c = ChallanModel(
      uuid: base.uuid,
      challanDate: _date,
      status: base.status,
      vehicleSource: _source,
      vehicleId: _vehicleId,
      vehicleNo: _vehicleId == null ? _t(_vehicleNo)?.toUpperCase().replaceAll(' ', '') : null,
      ownerName: _hired ? _t(_ownerName) : null,
      ownerPhone: _hired ? _t(_ownerPhone) : null,
      ownerPan: _hired && pan.isNotEmpty ? pan : null,
      brokerName: _hired ? _t(_brokerName) : null,
      brokerPhone: _hired ? _t(_brokerPhone) : null,
      driverId: _driverId,
      driverName: _driverId == null ? _t(_driverName) : null,
      driverPhone: _driverId == null ? _t(_driverPhone) : null,
      driverLicenseNo: _t(_driverLicense)?.toUpperCase(),
      fromCity: _t(_fromCity),
      toCity: _t(_toCity),
      hireAmount: _hired ? hire : null,
      advanceAmount: _hired ? advance : null,
      remarks: _t(_remarks),
      lrUuids: _available.where((lr) => _selected.contains(lr.uuid)).map((lr) => lr.uuid!).toList(),
    );
    setState(() => _saving = true);
    try {
      final saved = await _api.saveChallan(c);
      closeScreen(saved);
      AppSnackbar.success('Challan saved'.tr);
    } catch (e) {
      AppSnackbar.error(LrApi.messageOf(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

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
        if (_driverLicense.text.trim().isEmpty) _driverLicense.text = d.licenseNumber ?? '';
      });
    }
  }

  Widget _gap() => const SizedBox(height: 12);

  @override
  Widget build(BuildContext context) {
    final editing = _challan?.isSaved == true;
    final hire = _num(_hire) ?? 0;
    final advance = _num(_advance) ?? 0;
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.primary),
        title: Text(editing ? 'Edit @displayNo'.trParams({'displayNo': '${_challan!.displayNo}'}) : 'New challan'.tr,
            style: const TextStyle(color: AppColors.primary, fontSize: 18, fontWeight: FontWeight.w700)),
      ),
      bottomNavigationBar: _loading || _error != null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Row(children: [
                  Expanded(
                    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('@length LRs loaded'.trParams({'length': '${_selected.length}'}),
                          style: const TextStyle(color: AppColors.onSurfaceVariant, fontSize: 12)),
                      if (_hired)
                        Text('Balance @formatInr'.trParams({'formatInr': '${formatInr(hire - advance)}'}),
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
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
                    _lrSection(),
                    _gap(),
                    _truckSection(),
                    _gap(),
                    _driverSection(),
                    if (_hired) ...[_gap(), _hireSection()],
                    _gap(),
                    AppFormSection(
                      icon: Icons.notes_outlined,
                      title: 'Remarks'.tr,
                      children: [AppTextField(label: 'Remarks'.tr, controller: _remarks, optional: true, maxLines: 3)],
                    ),
                  ],
                ),
    );
  }

  Widget _lrSection() => AppFormSection(
        icon: Icons.receipt_long_outlined,
        title: 'LRs on this truck'.tr,
        subtitle: 'Booked LRs that are not on another challan'.tr,
        step: 1,
        children: [
          if (_available.isEmpty)
            Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text('No booked LRs are waiting. Book an LR first; you can still save this challan and add LRs later.'.tr,
                  style: TextStyle(color: AppColors.onSurfaceVariant)),
            ),
          for (final lr in _available)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _selected.contains(lr.uuid),
              onChanged: (v) => setState(() {
                v == true ? _selected.add(lr.uuid!) : _selected.remove(lr.uuid);
                if (v == true) _fillRouteFromLrs();
              }),
              title: Text('${lr.displayNo}  ·  ${lr.route}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              subtitle: Text(
                '${lr.consignor.name ?? '-'} → ${lr.consignee.name ?? '-'}\n'
                '${lr.totalPackages ?? 0} pkgs · ${numText(lr.totalChargedWeight)} kg',
                style: const TextStyle(fontSize: 12.5),
              ),
              isThreeLine: true,
            ),
        ],
      );

  Widget _truckSection() => AppFormSection(
        icon: Icons.local_shipping_outlined,
        title: 'Truck'.tr,
        step: 2,
        children: [
          AppTapField(
            label: 'Challan date'.tr,
            value: formatDay(_date),
            icon: Icons.event_outlined,
            onTap: () async {
              final d = await showDatePicker(
                context: context,
                initialDate: _date,
                firstDate: DateTime(2020),
                lastDate: DateTime.now().add(const Duration(days: 60)),
              );
              if (d != null) setState(() => _date = d);
            },
          ),
          _gap(),
          AppDropdown<String>(
            label: 'Vehicle'.tr,
            items: [for (final o in _opt.list(OptionLists.vehicleSource)) AppDropdownItem(value: o.code, label: o.label)],
            value: _source,
            required: true,
            onChanged: (v) => setState(() {
              _source = v;
              if (_hired && _vehicleId != null) {
                _vehicleId = null;
                _vehicleNo.clear();
              }
            }),
          ),
          _gap(),
          AppTextField(
            label: 'Vehicle number'.tr,
            controller: _vehicleNo,
            optional: true,
            upperCase: true,
            hintText: 'MH12AB1234',
            enabled: _vehicleId == null,
            helperText: _vehicleId != null ? 'From your fleet'.tr : (_hired ? 'The hired truck\'s number'.tr : 'Pick from your fleet'.tr),
            suffix: _hired
                ? null
                : IconButton(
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
            Expanded(child: AppTextField(label: 'From city'.tr, controller: _fromCity, optional: true)),
            const SizedBox(width: 10),
            Expanded(child: AppTextField(label: 'To city'.tr, controller: _toCity, optional: true)),
          ]),
        ],
      );

  Widget _driverSection() => AppFormSection(
        icon: Icons.person_outline,
        title: 'Driver'.tr,
        step: 3,
        children: [
          AppTextField(
            label: 'Driver name'.tr,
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
                      })
                  : _pickDriver,
            ),
          ),
          _gap(),
          Row(children: [
            Expanded(
              child: AppTextField(
                label: 'Driver phone'.tr,
                controller: _driverPhone,
                optional: true,
                enabled: _driverId == null,
                keyboardType: TextInputType.phone,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(child: AppTextField(label: 'Licence no.'.tr, controller: _driverLicense, optional: true, upperCase: true)),
          ]),
        ],
      );

  Widget _hireSection() => AppFormSection(
        icon: Icons.handshake_outlined,
        title: 'Truck owner and hire'.tr,
        subtitle: 'Printed on the challan; balance is paid on arrival'.tr,
        step: 4,
        children: [
          AppTextField(label: 'Owner name'.tr, controller: _ownerName, optional: true, icon: Icons.badge_outlined),
          _gap(),
          Row(children: [
            Expanded(
              child: AppTextField(label: 'Owner phone'.tr, controller: _ownerPhone, optional: true, keyboardType: TextInputType.phone),
            ),
            const SizedBox(width: 10),
            Expanded(child: AppTextField(label: 'Owner PAN'.tr, controller: _ownerPan, optional: true, upperCase: true, maxLength: 10)),
          ]),
          _gap(),
          Row(children: [
            Expanded(child: AppTextField(label: 'Broker name'.tr, controller: _brokerName, optional: true)),
            const SizedBox(width: 10),
            Expanded(
              child: AppTextField(label: 'Broker phone'.tr, controller: _brokerPhone, optional: true, keyboardType: TextInputType.phone),
            ),
          ]),
          _gap(),
          Row(children: [
            Expanded(
              child: AppTextField(
                label: 'Hire amount'.tr,
                controller: _hire,
                optional: true,
                decimal: true,
                prefixText: '₹ ',
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AppTextField(
                label: 'Advance paid'.tr,
                controller: _advance,
                optional: true,
                decimal: true,
                prefixText: '₹ ',
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => setState(() {}),
              ),
            ),
          ]),
        ],
      );
}
