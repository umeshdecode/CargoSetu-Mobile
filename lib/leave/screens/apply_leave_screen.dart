import 'dart:async';

import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/util/close_screen.dart';
import 'package:cargo_setu/widgets/app_dropdown.dart';
import 'package:cargo_setu/widgets/app_form.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../models/leave_models.dart';
import '../services/leave_service.dart';
import '../widgets/leave_widgets.dart';

/// Apply for leave: type, dates (or half a day), reason and a document when the type needs one.
/// A live preview shows days, paid / unpaid and the balance before and after.
class ApplyLeaveScreen extends StatefulWidget {
  final List<LeaveBalance> balances;
  final LeaveService? service;
  final int? initialTypeId;
  final DateTime? initialFrom;
  final DateTime? initialTo;
  const ApplyLeaveScreen({super.key, required this.balances, this.service, this.initialTypeId, this.initialFrom, this.initialTo});

  @override
  State<ApplyLeaveScreen> createState() => _ApplyLeaveScreenState();
}

class _ApplyLeaveScreenState extends State<ApplyLeaveScreen> {
  late final LeaveService _api = widget.service ?? LeaveService();
  final _reason = TextEditingController();
  int? _typeId;
  DateTime? _from;
  DateTime? _to;
  String _part = 'FULL';
  LeaveDocument? _doc;
  LeavePreview? _preview;
  String? _previewError;
  bool _previewing = false;
  bool _saving = false;
  bool _tried = false;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _typeId = widget.initialTypeId ?? (widget.balances.isEmpty ? null : widget.balances.first.leaveTypeId);
    _from = widget.initialFrom;
    _to = widget.initialTo;
    if (_from != null) _loadPreview();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _reason.dispose();
    super.dispose();
  }

  LeaveBalance? get _type {
    for (final b in widget.balances) {
      if (b.leaveTypeId == _typeId) return b;
    }
    return null;
  }

  bool get _oneDate => _from != null && (_to == null || _to == _from);

  void _changed() {
    if (!_oneDate || _type?.halfDayAllowed == false) _part = 'FULL';
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), _loadPreview);
    setState(() {});
  }

  Future<void> _loadPreview() async {
    if (_typeId == null || _from == null) {
      setState(() => _preview = null);
      return;
    }
    setState(() {
      _previewing = true;
      _previewError = null;
    });
    try {
      final p = await _api.preview(leaveTypeId: _typeId!, from: _from!, to: _to, dayPart: _part);
      if (mounted) setState(() => _preview = p);
    } catch (e) {
      if (mounted) {
        setState(() {
          _preview = null;
          _previewError = LeaveService.messageOf(e);
        });
      }
    } finally {
      if (mounted) setState(() => _previewing = false);
    }
  }

  Future<void> _pickDate(bool from) async {
    final now = DateTime.now();
    final first = DateTime(now.year, now.month, now.day).subtract(const Duration(days: 31));
    final initial = from ? (_from ?? now) : (_to ?? _from ?? now);
    final d = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(first) ? first : initial,
      firstDate: from ? first : (_from ?? first),
      lastDate: now.add(const Duration(days: 366)),
    );
    if (d == null) return;
    if (from) {
      _from = d;
      if (_to != null && (_to!.isBefore(d) || _to!.year != d.year)) _to = null;
    } else {
      _to = d;
    }
    _changed();
  }

  Future<void> _pickDocument() async {
    final file = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: const ['jpg', 'jpeg', 'png', 'pdf']);
    if (file == null) return;
    if (await file.length() > 10 * 1024 * 1024) {
      AppSnackbar.error('Document must be 10 MB or smaller'.tr);
      return;
    }
    final bytes = await file.readAsBytes();
    setState(() => _doc = LeaveDocument(bytes, file.name));
  }

  Future<void> _submit() async {
    setState(() => _tried = true);
    if (_typeId == null || _from == null || _reason.text.trim().isEmpty) return;
    final p = _preview;
    if (p != null && p.docRequired && _doc == null) {
      AppSnackbar.error("Attach a document (like a doctor's note) for this many days".tr);
      return;
    }
    var acceptUnpaid = false;
    if (p != null && p.unpaidDays > 0 && (_type?.paid ?? true)) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Not enough balance'.tr),
          content: Text('@unpaid of these days will be unpaid (salary is cut). Apply anyway?'
              .trParams({'unpaid': daysLabel(p.unpaidDays)})),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('Cancel'.tr)),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: Text('Apply anyway'.tr)),
          ],
        ),
      );
      if (ok != true) return;
      acceptUnpaid = true;
    }
    setState(() => _saving = true);
    try {
      await _api.apply(
        leaveTypeId: _typeId!,
        from: _from!,
        to: _to,
        dayPart: _part,
        reason: _reason.text,
        acceptUnpaid: acceptUnpaid,
        document: _doc,
      );
      AppSnackbar.success('Leave sent for approval'.tr);
      closeScreen(true);
    } catch (e) {
      AppSnackbar.error(LeaveService.messageOf(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = Get.locale?.languageCode;
    final fmt = DateFormat('EEE, d MMM yyyy', lang);
    final type = _type;
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: AppColors.textPrimary,
        title: Text('Apply leave'.tr, style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: SizedBox(
            height: 50,
            child: ElevatedButton.icon(
              onPressed: _saving ? null : _submit,
              icon: _saving
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.send_outlined),
              label: Text('Send for approval'.tr),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryBlue,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          AppFormSection(
            icon: Icons.beach_access_outlined,
            title: 'Leave'.tr,
            children: [
              AppDropdown<int>(
                label: 'Leave type'.tr,
                required: true,
                value: _typeId,
                hint: 'Choose the leave type'.tr,
                errorText: _tried && _typeId == null ? 'Choose the leave type'.tr : null,
                items: [
                  for (final b in widget.balances)
                    AppDropdownItem(
                      value: b.leaveTypeId,
                      label: b.name,
                      subtitle: b.unlimited
                          ? (b.paid ? null : 'Salary is cut for these days'.tr)
                          : 'Available: @n'.trParams({'n': daysText(b.available ?? 0)}),
                    ),
                ],
                onChanged: (v) {
                  _typeId = v;
                  _changed();
                },
              ),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(
                  child: AppTapField(
                    label: 'From'.tr,
                    required: true,
                    value: _from == null ? null : fmt.format(_from!),
                    placeholder: 'Choose date'.tr,
                    icon: Icons.event_outlined,
                    errorText: _tried && _from == null ? 'Choose the from date'.tr : null,
                    onTap: () => _pickDate(true),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AppTapField(
                    label: 'To'.tr,
                    value: _to == null ? null : fmt.format(_to!),
                    placeholder: 'Same day'.tr,
                    icon: Icons.event_available_outlined,
                    onTap: () => _pickDate(false),
                    onClear: _to == null
                        ? null
                        : () {
                            _to = null;
                            _changed();
                          },
                  ),
                ),
              ]),
              if (_oneDate && type?.halfDayAllowed != false) ...[
                const SizedBox(height: 12),
                Wrap(spacing: 8, children: [
                  for (final p in const ['FULL', 'FIRST_HALF', 'SECOND_HALF'])
                    ChoiceChip(
                      label: Text(p == 'FULL' ? 'Full day'.tr : (p == 'FIRST_HALF' ? 'First half'.tr : 'Second half'.tr)),
                      selected: _part == p,
                      onSelected: (_) {
                        _part = p;
                        _changed();
                      },
                    ),
                ]),
              ],
              const SizedBox(height: 14),
              AppTextField(
                label: 'Reason'.tr,
                controller: _reason,
                required: true,
                maxLines: 3,
                hintText: 'For example: family function, fever'.tr,
                errorText: _tried && _reason.text.trim().isEmpty ? 'Write the reason'.tr : null,
                onChanged: (_) {
                  if (_tried) setState(() {});
                },
              ),
              const SizedBox(height: 12),
              _documentRow(),
            ],
          ),
          const SizedBox(height: 14),
          _previewCard(),
        ],
      ),
    );
  }

  Widget _documentRow() {
    final needed = _preview?.docRequired == true;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: needed && _doc == null ? AppColors.accentOrangeLight : AppColors.bgLight,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: needed && _doc == null ? const Color(0xFFFED7AA) : AppColors.border),
      ),
      child: Row(children: [
        Icon(_doc == null ? Icons.attach_file : (_doc!.isPdf ? Icons.picture_as_pdf_outlined : Icons.image_outlined),
            color: AppColors.textSecondary),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            _doc?.fileName ?? (needed ? 'Document needed (doctor note or similar)'.tr : 'Document (optional)'.tr),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: _doc == null ? AppColors.textSecondary : AppColors.textPrimary),
          ),
        ),
        if (_doc != null)
          IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () => setState(() => _doc = null))
        else
          TextButton(onPressed: _pickDocument, child: Text('Attach'.tr)),
      ]),
    );
  }

  Widget _previewCard() {
    if (_from == null || _typeId == null) {
      return AppInfoNote('Choose the leave type and dates to see how many days it takes'.tr);
    }
    if (_previewing && _preview == null) {
      return const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator()));
    }
    if (_previewError != null) {
      return AppInfoNote(_previewError!, icon: Icons.error_outline, color: AppColors.error);
    }
    final p = _preview;
    if (p == null) return const SizedBox.shrink();
    final lang = Get.locale?.languageCode;
    final unlimited = _type?.unlimited ?? false;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          _figure('Days'.tr, daysText(p.days), AppColors.textPrimary),
          _figure('Paid'.tr, daysText(p.paidDays), AppColors.success),
          _figure('Unpaid'.tr, daysText(p.unpaidDays), p.unpaidDays > 0 ? AppColors.error : AppColors.textSecondary),
        ]),
        if (!unlimited && p.availableBefore != null) ...[
          const Divider(height: 22),
          Row(children: [
            Expanded(
              child: Text('Balance now @before, after this @after'
                  .trParams({'before': daysText(p.availableBefore), 'after': daysText(p.availableAfter)})),
            ),
          ]),
        ],
        if (p.skippedOffDays.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            'Not counted (holiday or week off): @dates'
                .trParams({'dates': p.skippedOffDays.map((d) => DateFormat('d MMM', lang).format(d)).join(', ')}),
            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
        ],
        for (final w in p.warnings) ...[
          const SizedBox(height: 8),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.warning_amber_rounded, size: 16, color: AppColors.accentOrange),
            const SizedBox(width: 6),
            Expanded(child: Text(w, style: const TextStyle(fontSize: 12, color: AppColors.accentOrange))),
          ]),
        ],
      ]),
    );
  }

  Widget _figure(String label, String value, Color color) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
          Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: color)),
        ]),
      );
}
