import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/widgets/app_form.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../models/attendance_models.dart';
import '../services/attendance_service.dart';
import '../services/punch_location.dart';
import '../widgets/attendance_widgets.dart';

/// Supervisor marks crew whose phone is off (or who have no phone with them today).
/// People who punched from the app that day are not changed.
class MarkAttendanceScreen extends StatefulWidget {
  final AttendanceService? service;
  final DateTime? date;
  final BoardInfo? board;
  const MarkAttendanceScreen({super.key, this.service, this.date, this.board});

  @override
  State<MarkAttendanceScreen> createState() => _MarkAttendanceScreenState();
}

class _MarkAttendanceScreenState extends State<MarkAttendanceScreen> {
  late final AttendanceService _api = widget.service ?? AttendanceService();
  final OptionController _options = OptionController.to;
  late DateTime _date = widget.date ?? DateTime.now();
  BoardInfo? _board;
  String? _status;
  final Set<int> _chosen = {};
  final _note = TextEditingController();
  bool _loading = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _board = widget.board;
    _options.load(OptionLists.attendance);
    if (_board == null) _load();
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final b = await _api.board(date: _date);
      if (mounted) {
        setState(() {
          _board = b;
          _chosen.clear();
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = AttendanceService.messageOf(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Punched from the app that day: the server keeps their punches.
  bool _selfPunched(BoardRow r) => r.firstIn != null && !r.manual;

  List<OptionItem> get _markable =>
      _options.list(OptionLists.attendanceStatus).where((o) => o.metaBool('markable')).toList();

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: now.subtract(const Duration(days: 31)),
      lastDate: now,
    );
    if (d != null) {
      setState(() => _date = d);
      _load();
    }
  }

  Future<void> _save() async {
    if (_status == null) {
      AppSnackbar.error('Choose present, half day, absent or on duty'.tr);
      return;
    }
    if (_chosen.isEmpty) {
      AppSnackbar.error('Choose the staff to mark'.tr);
      return;
    }
    setState(() => _saving = true);
    try {
      PunchPlace? place;
      try {
        place = await PunchLocation.current(withAddress: false);
      } catch (_) {
        place = null; // marking works without the supervisor's location
      }
      final res = await _api.mark(
        date: _date,
        status: _status!,
        staffIds: _chosen.toList(),
        note: _note.text,
        latitude: place?.latitude,
        longitude: place?.longitude,
      );
      if (!mounted) return;
      if (res.marked > 0) AppSnackbar.success('Marked @n staff'.trParams({'n': '${res.marked}'}));
      if (res.skipped.isNotEmpty) {
        await showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text('Not marked'.tr),
            content: Text(res.skipped.join('\n')),
            actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text('OK'.tr))],
          ),
        );
      }
      if (mounted && res.marked > 0) Navigator.of(context).pop(true);
    } catch (e) {
      AppSnackbar.error(AttendanceService.messageOf(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = _board?.staff ?? const <BoardRow>[];
    final selectable = rows.where((r) => !_selfPunched(r) && r.staff.staffId != null).toList();
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: AppColors.textPrimary,
        title: Text('Mark crew attendance'.tr, style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: SizedBox(
            height: 50,
            child: ElevatedButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(_chosen.isEmpty ? 'Mark attendance'.tr : 'Mark @n staff'.trParams({'n': '${_chosen.length}'})),
            ),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          AppTapField(label: 'Date'.tr, value: shortDate(_date), icon: Icons.event, onTap: _pickDate, required: true),
          const SizedBox(height: 12),
          Text('Mark as'.tr, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Obx(() {
            final items = _markable;
            if (items.isEmpty) return const LinearProgressIndicator();
            return Wrap(spacing: 8, runSpacing: 8, children: [
              for (final o in items)
                ChoiceChip(
                  label: Text(o.label),
                  selected: _status == o.code,
                  selectedColor: hexColor(o.metaString('color')).withValues(alpha: 0.2),
                  onSelected: (_) => setState(() => _status = o.code),
                ),
            ]);
          }),
          const SizedBox(height: 12),
          AppTextField(label: 'Note'.tr, controller: _note, optional: true, hintText: 'For example: phone switched off'.tr),
          const SizedBox(height: 12),
          AppInfoNote('Staff who punched from the app that day are not changed.'.tr),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: Text('Staff'.tr, style: const TextStyle(fontWeight: FontWeight.w700))),
            if (selectable.isNotEmpty)
              TextButton(
                onPressed: () => setState(() {
                  if (_chosen.length == selectable.length) {
                    _chosen.clear();
                  } else {
                    _chosen
                      ..clear()
                      ..addAll(selectable.map((r) => r.staff.staffId!));
                  }
                }),
                child: Text(_chosen.length == selectable.length ? 'Clear'.tr : 'Select all'.tr),
              ),
          ]),
          if (_loading)
            const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator()))
          else if (_error != null)
            AttendanceEmpty(icon: Icons.cloud_off_outlined, text: _error!, onRetry: _load)
          else if (rows.isEmpty)
            AttendanceEmpty(icon: Icons.groups_2_outlined, text: 'No staff to show'.tr)
          else
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: Material(
                type: MaterialType.transparency,
                child: Column(children: [
                  for (final r in rows)
                    CheckboxListTile(
                      value: r.staff.staffId != null && _chosen.contains(r.staff.staffId),
                      onChanged: _selfPunched(r) || r.staff.staffId == null
                          ? null
                          : (v) => setState(() => v == true ? _chosen.add(r.staff.staffId!) : _chosen.remove(r.staff.staffId)),
                      title: Text(r.staff.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(
                        _selfPunched(r) ? 'Punched from the app'.tr : (r.staff.designation ?? r.staff.employeeCode ?? ''),
                        style: const TextStyle(fontSize: 12),
                      ),
                      secondary: StatusPill(r.status, dense: true),
                      controlAffinity: ListTileControlAffinity.leading,
                    ),
                ]),
              ),
            ),
        ],
      ),
    );
  }
}
