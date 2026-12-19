import 'package:cargo_setu/attendance/widgets/attendance_widgets.dart'
    show AttendanceEmpty;
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/profile/model/staff_model.dart';
import 'package:cargo_setu/staff_management/services/staff_service.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/util/close_screen.dart';
import 'package:cargo_setu/widgets/app_dropdown.dart';
import 'package:cargo_setu/widgets/app_form.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../models/leave_models.dart';
import '../services/leave_service.dart';

/// Leave settings (LEAVE_CONFIG): the company's leave types and their rules, and HR balance changes.
class LeaveSettingsScreen extends StatefulWidget {
  final LeaveService? service;

  /// Tests pass the staff list; the app loads it.
  final List<StaffModel>? staff;
  const LeaveSettingsScreen({super.key, this.service, this.staff});

  @override
  State<LeaveSettingsScreen> createState() => _LeaveSettingsScreenState();
}

class _LeaveSettingsScreenState extends State<LeaveSettingsScreen> {
  late final LeaveService _api = widget.service ?? LeaveService();
  LeaveTypes? _types;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    OptionController.to.load(OptionLists.leave);
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _types == null;
      _error = null;
    });
    try {
      final t = await _api.types();
      if (mounted) setState(() => _types = t);
    } catch (e) {
      if (mounted)
        setState(
          () => _error = LeaveService.messageOf(
            e,
            fallback: 'Could not load leave types'.tr,
          ),
        );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _edit(LeaveTypeItem? t) async {
    final ok = await Get.to<bool>(
      () => LeaveTypeFormScreen(type: t, service: widget.service),
    );
    if (ok == true && mounted) _load();
  }

  Future<void> _toggle(LeaveTypeItem t, bool active) async {
    try {
      await _api.saveType(t.leaveTypeId, {'active': active});
      AppSnackbar.success('Leave type saved'.tr);
      _load();
    } catch (e) {
      AppSnackbar.error(LeaveService.messageOf(e));
    }
  }

  Future<void> _adjust() async {
    final types = (_types?.types ?? const <LeaveTypeItem>[])
        .where((t) => t.active && t.paid && !t.unlimited)
        .toList();
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) =>
          _AdjustSheet(api: _api, types: types, staff: widget.staff),
    );
    if (ok == true) AppSnackbar.success('Leave balance changed'.tr);
  }

  String _rule(LeaveTypeItem t) {
    if (t.compOff)
      return 'Earned by working on off days, valid @n days'.trParams({
        'n': '${t.validityDays ?? 60}',
      });
    if (!t.paid) return 'Unpaid, no limit'.tr;
    if (t.unlimited) return 'Paid, no limit'.tr;
    final parts = <String>[];
    switch (t.accrual) {
      case 'MONTHLY':
        parts.add(
          '@n a year, added monthly'.trParams({'n': daysText(t.quotaPerYear)}),
        );
      case 'PER_DAYS_WORKED':
        parts.add(
          '1 for every @n days worked'.trParams({
            'n': '${t.daysWorkedPerLeave ?? 20}',
          }),
        );
      case 'YEARLY':
        parts.add('@n a year'.trParams({'n': daysText(t.quotaPerYear)}));
      default:
        parts.add(t.accrualLabel ?? t.accrual);
    }
    if (t.carryForwardMax > 0)
      parts.add(
        'up to @n carried forward'.trParams({'n': daysText(t.carryForwardMax)}),
      );
    if (t.docAfterDays != null)
      parts.add('document after @n days'.trParams({'n': '${t.docAfterDays}'}));
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final t = _types;
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: AppColors.textPrimary,
        title: Text(
          'Leave settings'.tr,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          if (t?.canEdit == true)
            TextButton.icon(
              onPressed: _adjust,
              icon: const Icon(Icons.exposure_outlined),
              label: Text('Change balance'.tr),
            ),
        ],
      ),
      floatingActionButton: t?.canEdit == true
          ? FloatingActionButton.extended(
              onPressed: () => _edit(null),
              icon: const Icon(Icons.add),
              label: Text('Add leave type'.tr),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: _load,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                children: [
                  if (_error != null && t == null)
                    AttendanceEmpty(
                      icon: Icons.cloud_off_outlined,
                      text: _error!,
                      onRetry: _load,
                    )
                  else if (t != null) ...[
                    AppInfoNote(
                      'Every staff member sees the active types they can take. Switch a type off to stop new requests.'
                          .tr,
                    ),
                    const SizedBox(height: 12),
                    for (final x in t.types) ...[
                      Material(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: t.canEdit ? () => _edit(x) : null,
                          child: Container(
                            padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: x.colour.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    x.short,
                                    style: TextStyle(
                                      color: x.colour,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        x.name,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: x.active
                                              ? AppColors.textPrimary
                                              : AppColors.textHint,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        _rule(x),
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (t.canEdit)
                                  Switch(
                                    value: x.active,
                                    onChanged: (v) => _toggle(x, v),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                  ],
                ],
              ),
      ),
    );
  }
}

/// Add or change a leave type.
class LeaveTypeFormScreen extends StatefulWidget {
  final LeaveTypeItem? type;
  final LeaveService? service;
  const LeaveTypeFormScreen({super.key, this.type, this.service});

  @override
  State<LeaveTypeFormScreen> createState() => _LeaveTypeFormScreenState();
}

class _LeaveTypeFormScreenState extends State<LeaveTypeFormScreen> {
  late final LeaveService _api = widget.service ?? LeaveService();
  late final _name = TextEditingController(
    text: widget.type?.rawName ?? widget.type?.name ?? '',
  );
  late final _short = TextEditingController(text: widget.type?.short ?? '');
  late final _quota = TextEditingController(
    text: widget.type == null ? '' : daysText(widget.type!.quotaPerYear),
  );
  late final _perDays = TextEditingController(
    text: '${widget.type?.daysWorkedPerLeave ?? 20}',
  );
  late final _carry = TextEditingController(
    text: widget.type == null ? '0' : daysText(widget.type!.carryForwardMax),
  );
  late final _docAfter = TextEditingController(
    text: widget.type?.docAfterDays?.toString() ?? '',
  );
  late final _validity = TextEditingController(
    text: '${widget.type?.validityDays ?? 60}',
  );
  late bool _paid = widget.type?.paid ?? true;
  late bool _unlimited = widget.type?.unlimited ?? false;
  late String _accrual = widget.type?.accrual ?? 'YEARLY';
  late bool _halfDay = widget.type?.halfDayAllowed ?? true;
  late bool _countOff = widget.type?.countOffDays ?? false;
  late bool _encash = widget.type?.encashable ?? false;
  late String? _gender = widget.type?.gender;
  late List<String> _employment = List.of(
    widget.type?.employmentTypes ?? const [],
  );
  bool _saving = false;
  bool _tried = false;

  bool get _compOff => widget.type?.compOff ?? false;

  @override
  void dispose() {
    for (final c in [
      _name,
      _short,
      _quota,
      _perDays,
      _carry,
      _docAfter,
      _validity,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _tried = true);
    if (_name.text.trim().isEmpty) return;
    final data = <String, dynamic>{
      'name': _name.text.trim(),
      'shortName': _short.text.trim(),
      'paid': _paid,
      'unlimited': !_paid || _unlimited,
      'halfDayAllowed': _halfDay,
      'countOffDays': _countOff,
      'encashable': _encash,
      'gender': _gender ?? '',
      'employmentTypes': _employment,
      'docAfterDays': int.tryParse(_docAfter.text.trim()) ?? 0,
    };
    if (_compOff) {
      data['validityDays'] = int.tryParse(_validity.text.trim()) ?? 60;
    } else if (_paid && !_unlimited) {
      data['accrual'] = _accrual;
      if (_accrual == 'PER_DAYS_WORKED') {
        data['daysWorkedPerLeave'] = int.tryParse(_perDays.text.trim()) ?? 20;
      } else {
        data['quotaPerYear'] = double.tryParse(_quota.text.trim()) ?? 0;
      }
      data['carryForwardMax'] = double.tryParse(_carry.text.trim()) ?? 0;
    }
    setState(() => _saving = true);
    try {
      await _api.saveType(widget.type?.leaveTypeId, data);
      AppSnackbar.success('Leave type saved'.tr);
      closeScreen(true);
    } catch (e) {
      AppSnackbar.error(LeaveService.messageOf(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final opts = OptionController.to;
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: AppColors.textPrimary,
        title: Text(
          widget.type == null ? 'Add leave type'.tr : 'Edit leave type'.tr,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: SizedBox(
            height: 50,
            child: ElevatedButton(
              onPressed: _saving ? null : _save,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryBlue,
                foregroundColor: Colors.white,
              ),
              child: Text('Save'.tr),
            ),
          ),
        ),
      ),
      body: Obx(() {
        opts.lists.length; // rebuild when option lists arrive
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            AppFormSection(
              icon: Icons.badge_outlined,
              title: 'Name'.tr,
              children: [
                AppTextField(
                  label: 'Leave type name'.tr,
                  controller: _name,
                  required: true,
                  hintText: 'For example: Marriage leave'.tr,
                  errorText: _tried && _name.text.trim().isEmpty
                      ? 'Enter the leave type name'.tr
                      : null,
                ),
                const SizedBox(height: 12),
                AppTextField(
                  label: 'Short name'.tr,
                  controller: _short,
                  optional: true,
                  maxLength: 10,
                  upperCase: true,
                  hintText: 'ML',
                ),
              ],
            ),
            const SizedBox(height: 14),
            AppFormSection(
              icon: Icons.rule_outlined,
              title: 'Rules'.tr,
              children: [
                if (!_compOff) ...[
                  _tile(
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('Paid leave'.tr),
                      subtitle: Text('Off: salary is cut for these days'.tr),
                      value: _paid,
                      onChanged: (v) => setState(() => _paid = v),
                    ),
                  ),
                  if (_paid)
                    _tile(
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('No limit'.tr),
                        subtitle: Text('No balance is kept'.tr),
                        value: _unlimited,
                        onChanged: (v) => setState(() => _unlimited = v),
                      ),
                    ),
                  if (_paid && !_unlimited) ...[
                    const SizedBox(height: 8),
                    AppDropdown<String>(
                      label: 'How leave is added'.tr,
                      value: _accrual,
                      items: [
                        for (final o
                            in opts
                                .list(OptionLists.leaveAccrual)
                                .where((o) => o.code != 'NONE'))
                          AppDropdownItem(
                            value: o.code,
                            label: o.label,
                            subtitle: o.description,
                          ),
                      ],
                      onChanged: (v) =>
                          setState(() => _accrual = v ?? 'YEARLY'),
                    ),
                    const SizedBox(height: 12),
                    if (_accrual == 'PER_DAYS_WORKED')
                      AppTextField(
                        label: 'Days worked for 1 leave'.tr,
                        controller: _perDays,
                        digitsOnly: true,
                        keyboardType: TextInputType.number,
                      )
                    else
                      AppTextField(
                        label: 'Days in a year'.tr,
                        controller: _quota,
                        decimal: true,
                        keyboardType: TextInputType.number,
                      ),
                    const SizedBox(height: 12),
                    AppTextField(
                      label: 'Carry to next year (max days)'.tr,
                      controller: _carry,
                      decimal: true,
                      keyboardType: TextInputType.number,
                      helperText: '0 = unused days lapse at year end'.tr,
                    ),
                  ],
                ] else
                  AppTextField(
                    label: 'Valid for (days)'.tr,
                    controller: _validity,
                    digitsOnly: true,
                    keyboardType: TextInputType.number,
                  ),
                const SizedBox(height: 4),
                _tile(
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('Half day allowed'.tr),
                    value: _halfDay,
                    onChanged: (v) => setState(() => _halfDay = v),
                  ),
                ),
                _tile(
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'Count holidays and week offs inside the leave'.tr,
                    ),
                    value: _countOff,
                    onChanged: (v) => setState(() => _countOff = v),
                  ),
                ),
                if (_paid && !_compOff)
                  _tile(
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('Can be encashed at exit'.tr),
                      value: _encash,
                      onChanged: (v) => setState(() => _encash = v),
                    ),
                  ),
                AppTextField(
                  label: 'Document needed after (days)'.tr,
                  controller: _docAfter,
                  optional: true,
                  digitsOnly: true,
                  keyboardType: TextInputType.number,
                  helperText: 'Empty = never needed'.tr,
                ),
              ],
            ),
            const SizedBox(height: 14),
            AppFormSection(
              icon: Icons.groups_outlined,
              title: 'Who can take it'.tr,
              children: [
                AppDropdown<String>(
                  label: 'Gender'.tr,
                  value: _gender,
                  hint: 'Everyone'.tr,
                  clearable: true,
                  items: [
                    for (final o in opts.list(OptionLists.gender))
                      AppDropdownItem(value: o.code, label: o.label),
                  ],
                  onChanged: (v) => setState(() => _gender = v),
                ),
                const SizedBox(height: 12),
                AppFieldLabel('Employment type'.tr, optional: true),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final o in opts.list(OptionLists.employmentType))
                      FilterChip(
                        label: Text(o.label),
                        selected: _employment.contains(o.code),
                        onSelected: (v) => setState(
                          () => v
                              ? _employment.add(o.code)
                              : _employment.remove(o.code),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'None chosen = everyone'.tr,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ],
        );
      }),
    );
  }
}

class _AdjustSheet extends StatefulWidget {
  final LeaveService api;
  final List<LeaveTypeItem> types;
  final List<StaffModel>? staff;
  const _AdjustSheet({required this.api, required this.types, this.staff});

  @override
  State<_AdjustSheet> createState() => _AdjustSheetState();
}

class _AdjustSheetState extends State<_AdjustSheet> {
  List<StaffModel> _staff = const [];
  int? _staffId;
  int? _typeId;
  bool _add = true;
  final _days = TextEditingController();
  final _note = TextEditingController();
  bool _saving = false;
  bool _tried = false;

  @override
  void initState() {
    super.initState();
    if (widget.staff != null) {
      _staff = widget.staff!;
    } else {
      StaffService()
          .getStaff()
          .then((s) {
            if (mounted) setState(() => _staff = s);
          })
          .catchError((_) {});
    }
  }

  @override
  void dispose() {
    _days.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _tried = true);
    final d = double.tryParse(_days.text.trim());
    if (_staffId == null ||
        _typeId == null ||
        d == null ||
        d <= 0 ||
        _note.text.trim().isEmpty)
      return;
    setState(() => _saving = true);
    try {
      await widget.api.adjust(
        staffId: _staffId!,
        leaveTypeId: _typeId!,
        days: _add ? d : -d,
        note: _note.text,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      AppSnackbar.error(LeaveService.messageOf(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = double.tryParse(_days.text.trim());
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        20 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Change a leave balance'.tr,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              'For opening balances or corrections. Every change is kept in the history.'
                  .tr,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 14),
            AppDropdown<int>(
              label: 'Staff member'.tr,
              required: true,
              value: _staffId,
              hint: 'Choose the staff member'.tr,
              errorText: _tried && _staffId == null
                  ? 'Choose the staff member'.tr
                  : null,
              items: [
                for (final s in _staff)
                  if (s.staffId != null)
                    AppDropdownItem(
                      value: s.staffId!,
                      label: s.fullName,
                      subtitle: s.employeeCode,
                    ),
              ],
              onChanged: (v) => setState(() => _staffId = v),
            ),
            const SizedBox(height: 12),
            AppDropdown<int>(
              label: 'Leave type'.tr,
              required: true,
              value: _typeId,
              hint: 'Choose the leave type'.tr,
              errorText: _tried && _typeId == null
                  ? 'Choose the leave type'.tr
                  : null,
              items: [
                for (final t in widget.types)
                  AppDropdownItem(value: t.leaveTypeId, label: t.name),
              ],
              onChanged: (v) => setState(() => _typeId = v),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: Text('Add days'.tr),
                  selected: _add,
                  onSelected: (_) => setState(() => _add = true),
                ),
                ChoiceChip(
                  label: Text('Remove days'.tr),
                  selected: !_add,
                  onSelected: (_) => setState(() => _add = false),
                ),
              ],
            ),
            const SizedBox(height: 12),
            AppTextField(
              label: 'Days'.tr,
              controller: _days,
              required: true,
              decimal: true,
              keyboardType: TextInputType.number,
              hintText: '1.5',
              errorText: _tried && (d == null || d <= 0)
                  ? 'Enter the days to add or remove'.tr
                  : null,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            AppTextField(
              label: 'Reason'.tr,
              controller: _note,
              required: true,
              hintText: 'For example: opening balance from old register'.tr,
              errorText: _tried && _note.text.trim().isEmpty
                  ? 'Write the reason'.tr
                  : null,
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: _saving ? null : _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryBlue,
                  foregroundColor: Colors.white,
                ),
                child: Text('Save'.tr),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// SwitchListTile inside a coloured card needs its own Material.
Widget _tile(Widget child) =>
    Material(type: MaterialType.transparency, child: child);
