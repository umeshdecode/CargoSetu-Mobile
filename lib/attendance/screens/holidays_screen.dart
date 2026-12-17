import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/widgets/app_dropdown.dart';
import 'package:cargo_setu/widgets/app_form.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../models/attendance_models.dart';
import '../services/attendance_service.dart';
import '../widgets/attendance_widgets.dart';

/// The company holiday calendar by year. Holiday managers add, change, remove and copy.
class HolidaysScreen extends StatefulWidget {
  final AttendanceService? service;
  const HolidaysScreen({super.key, this.service});

  @override
  State<HolidaysScreen> createState() => _HolidaysScreenState();
}

class _HolidaysScreenState extends State<HolidaysScreen> {
  late final AttendanceService _api = widget.service ?? AttendanceService();
  int _year = DateTime.now().year;
  HolidayYear? _data;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    OptionController.to.load(OptionLists.attendance);
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final d = await _api.holidays(_year);
      if (mounted) setState(() => _data = d);
    } catch (e) {
      if (mounted) setState(() => _error = AttendanceService.messageOf(e, fallback: 'Could not load holidays'.tr));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _edit([HolidayItem? h]) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _HolidaySheet(api: _api, holiday: h, year: _year),
    );
    if (saved == true) _load();
  }

  Future<void> _delete(HolidayItem h) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Remove holiday?'.tr),
        content: Text('@name on @date'.trParams({'name': h.name, 'date': shortDate(h.date)})),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('Cancel'.tr)),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Remove'.tr, style: const TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _api.deleteHoliday(h.holidayId!);
      AppSnackbar.success('Holiday removed'.tr);
      _load();
    } catch (e) {
      AppSnackbar.error(AttendanceService.messageOf(e));
    }
  }

  Future<void> _copy() async {
    final to = _year + 1;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Copy holidays to @year?'.trParams({'year': '$to'})),
        content: Text('Same day and month. Festival dates change every year, so check them after copying.'.tr),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('Cancel'.tr)),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: Text('Copy'.tr)),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final r = await _api.copyHolidays(_year, to);
      AppSnackbar.success('@n holidays copied'.trParams({'n': '${r.added}'}));
      setState(() {
        _year = to;
        _data = r;
      });
    } catch (e) {
      AppSnackbar.error(AttendanceService.messageOf(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    final canEdit = d?.canEdit == true;
    final today = DateTime.now();
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: AppColors.textPrimary,
        title: Text('Holidays'.tr, style: const TextStyle(fontWeight: FontWeight.w700)),
        actions: [
          if (canEdit)
            IconButton(tooltip: 'Copy to next year'.tr, onPressed: _copy, icon: const Icon(Icons.copy_all_outlined)),
        ],
      ),
      floatingActionButton: canEdit
          ? FloatingActionButton.extended(onPressed: () => _edit(), icon: const Icon(Icons.add), label: Text('Add holiday'.tr))
          : null,
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
          children: [
            Row(children: [
              IconButton(
                onPressed: () {
                  setState(() => _year--);
                  _load();
                },
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Text('$_year',
                    textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
              ),
              IconButton(
                onPressed: () {
                  setState(() => _year++);
                  _load();
                },
                icon: const Icon(Icons.chevron_right),
              ),
            ]),
            const SizedBox(height: 6),
            if (_loading && d == null)
              const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              AttendanceEmpty(icon: Icons.cloud_off_outlined, text: _error!, onRetry: _load)
            else if (d == null || d.holidays.isEmpty)
              AttendanceEmpty(icon: Icons.celebration_outlined, text: 'No holidays added for this year'.tr)
            else
              for (final h in d.holidays) ...[
                _row(h, past: h.date.isBefore(DateTime(today.year, today.month, today.day)), canEdit: canEdit),
                const SizedBox(height: 8),
              ],
          ],
        ),
      ),
    );
  }

  Widget _row(HolidayItem h, {required bool past, required bool canEdit}) {
    final c = hexColor(h.color, fallback: const Color(0xFF8B5CF6));
    return Opacity(
      opacity: past ? 0.55 : 1,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(children: [
          Container(
            width: 50,
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(color: c.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
            child: Column(children: [
              Text('${h.date.day}', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: c)),
              Text(DateFormat('MMM', Get.locale?.languageCode).format(h.date),
                  style: TextStyle(fontSize: 11, color: c, fontWeight: FontWeight.w600)),
            ]),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(h.name, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text('${DateFormat('EEEE', Get.locale?.languageCode).format(h.date)}  ·  ${h.typeLabel}',
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            ]),
          ),
          if (canEdit)
            PopupMenuButton<String>(
              onSelected: (v) => v == 'edit' ? _edit(h) : _delete(h),
              itemBuilder: (_) => [
                PopupMenuItem(value: 'edit', child: Text('Edit'.tr)),
                PopupMenuItem(value: 'delete', child: Text('Remove'.tr)),
              ],
            ),
        ]),
      ),
    );
  }
}

class _HolidaySheet extends StatefulWidget {
  final AttendanceService api;
  final HolidayItem? holiday;
  final int year;
  const _HolidaySheet({required this.api, this.holiday, required this.year});

  @override
  State<_HolidaySheet> createState() => _HolidaySheetState();
}

class _HolidaySheetState extends State<_HolidaySheet> {
  late final _name = TextEditingController(text: widget.holiday?.name ?? '');
  DateTime? _date;
  String? _type;
  String? _nameError;
  String? _dateError;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _date = widget.holiday?.date;
    _type = widget.holiday?.type ?? OptionController.to.defaultCode(OptionLists.holidayType);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date ?? DateTime(widget.year, DateTime.now().month, DateTime.now().day),
      firstDate: DateTime(widget.year - 1),
      lastDate: DateTime(widget.year + 2, 12, 31),
    );
    if (d != null) setState(() => _date = d);
  }

  Future<void> _save() async {
    setState(() {
      _nameError = _name.text.trim().isEmpty ? 'Enter the holiday name'.tr : null;
      _dateError = _date == null ? 'Choose the holiday date'.tr : null;
    });
    if (_nameError != null || _dateError != null) return;
    setState(() => _busy = true);
    try {
      await widget.api.saveHoliday(widget.holiday?.holidayId,
          date: _date!, name: _name.text, type: _type ?? OptionController.to.defaultCode(OptionLists.holidayType) ?? 'FESTIVAL');
      AppSnackbar.success('Holiday saved'.tr);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      AppSnackbar.error(AttendanceService.messageOf(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final types = OptionController.to.list(OptionLists.holidayType);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
        child: SafeArea(
          top: false,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(widget.holiday == null ? 'Add holiday'.tr : 'Edit holiday'.tr,
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
            const SizedBox(height: 14),
            AppTextField(
              label: 'Holiday name'.tr,
              controller: _name,
              required: true,
              hintText: 'For example: Diwali'.tr,
              errorText: _nameError,
            ),
            const SizedBox(height: 10),
            AppTapField(
              label: 'Date'.tr,
              value: _date == null ? null : DateFormat('EEE, d MMM yyyy', Get.locale?.languageCode).format(_date!),
              icon: Icons.event,
              onTap: _pick,
              required: true,
              errorText: _dateError,
            ),
            const SizedBox(height: 10),
            AppDropdown<String>(
              label: 'Type'.tr,
              value: _type,
              items: [for (final t in types) AppDropdownItem(value: t.code, label: t.label, subtitle: t.description)],
              onChanged: (v) => setState(() => _type = v),
              icon: Icons.category_outlined,
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: _busy ? null : _save,
                child: _busy
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text('Save'.tr),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
