import 'package:cargo_setu/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/attendance_models.dart';
import '../services/attendance_service.dart';
import '../widgets/attendance_widgets.dart';
import 'mark_attendance_screen.dart';
import 'my_attendance_screen.dart';

/// The manager's view of today: who is in, late, outside a site or not punched yet.
class TeamBoardScreen extends StatefulWidget {
  final AttendanceService? service;
  const TeamBoardScreen({super.key, this.service});

  @override
  State<TeamBoardScreen> createState() => _TeamBoardScreenState();
}

enum _Filter { all, notMarked, present, absent, leave, late, outside }

class _TeamBoardScreenState extends State<TeamBoardScreen> {
  late final AttendanceService _api = widget.service ?? AttendanceService();
  DateTime _date = DateTime.now();
  BoardInfo? _board;
  bool _loading = true;
  String? _error;
  _Filter _filter = _Filter.all;
  String _query = '';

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
      final b = await _api.board(date: _date);
      if (mounted) setState(() => _board = b);
    } catch (e) {
      if (mounted) setState(() => _error = AttendanceService.messageOf(e, fallback: 'Could not load attendance'.tr));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(now.year - 1), lastDate: now);
    if (d != null) {
      setState(() => _date = d);
      _load();
    }
  }

  List<BoardRow> get _rows {
    final all = _board?.staff ?? const <BoardRow>[];
    final q = _query.trim().toLowerCase();
    return all.where((r) {
      if (q.isNotEmpty && !r.staff.name.toLowerCase().contains(q) && !(r.staff.employeeCode ?? '').toLowerCase().contains(q)) {
        return false;
      }
      final code = r.status?.code;
      switch (_filter) {
        case _Filter.all:
          return true;
        case _Filter.notMarked:
          return code == 'NOT_MARKED';
        case _Filter.present:
          return r.status?.isPresent == true;
        case _Filter.absent:
          return code == 'ABSENT';
        case _Filter.leave:
          return code == 'ON_LEAVE' || code == 'COMP_OFF' || code == 'UNPAID_LEAVE' || code == 'HALF_LEAVE';
        case _Filter.late:
          return r.lateMinutes > 0;
        case _Filter.outside:
          return r.outsideSite;
      }
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final b = _board;
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: AppColors.textPrimary,
        title: Text('Team today'.tr, style: const TextStyle(fontWeight: FontWeight.w700)),
        actions: [TextButton.icon(onPressed: _pickDate, icon: const Icon(Icons.event, size: 18), label: Text(shortDate(_date)))],
      ),
      floatingActionButton: b?.canMark == true
          ? FloatingActionButton.extended(
              onPressed: () async {
                await Get.to(() => MarkAttendanceScreen(service: widget.service, date: _date, board: b));
                _load();
              },
              icon: const Icon(Icons.how_to_reg_outlined),
              label: Text('Mark crew'.tr),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
          children: [
            if (b != null) _counts(b),
            const SizedBox(height: 12),
            TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'Search by name or code'.tr,
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: Colors.white,
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (_loading && b == null)
              const Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null && b == null)
              AttendanceEmpty(icon: Icons.cloud_off_outlined, text: _error!, onRetry: _load)
            else if (_rows.isEmpty)
              AttendanceEmpty(icon: Icons.groups_2_outlined, text: 'No staff to show'.tr)
            else
              for (final r in _rows) ...[_row(r), const SizedBox(height: 8)],
          ],
        ),
      ),
    );
  }

  Widget _counts(BoardInfo b) {
    Widget box(String label, int n, Color c, _Filter f) {
      final selected = _filter == f;
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => setState(() => _filter = selected ? _Filter.all : f),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: selected ? c.withValues(alpha: 0.14) : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: selected ? c : AppColors.border),
            ),
            child: Column(
              children: [
                Text(
                  '$n',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: c),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        Row(
          children: [
            box('Present'.tr, b.count('present'), const Color(0xFF16A34A), _Filter.present),
            const SizedBox(width: 8),
            box('Not punched'.tr, b.count('notMarked'), const Color(0xFF64748B), _Filter.notMarked),
            const SizedBox(width: 8),
            box('Absent'.tr, b.count('absent'), const Color(0xFFDC2626), _Filter.absent),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            box('Late'.tr, b.count('late'), const Color(0xFFF59E0B), _Filter.late),
            const SizedBox(width: 8),
            box('Outside site'.tr, b.count('outside'), const Color(0xFFEA580C), _Filter.outside),
            const SizedBox(width: 8),
            box('On leave'.tr, b.count('leave'), const Color(0xFF14B8A6), _Filter.leave),
            const SizedBox(width: 8),
            box('Total'.tr, b.count('total'), AppColors.primaryBlue, _Filter.all),
          ],
        ),
      ],
    );
  }

  Widget _row(BoardRow r) {
    final p = r.lastPunch;
    final sub = <String>[
      if (r.staff.designation != null) r.staff.designation!,
      if (r.firstIn != null) '${'In'.tr} ${clock(r.firstIn)}',
      if (r.lastOut != null && !r.isIn) '${'Out'.tr} ${clock(r.lastOut)}',
    ].join('  ·  ');
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: r.staff.staffId == null
            ? null
            : () => Get.to(() => MyAttendanceScreen(staffId: r.staff.staffId, title: r.staff.name, service: widget.service)),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: (r.status?.colour ?? AppColors.border).withValues(alpha: 0.15),
                    child: Text(
                      r.staff.initials,
                      style: TextStyle(color: r.status?.colour ?? AppColors.textSecondary, fontWeight: FontWeight.w700),
                    ),
                  ),
                  if (r.isIn)
                    Positioned(
                      right: -1,
                      bottom: -1,
                      child: Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: const Color(0xFF16A34A),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(r.staff.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                    if (sub.isNotEmpty) Text(sub, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                    if (r.lateMinutes > 0 || r.outsideSite || r.manual) ...[
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          if (r.lateMinutes > 0)
                            FlagChip(
                              'Late @m'.trParams({'m': minutesText(r.lateMinutes)}),
                              color: AppColors.warning,
                              icon: Icons.schedule,
                            ),
                          if (r.outsideSite)
                            FlagChip('Outside site'.tr, color: AppColors.accentOrange, icon: Icons.wrong_location_outlined),
                          if (r.manual) FlagChip('Marked'.tr, color: AppColors.primaryBlue, icon: Icons.how_to_reg_outlined),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 130),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    StatusPill(r.status, dense: true),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (p != null && p.hasLocation)
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: 'See on map'.tr,
                            onPressed: () => openMap(p.latitude!, p.longitude!),
                            icon: const Icon(Icons.location_on_outlined, color: AppColors.primaryBlue, size: 20),
                          ),
                        if (r.staff.mobile != null && r.status?.code == 'NOT_MARKED')
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: 'Call'.tr,
                            onPressed: () => launchUrl(Uri.parse('tel:${r.staff.mobile}')),
                            icon: const Icon(Icons.call_outlined, color: AppColors.success, size: 20),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
