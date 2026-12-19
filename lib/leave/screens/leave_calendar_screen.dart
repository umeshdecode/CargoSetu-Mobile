import 'package:cargo_setu/attendance/models/attendance_models.dart' show dayKey;
import 'package:cargo_setu/attendance/widgets/attendance_widgets.dart' show AttendanceEmpty;
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../models/leave_models.dart';
import '../services/leave_service.dart';
import '../widgets/leave_widgets.dart';
import 'leave_request_sheet.dart';

/// Team leave calendar: a month grid with how many are on leave each day, and the list below.
class LeaveCalendarScreen extends StatefulWidget {
  final LeaveService? service;
  final DateTime? initialMonth;
  const LeaveCalendarScreen({super.key, this.service, this.initialMonth});

  @override
  State<LeaveCalendarScreen> createState() => _LeaveCalendarScreenState();
}

class _LeaveCalendarScreenState extends State<LeaveCalendarScreen> {
  late final LeaveService _api = widget.service ?? LeaveService();
  late DateTime _month;
  LeaveCalendar? _data;
  DateTime? _selected;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    final m = widget.initialMonth ?? DateTime.now();
    _month = DateTime(m.year, m.month);
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final d = await _api.calendar(_month);
      if (mounted) setState(() => _data = d);
    } catch (e) {
      if (mounted) setState(() => _error = LeaveService.messageOf(e, fallback: 'Could not load the calendar'.tr));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _shift(int months) {
    setState(() {
      _month = DateTime(_month.year, _month.month + months);
      _selected = null;
    });
    _load();
  }

  List<LeaveRequestItem> get _visible {
    final all = _data?.requests ?? const <LeaveRequestItem>[];
    final s = _selected;
    if (s == null) return all;
    return all.where((r) => r.dates.any((d) => dayKey(d.date) == dayKey(s))).toList();
  }

  @override
  Widget build(BuildContext context) {
    final lang = Get.locale?.languageCode;
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: AppColors.textPrimary,
        title: Text('Team leave calendar'.tr, style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            Row(children: [
              IconButton(onPressed: () => _shift(-1), icon: const Icon(Icons.chevron_left)),
              Expanded(
                child: Text(DateFormat('MMMM yyyy', lang).format(_month),
                    textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              ),
              IconButton(onPressed: () => _shift(1), icon: const Icon(Icons.chevron_right)),
            ]),
            const SizedBox(height: 6),
            _grid(),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(
                child: Text(
                  _selected == null
                      ? 'Leave this month'.tr
                      : 'On leave on @date'.trParams({'date': DateFormat('EEE, d MMM', lang).format(_selected!)}),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              if (_selected != null) TextButton(onPressed: () => setState(() => _selected = null), child: Text('Show all'.tr)),
            ]),
            const SizedBox(height: 6),
            if (_loading && _data == null)
              const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              AttendanceEmpty(icon: Icons.cloud_off_outlined, text: _error!, onRetry: _load)
            else if (_visible.isEmpty)
              AttendanceEmpty(icon: Icons.event_available_outlined, text: 'Nobody is on leave'.tr)
            else
              for (final r in _visible) ...[
                LeaveRequestCard(
                  r,
                  showName: true,
                  onTap: () async {
                    final changed = await showLeaveRequestSheet(context, api: _api, requestId: r.requestId);
                    if (changed == true && mounted) _load();
                  },
                ),
                const SizedBox(height: 10),
              ],
          ],
        ),
      ),
    );
  }

  Widget _grid() {
    final lang = Get.locale?.languageCode;
    final first = DateTime(_month.year, _month.month, 1);
    final daysIn = DateTime(_month.year, _month.month + 1, 0).day;
    final lead = first.weekday - 1; // Monday first
    final holidays = {for (final h in _data?.holidays ?? const <CalendarHoliday>[]) dayKey(h.date): h.name};
    final counts = _data?.onLeave ?? const <String, int>{};
    final today = dayKey(DateTime.now());
    final headers = [for (var i = 0; i < 7; i++) DateFormat('EEEEE', lang).format(DateTime(2024, 1, 1 + i))];
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.border)),
      child: Column(children: [
        Row(children: [
          for (final h in headers)
            Expanded(
              child: Center(child: Text(h, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary, fontWeight: FontWeight.w700))),
            ),
        ]),
        const SizedBox(height: 6),
        for (var week = 0; week * 7 < lead + daysIn; week++)
          Row(children: [
            for (var i = 0; i < 7; i++)
              Expanded(child: _cell(week * 7 + i - lead + 1, daysIn, holidays, counts, today)),
          ]),
      ]),
    );
  }

  Widget _cell(int day, int daysIn, Map<String, String> holidays, Map<String, int> counts, String today) {
    if (day < 1 || day > daysIn) return const SizedBox(height: 44);
    final date = DateTime(_month.year, _month.month, day);
    final key = dayKey(date);
    final n = counts[key] ?? 0;
    final holiday = holidays.containsKey(key);
    final selected = _selected != null && dayKey(_selected!) == key;
    return GestureDetector(
      onTap: () => setState(() => _selected = selected ? null : date),
      child: Container(
        height: 44,
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primaryBlue
              : n > 0
                  ? const Color(0xFF14B8A6).withValues(alpha: (0.12 + n * 0.08).clamp(0.12, 0.5))
                  : holiday
                      ? const Color(0xFF8B5CF6).withValues(alpha: 0.10)
                      : null,
          borderRadius: BorderRadius.circular(10),
          border: key == today && !selected ? Border.all(color: AppColors.primaryBlue) : null,
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text('$day',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : (holiday ? const Color(0xFF8B5CF6) : AppColors.textPrimary),
              )),
          if (n > 0)
            Text('$n', style: TextStyle(fontSize: 10, color: selected ? Colors.white : const Color(0xFF0F766E), fontWeight: FontWeight.w700)),
        ]),
      ),
    );
  }
}
