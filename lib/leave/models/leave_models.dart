import 'package:flutter/material.dart';

import '../../attendance/models/attendance_models.dart' show hexColor;

/// Leave and comp off (HR phase S3) data as the server sends it. Names, labels and colours come
/// from the server (leave types and option lists), already in the user's language.

int? _int(dynamic v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}');
double? _double(dynamic v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}');
String? _str(dynamic v) => v == null || '$v'.isEmpty ? null : '$v';
bool _bool(dynamic v) => v == true;
DateTime? _date(dynamic v) => v == null ? null : DateTime.tryParse('$v');
Map<String, dynamic> _map(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
List<Map<String, dynamic>> _list(dynamic v) =>
    v is List ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : const [];

/// 1.0 -> "1", 1.5 -> "1.5".
String daysText(double? d) {
  final v = d ?? 0;
  return v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);
}

class LeaveBalance {
  final int leaveTypeId;
  final String code;
  final String name;
  final String short;
  final String? color;
  final bool paid;
  final bool unlimited;
  final bool compOff;
  final bool halfDayAllowed;
  final int? docAfterDays;
  final double accrued;
  final double carriedForward;
  final double taken;
  final double adjusted;
  final double earned;
  final double expired;
  final double pending;
  final double? balance;
  final double? available;
  final DateTime? nextExpiry;
  final double nextExpiryDays;
  final double? quotaPerYear;

  const LeaveBalance({
    required this.leaveTypeId,
    this.code = '',
    required this.name,
    this.short = '',
    this.color,
    this.paid = true,
    this.unlimited = false,
    this.compOff = false,
    this.halfDayAllowed = true,
    this.docAfterDays,
    this.accrued = 0,
    this.carriedForward = 0,
    this.taken = 0,
    this.adjusted = 0,
    this.earned = 0,
    this.expired = 0,
    this.pending = 0,
    this.balance,
    this.available,
    this.nextExpiry,
    this.nextExpiryDays = 0,
    this.quotaPerYear,
  });

  factory LeaveBalance.fromJson(Map<String, dynamic> j) => LeaveBalance(
        leaveTypeId: _int(j['leaveTypeId']) ?? 0,
        code: _str(j['code']) ?? '',
        name: _str(j['name']) ?? '-',
        short: _str(j['short']) ?? '',
        color: _str(j['color']),
        paid: j['paid'] != false,
        unlimited: _bool(j['unlimited']),
        compOff: _bool(j['compOff']),
        halfDayAllowed: j['halfDayAllowed'] != false,
        docAfterDays: _int(j['docAfterDays']),
        accrued: _double(j['accrued']) ?? 0,
        carriedForward: _double(j['carriedForward']) ?? 0,
        taken: _double(j['taken']) ?? 0,
        adjusted: _double(j['adjusted']) ?? 0,
        earned: _double(j['earned']) ?? 0,
        expired: _double(j['expired']) ?? 0,
        pending: _double(j['pending']) ?? 0,
        balance: _double(j['balance']),
        available: _double(j['available']),
        nextExpiry: _date(j['nextExpiry']),
        nextExpiryDays: _double(j['nextExpiryDays']) ?? 0,
        quotaPerYear: _double(j['quotaPerYear']),
      );

  Color get colour => hexColor(color, fallback: const Color(0xFF14B8A6));
}

class LeaveDate {
  final DateTime date;
  final double fraction;
  final double paid;
  const LeaveDate(this.date, this.fraction, this.paid);

  static List<LeaveDate> listOf(dynamic v) => _list(v)
      .map((e) => LeaveDate(_date(e['date']) ?? DateTime(2000), _double(e['fraction']) ?? 1, _double(e['paid']) ?? 0))
      .toList();
}

class LeaveRequestItem {
  final int requestId;
  final int? staffId;
  final String? staffName;
  final String? employeeCode;
  final int? leaveTypeId;
  final String typeName;
  final String typeShort;
  final String? typeColor;
  final DateTime? fromDate;
  final DateTime? toDate;
  final String dayPart;
  final String? dayPartLabel;
  final double days;
  final double paidDays;
  final double unpaidDays;
  final String? reason;
  final bool hasDocument;
  final String status;
  final String statusLabel;
  final String? statusColor;
  final String? decisionNote;
  final String? cancelReason;
  final String? decidedBy;
  final bool canCancel;
  final bool cancelNeedsApproval;
  final bool canDecide;
  final List<LeaveDate> dates;
  final LeaveBalance? balanceNow;

  const LeaveRequestItem({
    required this.requestId,
    this.staffId,
    this.staffName,
    this.employeeCode,
    this.leaveTypeId,
    this.typeName = '-',
    this.typeShort = '',
    this.typeColor,
    this.fromDate,
    this.toDate,
    this.dayPart = 'FULL',
    this.dayPartLabel,
    this.days = 0,
    this.paidDays = 0,
    this.unpaidDays = 0,
    this.reason,
    this.hasDocument = false,
    this.status = 'PENDING',
    this.statusLabel = '',
    this.statusColor,
    this.decisionNote,
    this.cancelReason,
    this.decidedBy,
    this.canCancel = false,
    this.cancelNeedsApproval = false,
    this.canDecide = false,
    this.dates = const [],
    this.balanceNow,
  });

  factory LeaveRequestItem.fromJson(Map<String, dynamic> j) => LeaveRequestItem(
        requestId: _int(j['requestId']) ?? 0,
        staffId: _int(j['staffId']),
        staffName: _str(j['staffName']),
        employeeCode: _str(j['employeeCode']),
        leaveTypeId: _int(j['leaveTypeId']),
        typeName: _str(j['typeName']) ?? '-',
        typeShort: _str(j['typeShort']) ?? '',
        typeColor: _str(j['typeColor']),
        fromDate: _date(j['fromDate']),
        toDate: _date(j['toDate']),
        dayPart: _str(j['dayPart']) ?? 'FULL',
        dayPartLabel: _str(j['dayPartLabel']),
        days: _double(j['days']) ?? 0,
        paidDays: _double(j['paidDays']) ?? 0,
        unpaidDays: _double(j['unpaidDays']) ?? 0,
        reason: _str(j['reason']),
        hasDocument: _bool(j['hasDocument']),
        status: _str(j['status']) ?? 'PENDING',
        statusLabel: _str(j['statusLabel']) ?? _str(j['status']) ?? '',
        statusColor: _str(j['statusColor']),
        decisionNote: _str(j['decisionNote']),
        cancelReason: _str(j['cancelReason']),
        decidedBy: _str(j['decidedBy']),
        canCancel: _bool(j['canCancel']),
        cancelNeedsApproval: _bool(j['cancelNeedsApproval']),
        canDecide: _bool(j['canDecide']),
        dates: LeaveDate.listOf(j['dates']),
        balanceNow: j['balanceNow'] is Map ? LeaveBalance.fromJson(_map(j['balanceNow'])) : null,
      );

  bool get pending => status == 'PENDING';
  bool get cancelWaiting => status == 'CANCEL_REQUESTED';
  bool get open => pending || cancelWaiting;
  bool get half => dayPart != 'FULL';
  Color get typeColour => hexColor(typeColor, fallback: const Color(0xFF14B8A6));
}

class LeaveHome {
  final int year;
  final List<LeaveBalance> balances;
  final List<LeaveRequestItem> requests;
  final bool canApprove;
  final bool canRead;
  final bool canConfig;

  const LeaveHome({
    this.year = 0,
    this.balances = const [],
    this.requests = const [],
    this.canApprove = false,
    this.canRead = false,
    this.canConfig = false,
  });

  factory LeaveHome.fromJson(Map<String, dynamic> j) => LeaveHome(
        year: _int(j['year']) ?? DateTime.now().year,
        balances: _list(j['balances']).map(LeaveBalance.fromJson).toList(),
        requests: _list(j['requests']).map(LeaveRequestItem.fromJson).toList(),
        canApprove: _bool(j['canApprove']),
        canRead: _bool(j['canRead']),
        canConfig: _bool(j['canConfig']),
      );

  int get waitingMine => requests.where((r) => r.open).length;
}

class LeavePreview {
  final double days;
  final double paidDays;
  final double unpaidDays;
  final double? availableBefore;
  final double? availableAfter;
  final bool docRequired;
  final List<DateTime> skippedOffDays;
  final List<LeaveDate> dates;
  final List<String> warnings;
  final LeaveBalance? balance;

  const LeavePreview({
    this.days = 0,
    this.paidDays = 0,
    this.unpaidDays = 0,
    this.availableBefore,
    this.availableAfter,
    this.docRequired = false,
    this.skippedOffDays = const [],
    this.dates = const [],
    this.warnings = const [],
    this.balance,
  });

  factory LeavePreview.fromJson(Map<String, dynamic> j) => LeavePreview(
        days: _double(j['days']) ?? 0,
        paidDays: _double(j['paidDays']) ?? 0,
        unpaidDays: _double(j['unpaidDays']) ?? 0,
        availableBefore: _double(j['availableBefore']),
        availableAfter: _double(j['availableAfter']),
        docRequired: _bool(j['docRequired']),
        skippedOffDays: (j['skippedOffDays'] is List ? j['skippedOffDays'] as List : const [])
            .map(_date)
            .whereType<DateTime>()
            .toList(),
        dates: LeaveDate.listOf(j['dates']),
        warnings: (j['warnings'] is List ? j['warnings'] as List : const []).map((e) => '$e').toList(),
        balance: j['balance'] is Map ? LeaveBalance.fromJson(_map(j['balance'])) : null,
      );
}

class LeaveTypeItem {
  final int leaveTypeId;
  final String code;
  final String name;
  final String? rawName;
  final String short;
  final String? color;
  final bool paid;
  final bool unlimited;
  final bool compOff;
  final String accrual;
  final String? accrualLabel;
  final double quotaPerYear;
  final int? daysWorkedPerLeave;
  final double carryForwardMax;
  final bool encashable;
  final bool halfDayAllowed;
  final int? docAfterDays;
  final String? gender;
  final List<String> employmentTypes;
  final bool countOffDays;
  final int? validityDays;
  final bool active;

  const LeaveTypeItem({
    required this.leaveTypeId,
    this.code = '',
    required this.name,
    this.rawName,
    this.short = '',
    this.color,
    this.paid = true,
    this.unlimited = false,
    this.compOff = false,
    this.accrual = 'YEARLY',
    this.accrualLabel,
    this.quotaPerYear = 0,
    this.daysWorkedPerLeave,
    this.carryForwardMax = 0,
    this.encashable = false,
    this.halfDayAllowed = true,
    this.docAfterDays,
    this.gender,
    this.employmentTypes = const [],
    this.countOffDays = false,
    this.validityDays,
    this.active = true,
  });

  factory LeaveTypeItem.fromJson(Map<String, dynamic> j) => LeaveTypeItem(
        leaveTypeId: _int(j['leaveTypeId']) ?? 0,
        code: _str(j['code']) ?? '',
        name: _str(j['name']) ?? '-',
        rawName: _str(j['rawName']),
        short: _str(j['short']) ?? '',
        color: _str(j['color']),
        paid: j['paid'] != false,
        unlimited: _bool(j['unlimited']),
        compOff: _bool(j['compOff']),
        accrual: _str(j['accrual']) ?? 'YEARLY',
        accrualLabel: _str(j['accrualLabel']),
        quotaPerYear: _double(j['quotaPerYear']) ?? 0,
        daysWorkedPerLeave: _int(j['daysWorkedPerLeave']),
        carryForwardMax: _double(j['carryForwardMax']) ?? 0,
        encashable: _bool(j['encashable']),
        halfDayAllowed: j['halfDayAllowed'] != false,
        docAfterDays: _int(j['docAfterDays']),
        gender: _str(j['gender']),
        employmentTypes: (j['employmentTypes'] is List ? j['employmentTypes'] as List : const []).map((e) => '$e').toList(),
        countOffDays: _bool(j['countOffDays']),
        validityDays: _int(j['validityDays']),
        active: j['active'] != false,
      );

  Color get colour => hexColor(color, fallback: const Color(0xFF14B8A6));
}

class LeaveTypes {
  final List<LeaveTypeItem> types;
  final bool canEdit;
  const LeaveTypes({this.types = const [], this.canEdit = false});

  factory LeaveTypes.fromJson(Map<String, dynamic> j) =>
      LeaveTypes(types: _list(j['types']).map(LeaveTypeItem.fromJson).toList(), canEdit: _bool(j['canEdit']));
}

class LedgerLine {
  final int? entryId;
  final DateTime? date;
  final String kind;
  final String kindLabel;
  final double days;
  final DateTime? expiresOn;
  final String? note;
  final String? by;

  const LedgerLine({this.entryId, this.date, this.kind = '', this.kindLabel = '', this.days = 0, this.expiresOn, this.note, this.by});

  factory LedgerLine.fromJson(Map<String, dynamic> j) => LedgerLine(
        entryId: _int(j['entryId']),
        date: _date(j['date']),
        kind: _str(j['kind']) ?? '',
        kindLabel: _str(j['kindLabel']) ?? _str(j['kind']) ?? '',
        days: _double(j['days']) ?? 0,
        expiresOn: _date(j['expiresOn']),
        note: _str(j['note']),
        by: _str(j['by']),
      );
}

class BalanceHistory {
  final LeaveBalance? balance;
  final List<LedgerLine> entries;
  const BalanceHistory({this.balance, this.entries = const []});

  factory BalanceHistory.fromJson(Map<String, dynamic> j) => BalanceHistory(
        balance: j['balance'] is Map ? LeaveBalance.fromJson(_map(j['balance'])) : null,
        entries: _list(j['entries']).map(LedgerLine.fromJson).toList(),
      );
}

class CompOffDay {
  final DateTime workDate;
  final double days;
  final int workedMinutes;
  const CompOffDay(this.workDate, this.days, this.workedMinutes);
}

class CompOffRequestItem {
  final int requestId;
  final int? staffId;
  final String? staffName;
  final DateTime? workDate;
  final double days;
  final String? reason;
  final String status;
  final String statusLabel;
  final String? statusColor;
  final DateTime? expiresOn;
  final String? decisionNote;
  final bool canCancel;

  const CompOffRequestItem({
    required this.requestId,
    this.staffId,
    this.staffName,
    this.workDate,
    this.days = 1,
    this.reason,
    this.status = 'PENDING',
    this.statusLabel = '',
    this.statusColor,
    this.expiresOn,
    this.decisionNote,
    this.canCancel = false,
  });

  factory CompOffRequestItem.fromJson(Map<String, dynamic> j) => CompOffRequestItem(
        requestId: _int(j['requestId']) ?? 0,
        staffId: _int(j['staffId']),
        staffName: _str(j['staffName']),
        workDate: _date(j['workDate']),
        days: _double(j['days']) ?? 1,
        reason: _str(j['reason']),
        status: _str(j['status']) ?? 'PENDING',
        statusLabel: _str(j['statusLabel']) ?? '',
        statusColor: _str(j['statusColor']),
        expiresOn: _date(j['expiresOn']),
        decisionNote: _str(j['decisionNote']),
        canCancel: _bool(j['canCancel']),
      );

  bool get pending => status == 'PENDING';
}

class CompOffMine {
  final bool enabled;
  final int? validityDays;
  final List<CompOffDay> eligible;
  final List<CompOffRequestItem> requests;
  const CompOffMine({this.enabled = false, this.validityDays, this.eligible = const [], this.requests = const []});

  factory CompOffMine.fromJson(Map<String, dynamic> j) => CompOffMine(
        enabled: _bool(j['enabled']),
        validityDays: _int(j['validityDays']),
        eligible: _list(j['eligible'])
            .map((e) => CompOffDay(_date(e['workDate']) ?? DateTime(2000), _double(e['days']) ?? 1, _int(e['workedMinutes']) ?? 0))
            .toList(),
        requests: _list(j['requests']).map(CompOffRequestItem.fromJson).toList(),
      );
}

class CalendarHoliday {
  final DateTime date;
  final String name;
  const CalendarHoliday(this.date, this.name);
}

class LeaveCalendar {
  final String month;
  final List<LeaveRequestItem> requests;
  final Map<String, int> onLeave;
  final List<CalendarHoliday> holidays;
  final bool team;

  const LeaveCalendar({this.month = '', this.requests = const [], this.onLeave = const {}, this.holidays = const [], this.team = false});

  factory LeaveCalendar.fromJson(Map<String, dynamic> j) => LeaveCalendar(
        month: _str(j['month']) ?? '',
        requests: _list(j['requests']).map(LeaveRequestItem.fromJson).toList(),
        onLeave: {for (final d in _list(j['days'])) '${d['date']}': _int(d['onLeave']) ?? 0},
        holidays: _list(j['holidays'])
            .map((h) => CalendarHoliday(_date(h['date']) ?? DateTime(2000), _str(h['name']) ?? '-'))
            .toList(),
        team: _bool(j['team']),
      );
}
