import 'package:flutter/material.dart';

/// Attendance (HR phase S2) data as the server sends it. Labels and colours come from the
/// server (ATTENDANCE_STATUS option list), already in the user's language.

int? _int(dynamic v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}');
double? _double(dynamic v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}');
String? _str(dynamic v) => v == null || '$v'.isEmpty ? null : '$v';
bool _bool(dynamic v) => v == true;
DateTime? _time(dynamic v) => v == null ? null : DateTime.tryParse('$v');
Map<String, dynamic> _map(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
List<Map<String, dynamic>> _list(dynamic v) =>
    v is List ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : const [];

/// "#16A34A" -> Color, or [fallback].
Color hexColor(String? hex, {Color fallback = const Color(0xFF94A3B8)}) {
  if (hex == null) return fallback;
  final h = hex.replaceAll('#', '');
  final v = int.tryParse(h.length == 6 ? 'FF$h' : h, radix: 16);
  return v == null ? fallback : Color(v);
}

/// "HH:mm:ss" or "HH:mm" -> TimeOfDay.
TimeOfDay? timeOfDay(String? v) {
  if (v == null) return null;
  final p = v.split(':');
  if (p.length < 2) return null;
  final h = int.tryParse(p[0]);
  final m = int.tryParse(p[1]);
  return h == null || m == null ? null : TimeOfDay(hour: h, minute: m);
}

String hhmm(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// 545 -> "9h 05m".
String minutesText(int? minutes) {
  final m = minutes ?? 0;
  if (m <= 0) return '0h 00m';
  if (m < 60) return '${m}m';
  return '${m ~/ 60}h ${(m % 60).toString().padLeft(2, '0')}m';
}

String dayKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class AttendanceStatus {
  final String code;
  final String label;
  final String? color;
  final String short;

  const AttendanceStatus({required this.code, required this.label, this.color, this.short = ''});

  static AttendanceStatus? fromJson(dynamic json) {
    if (json is! Map) return null;
    final m = Map<String, dynamic>.from(json);
    final code = _str(m['code']);
    if (code == null) return null;
    return AttendanceStatus(code: code, label: _str(m['label']) ?? code, color: _str(m['color']), short: _str(m['short']) ?? '');
  }

  Color get colour => hexColor(color);
  bool get isPresent => code == 'PRESENT' || code == 'HALF_DAY' || code == 'ON_DUTY';
}

class Punch {
  final int? punchId;
  final String type;
  final DateTime? time;
  final String? source;
  final String? sourceLabel;
  final double? latitude;
  final double? longitude;
  final String? address;
  final String? siteName;
  final bool outsideSite;
  final bool offline;
  final bool mocked;
  final bool hasSelfie;
  final bool superseded;
  final String? note;

  const Punch({
    this.punchId,
    required this.type,
    this.time,
    this.source,
    this.sourceLabel,
    this.latitude,
    this.longitude,
    this.address,
    this.siteName,
    this.outsideSite = false,
    this.offline = false,
    this.mocked = false,
    this.hasSelfie = false,
    this.superseded = false,
    this.note,
  });

  factory Punch.fromJson(Map<String, dynamic> j) => Punch(
        punchId: _int(j['punchId']),
        type: _str(j['type']) ?? '',
        time: _time(j['time']),
        source: _str(j['source']),
        sourceLabel: _str(j['sourceLabel']),
        latitude: _double(j['latitude']),
        longitude: _double(j['longitude']),
        address: _str(j['address']),
        siteName: _str(j['siteName']),
        outsideSite: _bool(j['outsideSite']),
        offline: _bool(j['offline']),
        mocked: _bool(j['mocked']),
        hasSelfie: _bool(j['hasSelfie']),
        superseded: _bool(j['superseded']),
        note: _str(j['note']),
      );

  bool get isIn => type == 'IN';
  bool get isMark => type == 'MARK';
  bool get hasLocation => latitude != null && longitude != null;
}

class ShiftInfo {
  final int? shiftId;
  final String name;
  final String? startTime;
  final String? endTime;
  final bool overnight;
  final int graceMinutes;
  final int halfDayMinutes;
  final int fullDayMinutes;
  final List<String> weekOffs;
  final List<String> weekOffLabels;
  final bool isDefault;

  const ShiftInfo({
    this.shiftId,
    required this.name,
    this.startTime,
    this.endTime,
    this.overnight = false,
    this.graceMinutes = 15,
    this.halfDayMinutes = 240,
    this.fullDayMinutes = 480,
    this.weekOffs = const [],
    this.weekOffLabels = const [],
    this.isDefault = false,
  });

  static ShiftInfo? fromJson(dynamic json) {
    if (json is! Map) return null;
    final j = Map<String, dynamic>.from(json);
    return ShiftInfo(
      shiftId: _int(j['shiftId']),
      name: _str(j['name']) ?? '',
      startTime: _str(j['startTime']),
      endTime: _str(j['endTime']),
      overnight: _bool(j['overnight']),
      graceMinutes: _int(j['graceMinutes']) ?? 15,
      halfDayMinutes: _int(j['halfDayMinutes']) ?? 240,
      fullDayMinutes: _int(j['fullDayMinutes']) ?? 480,
      weekOffs: (j['weekOffs'] is List) ? (j['weekOffs'] as List).map((e) => '$e').toList() : const [],
      weekOffLabels: (j['weekOffLabels'] is List) ? (j['weekOffLabels'] as List).map((e) => '$e').toList() : const [],
      isDefault: _bool(j['isDefault']),
    );
  }

  String _short(String? t) => t == null || t.length < 5 ? (t ?? '') : t.substring(0, 5);
  String get hours => '${_short(startTime)} - ${_short(endTime)}';
}

class WorkSiteInfo {
  final int? siteId;
  final String name;
  final String? address;
  final int? branchId;
  final double latitude;
  final double longitude;
  final int radiusM;

  const WorkSiteInfo({
    this.siteId,
    required this.name,
    this.address,
    this.branchId,
    required this.latitude,
    required this.longitude,
    this.radiusM = 200,
  });

  factory WorkSiteInfo.fromJson(Map<String, dynamic> j) => WorkSiteInfo(
        siteId: _int(j['siteId']),
        name: _str(j['name']) ?? '',
        address: _str(j['address']),
        branchId: _int(j['branchId']),
        latitude: _double(j['latitude']) ?? 0,
        longitude: _double(j['longitude']) ?? 0,
        radiusM: _int(j['radiusM']) ?? 200,
      );
}

class HolidayItem {
  final int? holidayId;
  final DateTime date;
  final String name;
  final String type;
  final String typeLabel;
  final String? color;
  final bool counts;
  final List<int> branchIds;

  const HolidayItem({
    this.holidayId,
    required this.date,
    required this.name,
    required this.type,
    required this.typeLabel,
    this.color,
    this.counts = true,
    this.branchIds = const [],
  });

  static HolidayItem? fromJson(dynamic json) {
    if (json is! Map) return null;
    final j = Map<String, dynamic>.from(json);
    final date = _time(j['date']);
    if (date == null) return null;
    return HolidayItem(
      holidayId: _int(j['holidayId']),
      date: date,
      name: _str(j['name']) ?? '',
      type: _str(j['type']) ?? '',
      typeLabel: _str(j['typeLabel']) ?? '',
      color: _str(j['color']),
      counts: j['counts'] != false,
      branchIds: (j['branchIds'] is List) ? (j['branchIds'] as List).map(_int).whereType<int>().toList() : const [],
    );
  }
}

/// The punch card: what happened today and what the person can do next.
class TodayInfo {
  final DateTime? date;
  final DateTime? now;
  final AttendanceStatus? status;
  final bool punchedIn;
  final bool canPunchIn;
  final bool canPunchOut;
  final DateTime? openSince;
  final DateTime? firstIn;
  final DateTime? lastOut;
  final int workedMinutes;
  final int lateMinutes;
  final bool outsideSite;
  final bool manual;
  final ShiftInfo? shift;
  final String? offDayReason;
  final List<Punch> punches;
  final bool selfieRequired;
  final List<WorkSiteInfo> sites;
  final HolidayItem? nextHoliday;
  final int pendingRequests;

  const TodayInfo({
    this.date,
    this.now,
    this.status,
    this.punchedIn = false,
    this.canPunchIn = true,
    this.canPunchOut = false,
    this.openSince,
    this.firstIn,
    this.lastOut,
    this.workedMinutes = 0,
    this.lateMinutes = 0,
    this.outsideSite = false,
    this.manual = false,
    this.shift,
    this.offDayReason,
    this.punches = const [],
    this.selfieRequired = false,
    this.sites = const [],
    this.nextHoliday,
    this.pendingRequests = 0,
  });

  factory TodayInfo.fromJson(Map<String, dynamic> j) => TodayInfo(
        date: _time(j['date']),
        now: _time(j['now']),
        status: AttendanceStatus.fromJson(j['status']),
        punchedIn: _bool(j['punchedIn']),
        canPunchIn: j['canPunchIn'] != false,
        canPunchOut: _bool(j['canPunchOut']),
        openSince: _time(j['openSince']),
        firstIn: _time(j['firstIn']),
        lastOut: _time(j['lastOut']),
        workedMinutes: _int(j['workedMinutes']) ?? 0,
        lateMinutes: _int(j['lateMinutes']) ?? 0,
        outsideSite: _bool(j['outsideSite']),
        manual: _bool(j['manual']),
        shift: ShiftInfo.fromJson(j['shift']),
        offDayReason: _str(j['offDayReason']),
        punches: _list(j['punches']).map(Punch.fromJson).toList(),
        selfieRequired: _bool(j['selfieRequired']),
        sites: _list(j['sites']).map(WorkSiteInfo.fromJson).toList(),
        nextHoliday: HolidayItem.fromJson(j['nextHoliday']),
        pendingRequests: _int(j['pendingRequests']) ?? 0,
      );
}

class StaffHeader {
  final int? staffId;
  final String name;
  final String? employeeCode;
  final String? designation;
  final String? mobile;

  const StaffHeader({this.staffId, required this.name, this.employeeCode, this.designation, this.mobile});

  factory StaffHeader.fromJson(Map<String, dynamic> j) => StaffHeader(
        staffId: _int(j['staffId']),
        name: _str(j['name']) ?? '-',
        employeeCode: _str(j['employeeCode']),
        designation: _str(j['designation']),
        mobile: _str(j['mobile']),
      );

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    return (parts.first[0] + (parts.length > 1 ? parts.last[0] : '')).toUpperCase();
  }
}

/// One day of the month calendar or the day sheet.
class AttendanceDayInfo {
  final DateTime date;
  final AttendanceStatus? status;
  final String? holidayName;
  /// Leave type name when the day is (partly) on approved leave.
  final String? leaveName;
  final DateTime? firstIn;
  final DateTime? lastOut;
  final bool openIn;
  final int workedMinutes;
  final int lateMinutes;
  final int earlyMinutes;
  final bool missedOut;
  final bool outsideSite;
  final bool manual;
  final bool workedOnOffDay;
  final String? note;
  final String? markedBy;
  final List<Punch> punches;
  final List<CorrectionRequest> requests;
  final bool canRequestCorrection;

  const AttendanceDayInfo({
    required this.date,
    this.status,
    this.holidayName,
    this.leaveName,
    this.firstIn,
    this.lastOut,
    this.openIn = false,
    this.workedMinutes = 0,
    this.lateMinutes = 0,
    this.earlyMinutes = 0,
    this.missedOut = false,
    this.outsideSite = false,
    this.manual = false,
    this.workedOnOffDay = false,
    this.note,
    this.markedBy,
    this.punches = const [],
    this.requests = const [],
    this.canRequestCorrection = false,
  });

  factory AttendanceDayInfo.fromJson(Map<String, dynamic> j) => AttendanceDayInfo(
        date: _time(j['date']) ?? DateTime.now(),
        status: AttendanceStatus.fromJson(j['status']),
        holidayName: _str(j['holidayName']),
        leaveName: j['leave'] is Map ? _str((j['leave'] as Map)['typeName']) : null,
        firstIn: _time(j['firstIn']),
        lastOut: _time(j['lastOut']),
        openIn: _bool(j['openIn']),
        workedMinutes: _int(j['workedMinutes']) ?? 0,
        lateMinutes: _int(j['lateMinutes']) ?? 0,
        earlyMinutes: _int(j['earlyMinutes']) ?? 0,
        missedOut: _bool(j['missedOut']),
        outsideSite: _bool(j['outsideSite']),
        manual: _bool(j['manual']),
        workedOnOffDay: _bool(j['workedOnOffDay']),
        note: _str(j['note']),
        markedBy: _str(j['markedBy']),
        punches: _list(j['punches']).map(Punch.fromJson).toList(),
        requests: _list(j['requests']).map(CorrectionRequest.fromJson).toList(),
        canRequestCorrection: _bool(j['canRequestCorrection']),
      );
}

class StatusCount {
  final AttendanceStatus status;
  final int count;
  const StatusCount(this.status, this.count);
}

class MonthInfo {
  final StaffHeader staff;
  final String month;
  final ShiftInfo? shift;
  final List<AttendanceDayInfo> days;
  final List<StatusCount> counts;
  final double paidDays;
  final int workedMinutes;
  final int lateDays;
  final int missedOutDays;

  const MonthInfo({
    required this.staff,
    required this.month,
    this.shift,
    this.days = const [],
    this.counts = const [],
    this.paidDays = 0,
    this.workedMinutes = 0,
    this.lateDays = 0,
    this.missedOutDays = 0,
  });

  factory MonthInfo.fromJson(Map<String, dynamic> j) {
    final summary = _map(j['summary']);
    return MonthInfo(
      staff: StaffHeader.fromJson(_map(j['staff'])),
      month: _str(j['month']) ?? '',
      shift: ShiftInfo.fromJson(j['shift']),
      days: _list(j['days']).map(AttendanceDayInfo.fromJson).toList(),
      counts: _list(summary['counts'])
          .map((c) {
            final s = AttendanceStatus.fromJson(c);
            return s == null ? null : StatusCount(s, _int(c['count']) ?? 0);
          })
          .whereType<StatusCount>()
          .toList(),
      paidDays: _double(summary['paidDays']) ?? 0,
      workedMinutes: _int(summary['workedMinutes']) ?? 0,
      lateDays: _int(summary['lateDays']) ?? 0,
      missedOutDays: _int(summary['missedOutDays']) ?? 0,
    );
  }
}

class DayDetail {
  final StaffHeader staff;
  final AttendanceDayInfo day;
  const DayDetail(this.staff, this.day);

  factory DayDetail.fromJson(Map<String, dynamic> j) =>
      DayDetail(StaffHeader.fromJson(_map(j['staff'])), AttendanceDayInfo.fromJson(j));
}

class BoardRow {
  final StaffHeader staff;
  final AttendanceStatus? status;
  final DateTime? firstIn;
  final DateTime? lastOut;
  final bool isIn;
  final int lateMinutes;
  final bool outsideSite;
  final bool manual;
  final Punch? lastPunch;

  const BoardRow({
    required this.staff,
    this.status,
    this.firstIn,
    this.lastOut,
    this.isIn = false,
    this.lateMinutes = 0,
    this.outsideSite = false,
    this.manual = false,
    this.lastPunch,
  });

  factory BoardRow.fromJson(Map<String, dynamic> j) => BoardRow(
        staff: StaffHeader.fromJson(j),
        status: AttendanceStatus.fromJson(j['status']),
        firstIn: _time(j['firstIn']),
        lastOut: _time(j['lastOut']),
        isIn: _bool(j['in']),
        lateMinutes: _int(j['lateMinutes']) ?? 0,
        outsideSite: _bool(j['outsideSite']),
        manual: _bool(j['manual']),
        lastPunch: j['lastPunch'] is Map ? Punch.fromJson(_map(j['lastPunch'])) : null,
      );
}

class BoardInfo {
  final DateTime? date;
  final Map<String, int> counts;
  final List<BoardRow> staff;
  final bool canMark;
  final bool canApprove;

  const BoardInfo({this.date, this.counts = const {}, this.staff = const [], this.canMark = false, this.canApprove = false});

  factory BoardInfo.fromJson(Map<String, dynamic> j) {
    final counts = <String, int>{};
    _map(j['counts']).forEach((k, v) => counts[k] = _int(v) ?? 0);
    return BoardInfo(
      date: _time(j['date']),
      counts: counts,
      staff: _list(j['staff']).map(BoardRow.fromJson).toList(),
      canMark: _bool(j['canMark']),
      canApprove: _bool(j['canApprove']),
    );
  }

  int count(String key) => counts[key] ?? 0;
}

class CorrectionRequest {
  final int? requestId;
  final int? staffId;
  final String? staffName;
  final String? employeeCode;
  final DateTime? workDate;
  final String? inTime;
  final String? outTime;
  final String reason;
  final String status;
  final String statusLabel;
  final String? color;
  final String? decisionNote;

  const CorrectionRequest({
    this.requestId,
    this.staffId,
    this.staffName,
    this.employeeCode,
    this.workDate,
    this.inTime,
    this.outTime,
    this.reason = '',
    this.status = 'PENDING',
    this.statusLabel = '',
    this.color,
    this.decisionNote,
  });

  factory CorrectionRequest.fromJson(Map<String, dynamic> j) => CorrectionRequest(
        requestId: _int(j['requestId']),
        staffId: _int(j['staffId']),
        staffName: _str(j['staffName']),
        employeeCode: _str(j['employeeCode']),
        workDate: _time(j['workDate']),
        inTime: _str(j['inTime']),
        outTime: _str(j['outTime']),
        reason: _str(j['reason']) ?? '',
        status: _str(j['status']) ?? 'PENDING',
        statusLabel: _str(j['statusLabel']) ?? '',
        color: _str(j['color']),
        decisionNote: _str(j['decisionNote']),
      );

  bool get pending => status == 'PENDING';
  String _short(String? t) => t == null || t.length < 5 ? (t ?? '-') : t.substring(0, 5);
  String get times => '${_short(inTime)} - ${_short(outTime)}';
}

class AttendanceSetup {
  final bool selfieRequired;
  final bool geofenceOn;
  final int autoCloseAfterMinutes;
  final List<ShiftInfo> shifts;
  final List<WorkSiteInfo> sites;
  final bool canEdit;

  const AttendanceSetup({
    this.selfieRequired = false,
    this.geofenceOn = true,
    this.autoCloseAfterMinutes = 240,
    this.shifts = const [],
    this.sites = const [],
    this.canEdit = false,
  });

  factory AttendanceSetup.fromJson(Map<String, dynamic> j) {
    final s = _map(j['settings']);
    return AttendanceSetup(
      selfieRequired: _bool(s['selfieRequired']),
      geofenceOn: s['geofenceOn'] != false,
      autoCloseAfterMinutes: _int(s['autoCloseAfterMinutes']) ?? 240,
      shifts: _list(j['shifts']).map(ShiftInfo.fromJson).whereType<ShiftInfo>().toList(),
      sites: _list(j['sites']).map(WorkSiteInfo.fromJson).toList(),
      canEdit: _bool(j['canEdit']),
    );
  }
}

class HolidayYear {
  final int year;
  final List<HolidayItem> holidays;
  final bool canEdit;
  final int added;

  const HolidayYear({required this.year, this.holidays = const [], this.canEdit = false, this.added = 0});

  factory HolidayYear.fromJson(Map<String, dynamic> j) => HolidayYear(
        year: _int(j['year']) ?? DateTime.now().year,
        holidays: _list(j['holidays']).map(HolidayItem.fromJson).whereType<HolidayItem>().toList(),
        canEdit: _bool(j['canEdit']),
        added: _int(j['added']) ?? 0,
      );
}

class MarkResult {
  final int marked;
  final List<String> skipped;
  const MarkResult(this.marked, this.skipped);

  factory MarkResult.fromJson(Map<String, dynamic> j) => MarkResult(
        _int(j['marked']) ?? 0,
        _list(j['skipped']).map((s) => '${s['name'] ?? s['staffId']}: ${s['reason'] ?? ''}').toList(),
      );
}
