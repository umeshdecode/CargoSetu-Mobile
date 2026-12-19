import 'dart:io';

import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/util/open_file.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../models/leave_models.dart';
import '../services/leave_service.dart';
import '../widgets/leave_widgets.dart';

/// One leave request: dates with paid / unpaid, reason, decision, the document, and the actions
/// the viewer may take (cancel, approve / reject, agree to a cancel). Returns true when changed.
Future<bool?> showLeaveRequestSheet(BuildContext context, {required LeaveService api, required int requestId}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => _RequestSheet(api: api, requestId: requestId),
  );
}

class _RequestSheet extends StatefulWidget {
  final LeaveService api;
  final int requestId;
  const _RequestSheet({required this.api, required this.requestId});

  @override
  State<_RequestSheet> createState() => _RequestSheetState();
}

class _RequestSheetState extends State<_RequestSheet> {
  LeaveRequestItem? _r;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await widget.api.request(widget.requestId);
      if (mounted) setState(() => _r = r);
    } catch (e) {
      if (mounted) setState(() => _error = LeaveService.messageOf(e));
    }
  }

  Future<void> _run(Future<LeaveRequestItem> Function() call, String done) async {
    setState(() => _busy = true);
    try {
      await call();
      AppSnackbar.success(done);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      AppSnackbar.error(LeaveService.messageOf(e));
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancel() async {
    final r = _r!;
    String? reason;
    if (r.cancelNeedsApproval) {
      reason = await askLeaveNote(context,
          title: 'Cancel leave that has started?'.tr,
          action: 'Ask to cancel'.tr,
          color: AppColors.error,
          required: true,
          hint: 'Write why you want to cancel'.tr);
      if (reason == null) return;
    } else {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Cancel this leave?'.tr),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('No'.tr)),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: Text('Yes, cancel'.tr)),
          ],
        ),
      );
      if (ok != true) return;
    }
    await _run(() => widget.api.cancel(r.requestId, reason: reason),
        r.cancelNeedsApproval ? 'Cancel sent for approval'.tr : 'Leave cancelled'.tr);
  }

  Future<void> _decide(bool approve) async {
    final r = _r!;
    if (r.cancelWaiting) {
      final note = await askLeaveNote(context,
          title: approve ? 'Agree to cancel this leave?'.tr : 'Keep this leave approved?'.tr,
          action: approve ? 'Agree'.tr : 'Keep leave'.tr,
          color: approve ? AppColors.success : AppColors.error);
      if (note == null) return;
      await _run(
          () => approve
              ? widget.api.approveCancel(r.requestId, note: note.isEmpty ? null : note)
              : widget.api.rejectCancel(r.requestId, note: note.isEmpty ? null : note),
          approve ? 'Leave cancelled'.tr : 'Leave stays approved'.tr);
      return;
    }
    final note = await askLeaveNote(context,
        title: approve ? 'Approve leave?'.tr : 'Reject leave?'.tr,
        action: approve ? 'Approve'.tr : 'Reject'.tr,
        color: approve ? AppColors.success : AppColors.error,
        required: !approve,
        hint: approve ? null : 'Write why it is rejected'.tr);
    if (note == null) return;
    await _run(
        () => approve
            ? widget.api.approve(r.requestId, note: note.isEmpty ? null : note)
            : widget.api.reject(r.requestId, note: note),
        approve ? 'Leave approved'.tr : 'Leave rejected'.tr);
  }

  Future<void> _openDocument() async {
    try {
      final bytes = await widget.api.document(widget.requestId);
      final pdf = bytes.length > 4 && bytes[0] == 0x25 && bytes[1] == 0x50 && bytes[2] == 0x44 && bytes[3] == 0x46;
      final dir = Directory('${Directory.systemTemp.path}/leave-docs');
      if (!await dir.exists()) await dir.create(recursive: true);
      final file = File('${dir.path}/leave_${widget.requestId}.${pdf ? 'pdf' : 'jpg'}');
      await file.writeAsBytes(bytes);
      final res = await openSavedFile(file.path, mime: pdf ? 'application/pdf' : 'image/jpeg');
      if (res != OpenFileResult.opened) AppSnackbar.error(openFileProblem(res, file.path));
    } catch (e) {
      AppSnackbar.error(LeaveService.messageOf(e, fallback: 'Could not open the document'.tr));
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = _r;
    final lang = Get.locale?.languageCode;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.88),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: r == null
              ? Padding(
                  padding: const EdgeInsets.all(30),
                  child: Center(child: _error != null ? Text(_error!) : const CircularProgressIndicator()),
                )
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Center(
                    child: Container(
                        width: 40, height: 4, decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(2))),
                  ),
                  const SizedBox(height: 14),
                  if (r.staffName != null)
                    Text(r.staffName!, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                  Row(children: [
                    Expanded(child: Text(r.typeName, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
                    LeaveStatusText(r.statusLabel, r.statusColor),
                  ]),
                  const SizedBox(height: 4),
                  Text(r.half ? '${dateRangeText(r.fromDate, null)} · ${r.dayPartLabel ?? ''}' : dateRangeText(r.fromDate, r.toDate)),
                  const SizedBox(height: 12),
                  Row(children: [
                    _figure('Days'.tr, daysText(r.days), AppColors.textPrimary),
                    _figure('Paid'.tr, daysText(r.paidDays), AppColors.success),
                    _figure('Unpaid'.tr, daysText(r.unpaidDays), r.unpaidDays > 0 ? AppColors.error : AppColors.textSecondary),
                  ]),
                  if (r.dates.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(spacing: 6, runSpacing: 6, children: [
                      for (final d in r.dates)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: d.paid > 0 ? const Color(0xFFDCFCE7) : const Color(0xFFFEE2E2),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${DateFormat('d MMM', lang).format(d.date)}${d.fraction < 1 ? ' ½' : ''}${d.paid < d.fraction ? ' · ${'unpaid'.tr}' : ''}',
                            style: TextStyle(fontSize: 12, color: d.paid > 0 ? AppColors.success : AppColors.error),
                          ),
                        ),
                    ]),
                  ],
                  if (r.balanceNow != null && r.canDecide && r.pending) ...[
                    const SizedBox(height: 10),
                    Text('Their @type balance now: @n'.trParams({'type': r.typeName, 'n': daysText(r.balanceNow!.available ?? 0)}),
                        style: const TextStyle(color: AppColors.textSecondary)),
                  ],
                  if (r.reason != null) ...[
                    const SizedBox(height: 12),
                    Text('Reason'.tr, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                    Text(r.reason!),
                  ],
                  if (r.cancelReason != null) ...[
                    const SizedBox(height: 10),
                    Text('Why cancel: @reason'.trParams({'reason': r.cancelReason!}), style: const TextStyle(color: AppColors.accentOrange)),
                  ],
                  if (r.decisionNote != null || r.decidedBy != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      [if (r.decidedBy != null) 'By @name'.trParams({'name': r.decidedBy!}), if (r.decisionNote != null) r.decisionNote!]
                          .join(': '),
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                  ],
                  if (r.hasDocument) ...[
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _openDocument,
                      icon: const Icon(Icons.description_outlined),
                      label: Text('View document'.tr),
                    ),
                  ],
                  const SizedBox(height: 18),
                  if (r.canDecide)
                    Row(children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _busy ? null : () => _decide(false),
                          style: OutlinedButton.styleFrom(foregroundColor: AppColors.error),
                          child: Text(r.cancelWaiting ? 'Keep leave'.tr : 'Reject'.tr),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: _busy ? null : () => _decide(true),
                          style: ElevatedButton.styleFrom(backgroundColor: AppColors.success, foregroundColor: Colors.white),
                          child: Text(r.cancelWaiting ? 'Agree to cancel'.tr : 'Approve'.tr),
                        ),
                      ),
                    ])
                  else if (r.canCancel)
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _busy ? null : _cancel,
                        style: OutlinedButton.styleFrom(foregroundColor: AppColors.error),
                        icon: const Icon(Icons.event_busy_outlined),
                        label: Text(r.cancelNeedsApproval ? 'Ask to cancel'.tr : 'Cancel leave'.tr),
                      ),
                    ),
                ]),
        ),
      ),
    );
  }

  Widget _figure(String label, String value, Color color) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
          Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: color)),
        ]),
      );
}
