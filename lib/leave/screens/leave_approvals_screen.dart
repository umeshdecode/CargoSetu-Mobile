import 'package:cargo_setu/attendance/models/attendance_models.dart' show hexColor;
import 'package:cargo_setu/attendance/widgets/attendance_widgets.dart' show AttendanceEmpty, AttendanceCard;
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../models/leave_models.dart';
import '../services/leave_service.dart';
import '../widgets/leave_widgets.dart';
import 'leave_request_sheet.dart';

/// Manager's inbox: leave requests (and cancels of started leave) and comp off requests.
class LeaveApprovalsScreen extends StatefulWidget {
  final LeaveService? service;
  const LeaveApprovalsScreen({super.key, this.service});

  @override
  State<LeaveApprovalsScreen> createState() => _LeaveApprovalsScreenState();
}

class _LeaveApprovalsScreenState extends State<LeaveApprovalsScreen> {
  late final LeaveService _api = widget.service ?? LeaveService();
  List<LeaveRequestItem> _leave = const [];
  List<CompOffRequestItem> _compOff = const [];
  int _leaveWaiting = 0;
  int _compOffWaiting = 0;
  bool _openOnly = true;
  bool _loading = true;
  String? _error;
  final Set<int> _busy = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final status = _openOnly ? 'OPEN' : null;
      final (leave, lw) = await _api.requests(mine: false, status: status);
      final (co, cw) = await _api.compOffRequests(status: status);
      if (mounted) {
        setState(() {
          _leave = leave;
          _compOff = co;
          _leaveWaiting = lw;
          _compOffWaiting = cw;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = LeaveService.messageOf(e, fallback: 'Could not load requests'.tr));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openLeave(LeaveRequestItem r) async {
    final changed = await showLeaveRequestSheet(context, api: _api, requestId: r.requestId);
    if (changed == true && mounted) _load();
  }

  Future<void> _decideLeave(LeaveRequestItem r, bool approve) async {
    final note = await askLeaveNote(context,
        title: approve ? 'Approve leave?'.tr : 'Reject leave?'.tr,
        action: approve ? 'Approve'.tr : 'Reject'.tr,
        color: approve ? AppColors.success : AppColors.error,
        required: !approve,
        hint: approve ? null : 'Write why it is rejected'.tr);
    if (note == null) return;
    setState(() => _busy.add(r.requestId));
    try {
      if (approve) {
        await _api.approve(r.requestId, note: note.isEmpty ? null : note);
        AppSnackbar.success('Leave approved'.tr);
      } else {
        await _api.reject(r.requestId, note: note);
        AppSnackbar.success('Leave rejected'.tr);
      }
      await _load();
    } catch (e) {
      AppSnackbar.error(LeaveService.messageOf(e));
    } finally {
      if (mounted) setState(() => _busy.remove(r.requestId));
    }
  }

  Future<void> _decideCompOff(CompOffRequestItem r, bool approve) async {
    final note = await askLeaveNote(context,
        title: approve ? 'Approve comp off?'.tr : 'Reject comp off?'.tr,
        action: approve ? 'Approve'.tr : 'Reject'.tr,
        color: approve ? AppColors.success : AppColors.error,
        required: !approve,
        hint: approve ? null : 'Write why it is rejected'.tr);
    if (note == null) return;
    setState(() => _busy.add(-r.requestId));
    try {
      if (approve) {
        await _api.approveCompOff(r.requestId, note: note.isEmpty ? null : note);
        AppSnackbar.success('Comp off approved'.tr);
      } else {
        await _api.rejectCompOff(r.requestId, note: note);
        AppSnackbar.success('Comp off rejected'.tr);
      }
      await _load();
    } catch (e) {
      AppSnackbar.error(LeaveService.messageOf(e));
    } finally {
      if (mounted) setState(() => _busy.remove(-r.requestId));
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: AppColors.bgLight,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          foregroundColor: AppColors.textPrimary,
          title: Text('Approve leave'.tr, style: const TextStyle(fontWeight: FontWeight.w700)),
          bottom: TabBar(
            labelColor: AppColors.primaryBlue,
            unselectedLabelColor: AppColors.textSecondary,
            indicatorColor: AppColors.primaryBlue,
            tabs: [
              Tab(text: _leaveWaiting > 0 ? 'Leave (@n)'.trParams({'n': '$_leaveWaiting'}) : 'Leave'.tr),
              Tab(text: _compOffWaiting > 0 ? 'Comp off (@n)'.trParams({'n': '$_compOffWaiting'}) : 'Comp off'.tr),
            ],
          ),
        ),
        body: TabBarView(children: [_list(true), _list(false)]),
      ),
    );
  }

  Widget _filters() => Wrap(spacing: 8, children: [
        ChoiceChip(
          label: Text('Waiting'.tr),
          selected: _openOnly,
          onSelected: (_) {
            setState(() => _openOnly = true);
            _load();
          },
        ),
        ChoiceChip(
          label: Text('All'.tr),
          selected: !_openOnly,
          onSelected: (_) {
            setState(() => _openOnly = false);
            _load();
          },
        ),
      ]);

  Widget _list(bool leave) {
    final empty = leave ? _leave.isEmpty : _compOff.isEmpty;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          _filters(),
          const SizedBox(height: 10),
          if (_loading && empty)
            const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
          else if (_error != null)
            AttendanceEmpty(icon: Icons.cloud_off_outlined, text: _error!, onRetry: _load)
          else if (empty)
            AttendanceEmpty(icon: Icons.inbox_outlined, text: 'Nothing to approve'.tr)
          else if (leave)
            for (final r in _leave) ...[_leaveCard(r), const SizedBox(height: 10)]
          else
            for (final r in _compOff) ...[_compOffCard(r), const SizedBox(height: 10)],
        ],
      ),
    );
  }

  Widget _leaveCard(LeaveRequestItem r) {
    final busy = _busy.contains(r.requestId);
    return LeaveRequestCard(
      r,
      showName: true,
      onTap: () => _openLeave(r),
      footer: r.pending
          ? Row(children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: busy ? null : () => _decideLeave(r, false),
                  style: OutlinedButton.styleFrom(foregroundColor: AppColors.error),
                  child: Text('Reject'.tr),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  onPressed: busy ? null : () => _decideLeave(r, true),
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.success, foregroundColor: Colors.white),
                  child: Text('Approve'.tr),
                ),
              ),
            ])
          : r.cancelWaiting
              ? Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () => _openLeave(r),
                    icon: const Icon(Icons.event_busy_outlined),
                    label: Text('Decide the cancel'.tr),
                  ),
                )
              : null,
    );
  }

  Widget _compOffCard(CompOffRequestItem r) {
    final busy = _busy.contains(-r.requestId);
    final lang = Get.locale?.languageCode;
    return AttendanceCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(r.staffName ?? '-', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              Text(
                'Worked on @date'.trParams({
                  'date': r.workDate == null ? '-' : DateFormat('EEE, d MMM yyyy', lang).format(r.workDate!),
                }),
                style: const TextStyle(color: AppColors.textSecondary),
              ),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(r.statusLabel, style: TextStyle(color: hexColor(r.statusColor), fontWeight: FontWeight.w700, fontSize: 12)),
            const SizedBox(height: 4),
            Text(daysLabel(r.days), style: const TextStyle(fontWeight: FontWeight.w700)),
          ]),
        ]),
        if (r.reason != null) ...[
          const SizedBox(height: 6),
          Text(r.reason!, style: const TextStyle(color: AppColors.textSecondary)),
        ],
        if (r.decisionNote != null) ...[
          const SizedBox(height: 4),
          Text('Note: @note'.trParams({'note': r.decisionNote!}), style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        ],
        if (r.pending) ...[
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: OutlinedButton(
                onPressed: busy ? null : () => _decideCompOff(r, false),
                style: OutlinedButton.styleFrom(foregroundColor: AppColors.error),
                child: Text('Reject'.tr),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ElevatedButton(
                onPressed: busy ? null : () => _decideCompOff(r, true),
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
