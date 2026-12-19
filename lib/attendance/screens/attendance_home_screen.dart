import 'dart:async';

import 'package:cargo_setu/leave/screens/leave_home_screen.dart';
import 'package:cargo_setu/staff_management/models/hr_models.dart';
import 'package:cargo_setu/staff_management/services/hr_service.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../models/attendance_models.dart';
import '../services/attendance_service.dart';
import '../services/punch_location.dart';
import '../widgets/attendance_widgets.dart';
import 'approvals_screen.dart';
import 'attendance_settings_screen.dart';
import 'holidays_screen.dart';
import 'mark_attendance_screen.dart';
import 'my_attendance_screen.dart';
import 'team_board_screen.dart';

/// Attendance home: the punch card for everyone, and team tools for managers.
class AttendanceHomeScreen extends StatefulWidget {
  /// Tests pass fakes; the app uses the real API.
  final AttendanceService? service;
  final MyAccess? access;

  const AttendanceHomeScreen({super.key, this.service, this.access});

  @override
  State<AttendanceHomeScreen> createState() => _AttendanceHomeScreenState();
}

class _AttendanceHomeScreenState extends State<AttendanceHomeScreen> {
  late final AttendanceService _api = widget.service ?? AttendanceService();
  TodayInfo? _today;
  MyAccess _me = const MyAccess();
  bool _loading = true;
  String? _error;
  String? _busyText;
  int _queued = 0;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _me = widget.access ?? const MyAccess();
    _load();
    // Keeps "worked so far" moving while punched in.
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted && _today?.punchedIn == true) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _today == null;
      _error = null;
    });
    if (widget.access == null) {
      HrService().myAccess().then((a) {
        if (mounted) setState(() => _me = a);
      }).catchError((_) {});
    }
    try {
      final refused = await _api.flushQueue();
      for (final m in refused) {
        AppSnackbar.error(m);
      }
      final t = await _api.today();
      if (mounted) setState(() => _today = t);
    } catch (e) {
      if (mounted) setState(() => _error = AttendanceService.messageOf(e, fallback: 'Could not load attendance'.tr));
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _queued = _api.queued().length;
        });
      }
    }
  }

  Future<void> _punch() async {
    final today = _today;
    final type = today?.punchedIn == true || (_queuedLastType() == 'IN') ? 'OUT' : 'IN';
    try {
      setState(() => _busyText = 'Getting your location...'.tr);
      final place = await PunchLocation.current();
      List<int>? selfie;
      if (today?.selfieRequired == true) {
        setState(() => _busyText = 'Take a selfie'.tr);
        final shot = await ImagePicker().pickImage(
          source: ImageSource.camera,
          preferredCameraDevice: CameraDevice.front,
          maxWidth: 720,
          imageQuality: 60,
        );
        if (shot == null) {
          setState(() => _busyText = null);
          return;
        }
        selfie = await shot.readAsBytes();
      }
      setState(() => _busyText = type == 'IN' ? 'Punching in...'.tr : 'Punching out...'.tr);
      final draft = PunchDraft(
        type: type,
        latitude: place.latitude,
        longitude: place.longitude,
        accuracy: place.accuracy,
        address: place.address,
        mocked: place.mocked,
        selfie: selfie,
      );
      try {
        final t = await _api.punch(draft);
        if (!mounted) return;
        setState(() => _today = t);
        AppSnackbar.success(type == 'IN' ? 'Punched in'.tr : 'Punched out'.tr);
        if (t.outsideSite && type == 'IN') {
          AppSnackbar.warning('You are away from your work site. Your manager will see this.'.tr);
        }
      } catch (e) {
        if (!AttendanceService.isOffline(e)) rethrow;
        await _api.enqueue(draft);
        if (!mounted) return;
        setState(() => _queued = _api.queued().length);
        AppSnackbar.info('No internet. Your punch is saved and will be sent when you are online.'.tr);
      }
    } on PunchLocationException catch (e) {
      AppSnackbar.error(e.message);
      if (e.openSettings) PunchLocation.openSettings();
    } catch (e) {
      AppSnackbar.error(AttendanceService.messageOf(e, fallback: 'Could not punch'.tr));
    } finally {
      if (mounted) setState(() => _busyText = null);
    }
  }

  String? _queuedLastType() {
    final q = _api.queued();
    return q.isEmpty ? null : q.last.type;
  }

  bool get _isTeamViewer => _me.holds('ATTENDANCE_READ') || _me.companyAdmin || _me.owner;

  void _open(Widget page) async {
    await Get.to(() => page);
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: AppColors.textPrimary,
        title: Text('Attendance'.tr, style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                children: [
                  if (_error != null && _today == null)
                    AttendanceEmpty(icon: Icons.cloud_off_outlined, text: _error!, onRetry: _load)
                  else ...[
                    _punchCard(),
                    if (_queued > 0) ...[
                      const SizedBox(height: 10),
                      _queuedNote(),
                    ],
                    const SizedBox(height: 14),
                    _todayPunches(),
                  ],
                  const SizedBox(height: 18),
                  _sectionLabel('MY ATTENDANCE'.tr),
                  _tile(Icons.calendar_month_outlined, 'My attendance'.tr, 'Month calendar and summary'.tr,
                      () => _open(MyAttendanceScreen(service: widget.service))),
                  _tile(Icons.beach_access_outlined, 'Leave'.tr, 'Apply leave, balance, comp off'.tr,
                      () => _open(const LeaveHomeScreen())),
                  _tile(Icons.edit_calendar_outlined, 'My corrections'.tr,
                      _today?.pendingRequests == null || _today!.pendingRequests == 0
                          ? 'Forgot to punch? Ask your manager'.tr
                          : 'Waiting for approval: @n'.trParams({'n': '${_today!.pendingRequests}'}),
                      () => _open(ApprovalsScreen(mine: true, service: widget.service))),
                  _tile(Icons.celebration_outlined, 'Holidays'.tr,
                      _today?.nextHoliday == null
                          ? 'Company holiday calendar'.tr
                          : 'Next: @name, @date'.trParams({
                              'name': _today!.nextHoliday!.name,
                              'date': shortDate(_today!.nextHoliday!.date),
                            }),
                      () => _open(HolidaysScreen(service: widget.service))),
                  if (_isTeamViewer || _me.holds('ATTENDANCE_SETTINGS')) ...[
                    const SizedBox(height: 18),
                    _sectionLabel('MY TEAM'.tr),
                    if (_isTeamViewer)
                      _tile(Icons.groups_2_outlined, 'Team today'.tr, 'Who is in, late or not punched yet'.tr,
                          () => _open(TeamBoardScreen(service: widget.service))),
                    if (_me.holds('ATTENDANCE_APPROVE'))
                      _tile(Icons.fact_check_outlined, 'Approve corrections'.tr, 'Forgot-to-punch requests from your team'.tr,
                          () => _open(ApprovalsScreen(mine: false, service: widget.service))),
                    if (_me.holds('ATTENDANCE_MARK'))
                      _tile(Icons.how_to_reg_outlined, 'Mark crew attendance'.tr, 'For crew whose phone is off'.tr,
                          () => _open(MarkAttendanceScreen(service: widget.service))),
                    if (_me.holds('ATTENDANCE_SETTINGS'))
                      _tile(Icons.tune_outlined, 'Attendance settings'.tr, 'Shifts, work sites and selfie'.tr,
                          () => _open(AttendanceSettingsScreen(service: widget.service))),
                  ],
                ],
              ),
      ),
    );
  }

  Widget _punchCard() {
    final t = _today ?? const TodayInfo();
    final punchedIn = t.punchedIn || _queuedLastType() == 'IN';
    // The server counts up to its "now"; _liveExtra keeps counting from there.
    final worked = t.workedMinutes;
    final date = t.date ?? DateTime.now();
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0F172A), Color(0xFF1E3A8A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(DateFormat('EEEE, d MMMM', Get.locale?.languageCode).format(date),
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
              const SizedBox(height: 2),
              if (t.shift != null)
                Text('@name  @hours'.trParams({'name': t.shift!.name, 'hours': t.shift!.hours}),
                    style: const TextStyle(color: Colors.white70, fontSize: 12)),
            ]),
          ),
          if (t.status != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(20)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 8, height: 8, decoration: BoxDecoration(color: t.status!.colour, shape: BoxShape.circle)),
                const SizedBox(width: 6),
                Text(t.status!.label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12)),
              ]),
            ),
        ]),
        if (t.offDayReason != null) ...[
          const SizedBox(height: 10),
          Row(children: [
            const Icon(Icons.celebration_outlined, color: Color(0xFFFDE68A), size: 16),
            const SizedBox(width: 6),
            Expanded(
              child: Text('Today is a day off: @reason'.trParams({'reason': t.offDayReason!}),
                  style: const TextStyle(color: Color(0xFFFDE68A), fontSize: 12)),
            ),
          ]),
        ],
        const SizedBox(height: 16),
        Row(children: [
          _stat('In'.tr, clock(t.firstIn)),
          _stat('Out'.tr, t.punchedIn ? '-' : clock(t.lastOut)),
          _stat('Worked'.tr, minutesText(worked + _liveExtra(t))),
        ]),
        if (t.lateMinutes > 0 || t.outsideSite || t.manual) ...[
          const SizedBox(height: 10),
          Wrap(spacing: 6, runSpacing: 6, children: [
            if (t.lateMinutes > 0)
              FlagChip('Late @m'.trParams({'m': minutesText(t.lateMinutes)}), color: const Color(0xFFFBBF24), icon: Icons.schedule),
            if (t.outsideSite) FlagChip('Outside site'.tr, color: const Color(0xFFFBBF24), icon: Icons.wrong_location_outlined),
            if (t.manual) FlagChip('Marked by supervisor'.tr, color: const Color(0xFF93C5FD), icon: Icons.how_to_reg_outlined),
          ]),
        ],
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton.icon(
            onPressed: _busyText != null ? null : _punch,
            style: ElevatedButton.styleFrom(
              backgroundColor: punchedIn ? const Color(0xFFF97316) : const Color(0xFF16A34A),
              foregroundColor: Colors.white,
              disabledBackgroundColor: Colors.white24,
              disabledForegroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            icon: _busyText != null
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : Icon(punchedIn ? Icons.logout_rounded : Icons.fingerprint),
            label: Text(_busyText ?? (punchedIn ? 'Punch out'.tr : 'Punch in'.tr)),
          ),
        ),
        const SizedBox(height: 8),
        Row(children: [
          Icon(t.selfieRequired ? Icons.photo_camera_front_outlined : Icons.my_location, size: 13, color: Colors.white54),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              t.selfieRequired ? 'Your location and a selfie are saved with each punch'.tr : 'Your location is saved with each punch'.tr,
              style: const TextStyle(color: Colors.white54, fontSize: 11),
            ),
          ),
        ]),
      ]),
    );
  }

  /// Minutes since the server answered, while punched in.
  int _liveExtra(TodayInfo t) {
    if (!t.punchedIn || t.now == null) return 0;
    final loadedAt = t.now!;
    final diff = DateTime.now().difference(loadedAt).inMinutes;
    return diff > 0 && diff < 24 * 60 ? diff : 0;
  }

  Widget _stat(String label, String value) {
    return Expanded(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(color: Colors.white60, fontSize: 11)),
        const SizedBox(height: 2),
        Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
      ]),
    );
  }

  Widget _queuedNote() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.accentOrangeLight,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFED7AA)),
      ),
      child: Row(children: [
        const Icon(Icons.cloud_upload_outlined, color: AppColors.accentOrange),
        const SizedBox(width: 10),
        Expanded(
          child: Text('@n punches waiting for internet'.trParams({'n': '$_queued'}),
              style: const TextStyle(color: AppColors.textPrimary, fontSize: 13)),
        ),
        TextButton(onPressed: _load, child: Text('Send now'.tr)),
      ]),
    );
  }

  Widget _todayPunches() {
    final punches = _today?.punches ?? const <Punch>[];
    return AttendanceCard(
      title: 'Today'.tr,
      child: punches.isEmpty
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text('No punches yet today'.tr, style: const TextStyle(color: AppColors.textSecondary)),
            )
          : Column(children: [
              for (var i = 0; i < punches.length; i++) PunchTile(punches[i], last: i == punches.length - 1),
            ]),
    );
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
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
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
