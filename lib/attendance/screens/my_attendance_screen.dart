import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/util/url_const.dart';
import 'package:cargo_setu/widgets/api_image.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../models/attendance_models.dart';
import '../services/attendance_service.dart';
import '../widgets/attendance_widgets.dart';
import 'correction_sheet.dart';

/// A month of attendance as a calendar, with a summary. Without [staffId] it is the user's own;
/// managers open it for someone in their team from the team board.
class MyAttendanceScreen extends StatefulWidget {
  final int? staffId;
  final String? title;
  final AttendanceService? service;
  final DateTime? initialMonth;

  const MyAttendanceScreen({super.key, this.staffId, this.title, this.service, this.initialMonth});

  @override
  State<MyAttendanceScreen> createState() => _MyAttendanceScreenState();
}

class _MyAttendanceScreenState extends State<MyAttendanceScreen> {
  late final AttendanceService _api = widget.service ?? AttendanceService();
  late DateTime _month;
  MonthInfo? _data;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    final now = widget.initialMonth ?? DateTime.now();
    _month = DateTime(now.year, now.month);
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final d = await _api.month(staffId: widget.staffId, month: _month);
      if (mounted) setState(() => _data = d);
    } catch (e) {
      if (mounted) setState(() => _error = AttendanceService.messageOf(e, fallback: 'Could not load attendance'.tr));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _shift(int months) {
    final next = DateTime(_month.year, _month.month + months);
    final now = DateTime.now();
    if (next.isAfter(DateTime(now.year, now.month + 1))) return;
    setState(() => _month = next);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.title ?? (widget.staffId == null ? 'My attendance'.tr : (_data?.staff.name ?? 'Attendance'.tr));
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: AppColors.textPrimary,
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            _monthBar(),
            const SizedBox(height: 12),
            if (_loading && _data == null)
              const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
            else if (_error != null && _data == null)
              AttendanceEmpty(icon: Icons.cloud_off_outlined, text: _error!, onRetry: _load)
            else if (_data != null) ...[
              _calendar(_data!),
              const SizedBox(height: 14),
              _summary(_data!),
            ],
          ],
        ),
      ),
    );
  }

  Widget _monthBar() {
    final now = DateTime.now();
    final isCurrent = _month.year == now.year && _month.month == now.month;
    return Row(children: [
      IconButton(onPressed: () => _shift(-1), icon: const Icon(Icons.chevron_left)),
      Expanded(
        child: Text(
          DateFormat('MMMM yyyy', Get.locale?.languageCode).format(_month),
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: AppColors.textPrimary),
        ),
      ),
      IconButton(onPressed: isCurrent ? null : () => _shift(1), icon: const Icon(Icons.chevron_right)),
    ]);
  }

  Widget _calendar(MonthInfo m) {
    final first = DateTime(_month.year, _month.month, 1);
    final lead = first.weekday - 1; // Monday first
    final days = m.days;
    final cells = <Widget>[];
    final weekdays = List.generate(7, (i) => DateFormat('E', Get.locale?.languageCode).format(DateTime(2024, 1, 1 + i)));
    for (final w in weekdays) {
      cells.add(Center(
        child: Text(w.substring(0, w.length > 2 ? 2 : w.length),
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
      ));
    }
    for (var i = 0; i < lead; i++) {
      cells.add(const SizedBox.shrink());
    }
    final today = DateTime.now();
    for (final d in days) {
      final isToday = d.date.year == today.year && d.date.month == today.month && d.date.day == today.day;
      final s = d.status;
      final c = s?.colour ?? AppColors.border;
      cells.add(InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => _openDay(d.date),
        child: Container(
          margin: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: s == null ? Colors.transparent : c.withValues(alpha: 0.13),
            borderRadius: BorderRadius.circular(10),
            border: isToday ? Border.all(color: AppColors.primaryBlue, width: 1.6) : null,
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text('${d.date.day}',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: s == null ? AppColors.textHint : AppColors.textPrimary,
                )),
            if (s != null && s.short.isNotEmpty && s.short != '-')
              Text(s.short, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: c)),
            if (d.missedOut || d.outsideSite || d.lateMinutes > 0)
              Container(
                width: 4,
                height: 4,
                margin: const EdgeInsets.only(top: 1),
                decoration: const BoxDecoration(color: AppColors.warning, shape: BoxShape.circle),
              ),
          ]),
        ),
      ));
    }
    return AttendanceCard(
      padding: const EdgeInsets.all(10),
      child: GridView.count(
        crossAxisCount: 7,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        childAspectRatio: 0.9,
        children: cells,
      ),
    );
  }

  Widget _summary(MonthInfo m) {
    return AttendanceCard(
      title: 'This month'.tr,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          _big('Paid days'.tr, NumberFormat('0.#').format(m.paidDays)),
          _big('Worked'.tr, minutesText(m.workedMinutes)),
          _big('Late days'.tr, '${m.lateDays}'),
        ]),
        if (m.counts.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final c in m.counts)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: c.status.colour.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text('${c.status.label}: ${c.count}',
                    style: TextStyle(color: c.status.colour, fontWeight: FontWeight.w700, fontSize: 12)),
              ),
          ]),
        ],
        if (m.missedOutDays > 0) ...[
          const SizedBox(height: 10),
          Text('Forgot to punch out on @n days'.trParams({'n': '${m.missedOutDays}'}),
              style: const TextStyle(color: AppColors.warning, fontSize: 12, fontWeight: FontWeight.w600)),
        ],
        if (m.shift != null) ...[
          const SizedBox(height: 10),
          Text('Shift: @name  @hours'.trParams({'name': m.shift!.name, 'hours': m.shift!.hours}),
              style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
        ],
      ]),
    );
  }

  Widget _big(String label, String value) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
          Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
        ]),
      );

  Future<void> _openDay(DateTime date) async {
    final changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DaySheet(api: _api, staffId: widget.staffId, date: date),
    );
    if (changed == true) _load();
  }
}

/// One day: status, times, punches with places, and corrections. The person can ask for a
/// correction from here.
class DaySheet extends StatefulWidget {
  final AttendanceService api;
  final int? staffId;
  final DateTime date;
  const DaySheet({super.key, required this.api, this.staffId, required this.date});

  @override
  State<DaySheet> createState() => _DaySheetState();
}

class _DaySheetState extends State<DaySheet> {
  DayDetail? _d;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await widget.api.day(staffId: widget.staffId, date: widget.date);
      if (mounted) setState(() => _d = d);
    } catch (e) {
      if (mounted) setState(() => _error = AttendanceService.messageOf(e));
    }
  }

  Future<void> _ask() async {
    final ok = await showCorrectionSheet(context, api: widget.api, date: widget.date, day: _d?.day);
    if (ok == true && mounted) {
      AppSnackbar.success('Correction sent for approval'.tr);
      Navigator.of(context).pop(true);
    }
  }

  void _selfie(Punch p) {
    if (p.punchId == null) return;
    showDialog(
      context: context,
      builder: (_) => Dialog(
        clipBehavior: Clip.antiAlias,
        child: AspectRatio(
          aspectRatio: 3 / 4,
          child: ApiImage(Urls.attendanceSelfie(p.punchId!),
              fallback: const Center(child: Icon(Icons.image_not_supported_outlined, color: AppColors.textHint))),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = _d?.day;
    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
      decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      child: SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(top: 10, bottom: 6),
              decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(2)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 6),
            child: Row(children: [
              Expanded(
                child: Text(DateFormat('EEEE, d MMMM yyyy', Get.locale?.languageCode).format(widget.date),
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              ),
              if (d != null) StatusPill(d.status),
            ]),
          ),
          Flexible(
            child: _error != null
                ? AttendanceEmpty(icon: Icons.error_outline, text: _error!)
                : d == null
                    ? const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator()))
                    : ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(18, 6, 18, 18), children: [
                        if (d.holidayName != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(d.holidayName!, style: const TextStyle(color: Color(0xFF8B5CF6), fontWeight: FontWeight.w600)),
                          ),
                        if (d.leaveName != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(d.leaveName!, style: const TextStyle(color: Color(0xFF0D9488), fontWeight: FontWeight.w600)),
                          ),
                        Row(children: [
                          _kv('In'.tr, clock(d.firstIn)),
                          _kv('Out'.tr, d.openIn ? '-' : clock(d.lastOut)),
                          _kv('Worked'.tr, minutesText(d.workedMinutes)),
                        ]),
                        const SizedBox(height: 8),
                        Wrap(spacing: 6, runSpacing: 6, children: [
                          if (d.lateMinutes > 0)
                            FlagChip('Late @m'.trParams({'m': minutesText(d.lateMinutes)}),
                                color: AppColors.warning, icon: Icons.schedule),
                          if (d.earlyMinutes > 0)
                            FlagChip('Left early @m'.trParams({'m': minutesText(d.earlyMinutes)}),
                                color: AppColors.warning, icon: Icons.directions_run),
                          if (d.missedOut) FlagChip('Punch-out missed'.tr, color: AppColors.error, icon: Icons.timer_off_outlined),
                          if (d.workedOnOffDay)
                            FlagChip('Worked on a day off'.tr, color: const Color(0xFF6366F1), icon: Icons.work_history_outlined),
                          if (d.manual)
                            FlagChip(d.markedBy == null ? 'Marked by supervisor'.tr : 'Marked by @name'.trParams({'name': d.markedBy!}),
                                color: AppColors.primaryBlue, icon: Icons.how_to_reg_outlined),
                        ]),
                        if (d.note != null) ...[
                          const SizedBox(height: 6),
                          Text(d.note!, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                        ],
                        const SizedBox(height: 14),
                        if (d.punches.isNotEmpty)
                          for (var i = 0; i < d.punches.length; i++)
                            PunchTile(d.punches[i], last: i == d.punches.length - 1, onSelfie: () => _selfie(d.punches[i])),
                        if (d.requests.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text('Corrections'.tr, style: const TextStyle(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 6),
                          for (final r in d.requests)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              dense: true,
                              title: Text(r.times),
                              subtitle: Text(r.reason),
                              trailing: Text(r.statusLabel,
                                  style: TextStyle(color: hexColor(r.color), fontWeight: FontWeight.w700, fontSize: 12)),
                            ),
                        ],
                        if (d.canRequestCorrection && widget.staffId == null) ...[
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: _ask,
                              icon: const Icon(Icons.edit_calendar_outlined),
                              label: Text('Ask for correction'.tr),
                            ),
                          ),
                        ],
                      ]),
          ),
        ]),
      ),
    );
  }

  Widget _kv(String k, String v) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(k, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
          Text(v, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        ]),
      );
}
