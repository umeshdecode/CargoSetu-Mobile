import 'package:cargo_setu/attendance/models/attendance_models.dart' show hexColor, minutesText;
import 'package:cargo_setu/attendance/widgets/attendance_widgets.dart' show AttendanceEmpty, AttendanceCard;
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/widgets/app_form.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../models/leave_models.dart';
import '../services/leave_service.dart';
import '../widgets/leave_widgets.dart';

/// Comp off: holidays and week offs the person worked (ask for each), and their requests.
class CompOffScreen extends StatefulWidget {
  final LeaveService? service;
  const CompOffScreen({super.key, this.service});

  @override
  State<CompOffScreen> createState() => _CompOffScreenState();
}

class _CompOffScreenState extends State<CompOffScreen> {
  late final LeaveService _api = widget.service ?? LeaveService();
  CompOffMine? _data;
  bool _loading = true;
  String? _error;
  final Set<String> _busy = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _data == null;
      _error = null;
    });
    try {
      final d = await _api.compOffMine();
      if (mounted) setState(() => _data = d);
    } catch (e) {
      if (mounted) setState(() => _error = LeaveService.messageOf(e, fallback: 'Could not load comp off'.tr));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _ask(CompOffDay d) async {
    final reason = await askLeaveNote(context,
        title: 'Ask comp off for @date?'.trParams({'date': DateFormat('d MMM', Get.locale?.languageCode).format(d.workDate)}),
        action: 'Send'.tr,
        color: AppColors.primaryBlue,
        hint: 'What work was done (optional)'.tr);
    if (reason == null) return;
    final key = d.workDate.toIso8601String();
    setState(() => _busy.add(key));
    try {
      await _api.askCompOff(d.workDate, reason: reason.isEmpty ? null : reason);
      AppSnackbar.success('Comp off sent for approval'.tr);
      await _load();
    } catch (e) {
      AppSnackbar.error(LeaveService.messageOf(e));
    } finally {
      if (mounted) setState(() => _busy.remove(key));
    }
  }

  Future<void> _cancel(CompOffRequestItem r) async {
    setState(() => _busy.add('r${r.requestId}'));
    try {
      await _api.cancelCompOff(r.requestId);
      AppSnackbar.success('Request cancelled'.tr);
      await _load();
    } catch (e) {
      AppSnackbar.error(LeaveService.messageOf(e));
    } finally {
      if (mounted) setState(() => _busy.remove('r${r.requestId}'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    final lang = Get.locale?.languageCode;
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: AppColors.textPrimary,
        title: Text('Comp off'.tr, style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                children: [
                  if (_error != null && d == null)
                    AttendanceEmpty(icon: Icons.cloud_off_outlined, text: _error!, onRetry: _load)
                  else if (d != null && !d.enabled)
                    AttendanceEmpty(icon: Icons.event_busy_outlined, text: 'Comp off is switched off for your company'.tr)
                  else if (d != null) ...[
                    AppInfoNote('Worked on a holiday or week off? Ask for a comp off. Once approved it can be used within @n days.'
                        .trParams({'n': '${d.validityDays ?? 60}'})),
                    const SizedBox(height: 14),
                    AttendanceCard(
                      title: 'Days you can ask for'.tr,
                      child: d.eligible.isEmpty
                          ? Text('No holiday or week off worked recently'.tr, style: const TextStyle(color: AppColors.textSecondary))
                          : Column(children: [
                              for (final e in d.eligible)
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 6),
                                  child: Row(children: [
                                    const Icon(Icons.work_history_outlined, color: AppColors.primaryBlue),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                        Text(DateFormat('EEE, d MMM yyyy', lang).format(e.workDate),
                                            style: const TextStyle(fontWeight: FontWeight.w700)),
                                        Text(
                                          e.workedMinutes > 0
                                              ? '@days · worked @time'.trParams({'days': daysLabel(e.days), 'time': minutesText(e.workedMinutes)})
                                              : daysLabel(e.days),
                                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                        ),
                                      ]),
                                    ),
                                    ElevatedButton(
                                      onPressed: _busy.contains(e.workDate.toIso8601String()) ? null : () => _ask(e),
                                      child: Text('Ask'.tr),
                                    ),
                                  ]),
                                ),
                            ]),
                    ),
                    const SizedBox(height: 14),
                    AttendanceCard(
                      title: 'My comp off requests'.tr,
                      child: d.requests.isEmpty
                          ? Text('No comp off requests yet'.tr, style: const TextStyle(color: AppColors.textSecondary))
                          : Column(children: [
                              for (final r in d.requests)
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 6),
                                  child: Row(children: [
                                    Expanded(
                                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                        Text(
                                          r.workDate == null ? '-' : DateFormat('EEE, d MMM', lang).format(r.workDate!),
                                          style: const TextStyle(fontWeight: FontWeight.w700),
                                        ),
                                        Text(
                                          r.expiresOn != null
                                              ? '@days · use by @date'.trParams({
                                                  'days': daysLabel(r.days),
                                                  'date': DateFormat('d MMM yyyy', lang).format(r.expiresOn!),
                                                })
                                              : daysLabel(r.days),
                                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                        ),
                                        if (r.decisionNote != null)
                                          Text('Note: @note'.trParams({'note': r.decisionNote!}),
                                              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                                      ]),
                                    ),
                                    Text(r.statusLabel,
                                        style: TextStyle(color: hexColor(r.statusColor), fontWeight: FontWeight.w700, fontSize: 12)),
                                    if (r.canCancel)
                                      IconButton(
                                        tooltip: 'Cancel request'.tr,
                                        onPressed: _busy.contains('r${r.requestId}') ? null : () => _cancel(r),
                                        icon: const Icon(Icons.close, size: 18),
                                      ),
                                  ]),
                                ),
                            ]),
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}
