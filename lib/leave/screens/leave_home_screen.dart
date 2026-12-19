import 'package:cargo_setu/attendance/widgets/attendance_widgets.dart' show AttendanceEmpty;
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../models/leave_models.dart';
import '../services/leave_service.dart';
import '../widgets/leave_widgets.dart';
import 'apply_leave_screen.dart';
import 'balance_history_sheet.dart';
import 'comp_off_screen.dart';
import 'leave_approvals_screen.dart';
import 'leave_calendar_screen.dart';
import 'leave_request_sheet.dart';
import 'leave_settings_screen.dart';

/// My leave: balances, apply, my requests, comp off; and approvals / calendar / settings for managers.
class LeaveHomeScreen extends StatefulWidget {
  /// Tests pass a fake; the app uses the real API.
  final LeaveService? service;
  const LeaveHomeScreen({super.key, this.service});

  @override
  State<LeaveHomeScreen> createState() => _LeaveHomeScreenState();
}

class _LeaveHomeScreenState extends State<LeaveHomeScreen> {
  late final LeaveService _api = widget.service ?? LeaveService();
  LeaveHome? _home;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _home == null;
      _error = null;
    });
    try {
      final h = await _api.me();
      if (mounted) setState(() => _home = h);
    } catch (e) {
      if (mounted) setState(() => _error = LeaveService.messageOf(e, fallback: 'Could not load leave'.tr));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _open(Widget page) async {
    await Get.to(() => page);
    if (mounted) _load();
  }

  Future<void> _apply({int? typeId}) async {
    final h = _home;
    if (h == null) return;
    final ok = await Get.to<bool>(() => ApplyLeaveScreen(balances: h.balances, service: widget.service, initialTypeId: typeId));
    if (ok == true && mounted) _load();
  }

  Future<void> _openRequest(LeaveRequestItem r) async {
    final changed = await showLeaveRequestSheet(context, api: _api, requestId: r.requestId);
    if (changed == true && mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final h = _home;
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: AppColors.textPrimary,
        title: Text('Leave'.tr, style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
      floatingActionButton: h == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _apply(),
              icon: const Icon(Icons.add),
              label: Text('Apply leave'.tr),
            ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                children: [
                  if (_error != null && h == null)
                    AttendanceEmpty(icon: Icons.cloud_off_outlined, text: _error!, onRetry: _load)
                  else if (h != null) ...[
                    _sectionLabel('MY BALANCE @year'.trParams({'year': '${h.year}'})),
                    _balances(h),
                    const SizedBox(height: 14),
                    _tile(Icons.event_repeat_outlined, 'Comp off'.tr, 'Worked on a holiday or week off? Ask for a day off'.tr,
                        () => _open(CompOffScreen(service: widget.service))),
                    if (h.canApprove || h.canRead || h.canConfig) ...[
                      const SizedBox(height: 8),
                      _sectionLabel('MY TEAM'.tr),
                      if (h.canApprove)
                        _tile(Icons.fact_check_outlined, 'Approve leave'.tr, 'Leave, comp off and cancel requests'.tr,
                            () => _open(LeaveApprovalsScreen(service: widget.service))),
                      if (h.canRead)
                        _tile(Icons.calendar_view_month_outlined, 'Team leave calendar'.tr, 'Who is on leave this month'.tr,
                            () => _open(LeaveCalendarScreen(service: widget.service))),
                      if (h.canConfig)
                        _tile(Icons.tune_outlined, 'Leave settings'.tr, 'Leave types, rules and balance changes'.tr,
                            () => _open(LeaveSettingsScreen(service: widget.service))),
                    ],
                    const SizedBox(height: 8),
                    _sectionLabel('MY REQUESTS'.tr),
                    if (h.requests.isEmpty)
                      AttendanceEmpty(icon: Icons.beach_access_outlined, text: 'No leave requests yet'.tr)
                    else
                      for (final r in h.requests) ...[
                        LeaveRequestCard(r, onTap: () => _openRequest(r)),
                        const SizedBox(height: 10),
                      ],
                  ],
                ],
              ),
      ),
    );
  }

  Widget _balances(LeaveHome h) {
    if (h.balances.isEmpty) {
      return AttendanceEmpty(icon: Icons.beach_access_outlined, text: 'No leave types are set up yet'.tr);
    }
    return LayoutBuilder(builder: (context, c) {
      final perRow = c.maxWidth > 520 ? 4 : 3;
      final w = (c.maxWidth - (perRow - 1) * 10) / perRow;
      return Wrap(spacing: 10, runSpacing: 10, children: [
        for (final b in h.balances)
          SizedBox(
            width: w,
            child: BalanceCard(
              b,
              onTap: () => showBalanceHistorySheet(context, api: _api, balance: b, onApply: () => _apply(typeId: b.leaveTypeId)),
            ),
          ),
      ]);
    });
  }

  Widget _sectionLabel(String text) => Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 8),
        child: Text(text,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: AppColors.textSecondary)),
      );

  Widget _tile(IconData icon, String title, String subtitle, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.border)),
            child: Row(children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: AppColors.primaryBlueLight, borderRadius: BorderRadius.circular(12)),
                child: Icon(icon, color: AppColors.primaryBlue),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                ]),
              ),
              const Icon(Icons.chevron_right, color: AppColors.textHint),
            ]),
          ),
        ),
      ),
    );
  }
}
