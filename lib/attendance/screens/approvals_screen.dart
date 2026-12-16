import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../models/attendance_models.dart';
import '../services/attendance_service.dart';
import '../widgets/attendance_widgets.dart';
import 'correction_sheet.dart';

/// Correction requests. [mine] = the user's own (ask, cancel); otherwise the team's, to approve.
class ApprovalsScreen extends StatefulWidget {
  final bool mine;
  final AttendanceService? service;
  const ApprovalsScreen({super.key, required this.mine, this.service});

  @override
  State<ApprovalsScreen> createState() => _ApprovalsScreenState();
}

class _ApprovalsScreenState extends State<ApprovalsScreen> {
  late final AttendanceService _api = widget.service ?? AttendanceService();
  List<CorrectionRequest> _rows = const [];
  bool _pendingOnly = true;
  bool _loading = true;
  String? _error;
  final Set<int> _busy = {};

  @override
  void initState() {
    super.initState();
    _pendingOnly = !widget.mine;
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final (rows, _) = await _api.requests(mine: widget.mine, status: _pendingOnly ? 'PENDING' : null);
      if (mounted) setState(() => _rows = rows);
    } catch (e) {
      if (mounted) setState(() => _error = AttendanceService.messageOf(e, fallback: 'Could not load requests'.tr));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _decide(CorrectionRequest r, bool approve) async {
    final note = await _askNote(approve);
    if (note == null) return;
    setState(() => _busy.add(r.requestId!));
    try {
      if (approve) {
        await _api.approve(r.requestId!, note: note.isEmpty ? null : note);
        AppSnackbar.success('Correction approved'.tr);
      } else {
        await _api.reject(r.requestId!, note: note.isEmpty ? null : note);
        AppSnackbar.success('Correction rejected'.tr);
      }
      await _load();
    } catch (e) {
      AppSnackbar.error(AttendanceService.messageOf(e));
    } finally {
      if (mounted) setState(() => _busy.remove(r.requestId));
    }
  }

  Future<String?> _askNote(bool approve) {
    final c = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(approve ? 'Approve correction?'.tr : 'Reject correction?'.tr),
        content: TextField(
          controller: c,
          maxLines: 2,
          decoration: InputDecoration(hintText: 'Note (optional)'.tr, border: const OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text('Cancel'.tr)),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, c.text.trim()),
            style: ElevatedButton.styleFrom(
              backgroundColor: approve ? AppColors.success : AppColors.error,
              foregroundColor: Colors.white,
            ),
            child: Text(approve ? 'Approve'.tr : 'Reject'.tr),
          ),
        ],
      ),
    ).whenComplete(() => Future.delayed(const Duration(milliseconds: 300), c.dispose));
  }

  Future<void> _cancel(CorrectionRequest r) async {
    setState(() => _busy.add(r.requestId!));
    try {
      await _api.cancel(r.requestId!);
      AppSnackbar.success('Request cancelled'.tr);
      await _load();
    } catch (e) {
      AppSnackbar.error(AttendanceService.messageOf(e));
    } finally {
      if (mounted) setState(() => _busy.remove(r.requestId));
    }
  }

  Future<void> _newRequest() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: now.subtract(const Duration(days: 31)),
      lastDate: now,
    );
    if (date == null || !mounted) return;
    final ok = await showCorrectionSheet(context, api: _api, date: date);
    if (ok == true) {
      AppSnackbar.success('Correction sent for approval'.tr);
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: AppColors.textPrimary,
        title: Text(widget.mine ? 'My corrections'.tr : 'Approve corrections'.tr,
            style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
      floatingActionButton: widget.mine
          ? FloatingActionButton.extended(
              onPressed: _newRequest,
              icon: const Icon(Icons.add),
              label: Text('Ask for correction'.tr),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
          children: [
            Wrap(spacing: 8, children: [
              ChoiceChip(
                label: Text('Waiting'.tr),
                selected: _pendingOnly,
                onSelected: (_) {
                  setState(() => _pendingOnly = true);
                  _load();
                },
              ),
              ChoiceChip(
                label: Text('All'.tr),
                selected: !_pendingOnly,
                onSelected: (_) {
                  setState(() => _pendingOnly = false);
                  _load();
                },
              ),
            ]),
            const SizedBox(height: 10),
            if (_loading && _rows.isEmpty)
              const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              AttendanceEmpty(icon: Icons.cloud_off_outlined, text: _error!, onRetry: _load)
            else if (_rows.isEmpty)
              AttendanceEmpty(
                icon: Icons.inbox_outlined,
                text: widget.mine ? 'No correction requests'.tr : 'Nothing to approve'.tr,
              )
            else
              for (final r in _rows) ...[_card(r), const SizedBox(height: 10)],
          ],
        ),
      ),
    );
  }

  Widget _card(CorrectionRequest r) {
    final busy = _busy.contains(r.requestId);
    return AttendanceCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (!widget.mine)
                Text(r.staffName ?? '-', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              Text(
                r.workDate == null ? '-' : DateFormat('EEE, d MMM yyyy', Get.locale?.languageCode).format(r.workDate!),
                style: TextStyle(
                  fontWeight: widget.mine ? FontWeight.w700 : FontWeight.w500,
                  color: widget.mine ? AppColors.textPrimary : AppColors.textSecondary,
                ),
              ),
            ]),
          ),
          Text(r.statusLabel, style: TextStyle(color: hexColor(r.color), fontWeight: FontWeight.w700, fontSize: 12)),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          const Icon(Icons.schedule, size: 16, color: AppColors.textSecondary),
          const SizedBox(width: 6),
          Text(r.times, style: const TextStyle(fontWeight: FontWeight.w600)),
        ]),
        const SizedBox(height: 4),
        Text(r.reason, style: const TextStyle(color: AppColors.textSecondary)),
        if (r.decisionNote != null) ...[
          const SizedBox(height: 4),
          Text('Note: @note'.trParams({'note': r.decisionNote!}), style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        ],
        if (r.pending) ...[
          const SizedBox(height: 10),
          if (widget.mine)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(onPressed: busy ? null : () => _cancel(r), child: Text('Cancel request'.tr)),
            )
          else
            Row(children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: busy ? null : () => _decide(r, false),
                  style: OutlinedButton.styleFrom(foregroundColor: AppColors.error),
                  child: Text('Reject'.tr),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  onPressed: busy ? null : () => _decide(r, true),
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.success, foregroundColor: Colors.white),
                  child: Text('Approve'.tr),
                ),
              ),
            ]),
        ],
      ]),
    );
  }
}
