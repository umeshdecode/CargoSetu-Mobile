import 'dart:convert';
import 'dart:math';

import 'package:cargo_setu/network/api_request.dart';
import 'package:cargo_setu/util/url_const.dart';
import 'package:dio/dio.dart';
import 'package:get/get.dart' show Trans;
import 'package:get_storage/get_storage.dart';

import '../models/attendance_models.dart';

/// Thrown when the server answers with an error inside the body.
class AttendanceApiException implements Exception {
  final String message;
  AttendanceApiException(this.message);
  @override
  String toString() => message;
}

/// What the app knows about a punch before sending it.
class PunchDraft {
  final String type;
  final double latitude;
  final double longitude;
  final double? accuracy;
  final String? address;
  final bool mocked;
  final DateTime deviceTime;
  final String clientId;
  final List<int>? selfie;

  PunchDraft({
    required this.type,
    required this.latitude,
    required this.longitude,
    this.accuracy,
    this.address,
    this.mocked = false,
    DateTime? deviceTime,
    String? clientId,
    this.selfie,
  })  : deviceTime = deviceTime ?? DateTime.now(),
        clientId = clientId ?? newClientId();

  static String newClientId() {
    final r = Random();
    return '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}-${r.nextInt(1 << 30).toRadixString(36)}';
  }

  Map<String, dynamic> toJson() => {
        'type': type,
        'latitude': latitude,
        'longitude': longitude,
        'accuracy': accuracy,
        'address': address,
        'mocked': mocked,
        'deviceTime': deviceTime.toUtc().toIso8601String(),
        'clientId': clientId,
        if (selfie != null) 'selfie': base64Encode(selfie!),
      };

  factory PunchDraft.fromJson(Map<String, dynamic> j) => PunchDraft(
        type: '${j['type']}',
        latitude: (j['latitude'] as num).toDouble(),
        longitude: (j['longitude'] as num).toDouble(),
        accuracy: (j['accuracy'] as num?)?.toDouble(),
        address: j['address'] as String?,
        mocked: j['mocked'] == true,
        deviceTime: DateTime.tryParse('${j['deviceTime']}')?.toLocal(),
        clientId: j['clientId'] as String?,
        selfie: j['selfie'] is String ? base64Decode(j['selfie'] as String) : null,
      );
}

/// Attendance and holiday calls (HR phase S2), plus the offline punch queue.
class AttendanceService {
  AttendanceService({ApiRequest? api, GetStorage? storage})
      : _apiOverride = api,
        _storageOverride = storage;

  final ApiRequest? _apiOverride;
  final GetStorage? _storageOverride;
  ApiRequest get _api => _apiOverride ?? ApiRequest();
  GetStorage get _box => _storageOverride ?? GetStorage();

  static const _queueKey = 'attendance_punch_queue';

  static String messageOf(Object e, {String? fallback}) {
    if (e is AttendanceApiException) return e.message;
    return ApiRequest.formatErrorMessage(e, defaultMessage: fallback ?? 'Something went wrong. Please try again.'.tr);
  }

  /// True when the phone could not reach the server at all (no answer).
  static bool isOffline(Object e) =>
      e is DioException &&
      e.response == null &&
      (e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.sendTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.unknown);

  dynamic _body(Response response) {
    final body = response.data;
    if (body is Map) {
      final code = body['responseCode'];
      if (code is num && code >= 400) {
        throw AttendanceApiException(
          (body['responseMessege'] ?? body['responseMessage'] ?? 'Something went wrong. Please try again.'.tr).toString(),
        );
      }
      return body['data'];
    }
    return body;
  }

  Map<String, dynamic> _map(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

  static String _day(DateTime d) => dayKey(d);

  // ─── Punch ────────────────────────────────────────────

  Future<TodayInfo> today() async => TodayInfo.fromJson(_map(_body(await _api.get(url: Urls.attendanceToday))));

  Future<TodayInfo> punch(PunchDraft d, {bool offline = false}) async {
    final form = FormData.fromMap({
      'type': d.type,
      'latitude': d.latitude,
      'longitude': d.longitude,
      if (d.accuracy != null) 'accuracy': d.accuracy,
      if (d.address != null && d.address!.isNotEmpty) 'address': d.address,
      'mocked': d.mocked,
      'clientId': d.clientId,
      if (offline) 'offline': true,
      if (offline) 'deviceTime': d.deviceTime.toUtc().toIso8601String(),
      if (d.selfie != null)
        'selfie': MultipartFile.fromBytes(d.selfie!, filename: 'selfie.jpg', contentType: DioMediaType('image', 'jpeg')),
    });
    final r = await _api.postMultipart(url: Urls.attendancePunch, data: form);
    return TodayInfo.fromJson(_map(_body(r)));
  }

  // ─── Offline queue ────────────────────────────────────

  List<PunchDraft> queued() {
    final raw = _box.read(_queueKey);
    if (raw is! List) return [];
    return raw.whereType<Map>().map((m) => PunchDraft.fromJson(Map<String, dynamic>.from(m))).toList();
  }

  Future<void> enqueue(PunchDraft d) async {
    final list = (_box.read(_queueKey) as List?)?.toList() ?? [];
    list.add(d.toJson());
    await _box.write(_queueKey, list);
  }

  Future<void> _saveQueue(List<PunchDraft> items) => _box.write(_queueKey, items.map((e) => e.toJson()).toList());

  /// Sends saved punches oldest first. Stops at the first one that cannot reach the server;
  /// drops ones the server refuses (and answers their messages).
  Future<List<String>> flushQueue() async {
    final items = queued();
    if (items.isEmpty) return const [];
    final refused = <String>[];
    final left = List<PunchDraft>.from(items);
    for (final d in items) {
      try {
        await punch(d, offline: true);
        left.remove(d);
      } catch (e) {
        if (isOffline(e)) break;
        refused.add(messageOf(e));
        left.remove(d);
      }
    }
    await _saveQueue(left);
    return refused;
  }

  // ─── Calendar and day ─────────────────────────────────

  Future<MonthInfo> month({int? staffId, required DateTime month}) async {
    final m = '${month.year}-${month.month.toString().padLeft(2, '0')}';
    final r = await _api.get(url: Urls.attendanceMonth, queryParams: {'month': m, if (staffId != null) 'staffId': staffId});
    return MonthInfo.fromJson(_map(_body(r)));
  }

  Future<DayDetail> day({int? staffId, required DateTime date}) async {
    final r = await _api.get(url: Urls.attendanceDay, queryParams: {'date': _day(date), if (staffId != null) 'staffId': staffId});
    return DayDetail.fromJson(_map(_body(r)));
  }

  Future<BoardInfo> board({DateTime? date}) async {
    final r = await _api.get(url: Urls.attendanceBoard, queryParams: {if (date != null) 'date': _day(date)});
    return BoardInfo.fromJson(_map(_body(r)));
  }

  Future<MarkResult> mark({
    required DateTime date,
    required String status,
    required List<int> staffIds,
    String? note,
    double? latitude,
    double? longitude,
  }) async {
    final r = await _api.post(url: Urls.attendanceMark, data: {
      'date': _day(date),
      'status': status,
      'staffIds': staffIds,
      if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
    });
    return MarkResult.fromJson(_map(_body(r)));
  }

  // ─── Corrections ──────────────────────────────────────

  Future<void> askCorrection({required DateTime date, String? inTime, String? outTime, required String reason}) async {
    final r = await _api.post(url: Urls.attendanceRequests, data: {
      'workDate': _day(date),
      if (inTime != null) 'inTime': inTime,
      if (outTime != null) 'outTime': outTime,
      'reason': reason.trim(),
    });
    _body(r);
  }

  /// Requests and the number still pending.
  Future<(List<CorrectionRequest>, int)> requests({required bool mine, String? status}) async {
    final r = await _api.get(url: Urls.attendanceRequests, queryParams: {'mine': mine, if (status != null) 'status': status});
    final m = _map(_body(r));
    final list = (m['requests'] is List)
        ? (m['requests'] as List).whereType<Map>().map((e) => CorrectionRequest.fromJson(Map<String, dynamic>.from(e))).toList()
        : <CorrectionRequest>[];
    return (list, (m['pending'] as num?)?.toInt() ?? 0);
  }

  Future<void> approve(int requestId, {String? note}) async =>
      _body(await _api.post(url: Urls.attendanceRequestAction(requestId, 'approve'), data: {'note': note}));

  Future<void> reject(int requestId, {String? note}) async =>
      _body(await _api.post(url: Urls.attendanceRequestAction(requestId, 'reject'), data: {'note': note}));

  Future<void> cancel(int requestId) async => _body(await _api.post(url: Urls.attendanceRequestAction(requestId, 'cancel')));

  // ─── Settings, shifts, sites ──────────────────────────

  Future<AttendanceSetup> setup() async => AttendanceSetup.fromJson(_map(_body(await _api.get(url: Urls.attendanceSettings))));

  Future<AttendanceSetup> saveSettings({bool? selfieRequired, bool? geofenceOn, int? autoCloseAfterMinutes}) async {
    final r = await _api.put(url: Urls.attendanceSettings, data: {
      if (selfieRequired != null) 'selfieRequired': selfieRequired,
      if (geofenceOn != null) 'geofenceOn': geofenceOn,
      if (autoCloseAfterMinutes != null) 'autoCloseAfterMinutes': autoCloseAfterMinutes,
    });
    return AttendanceSetup.fromJson(_map(_body(r)));
  }

  Future<AttendanceSetup> saveShift(int? shiftId, Map<String, dynamic> data) async {
    final r = shiftId == null
        ? await _api.post(url: Urls.attendanceShifts, data: data)
        : await _api.put(url: Urls.attendanceShift(shiftId), data: data);
    return AttendanceSetup.fromJson(_map(_body(r)));
  }

  Future<AttendanceSetup> deleteShift(int shiftId) async =>
      AttendanceSetup.fromJson(_map(_body(await _api.delete(url: Urls.attendanceShift(shiftId)))));

  Future<AttendanceSetup> saveSite(int? siteId, Map<String, dynamic> data) async {
    final r = siteId == null
        ? await _api.post(url: Urls.attendanceSites, data: data)
        : await _api.put(url: Urls.attendanceSite(siteId), data: data);
    return AttendanceSetup.fromJson(_map(_body(r)));
  }

  Future<AttendanceSetup> deleteSite(int siteId) async =>
      AttendanceSetup.fromJson(_map(_body(await _api.delete(url: Urls.attendanceSite(siteId)))));

  // ─── Holidays ─────────────────────────────────────────

  Future<HolidayYear> holidays(int year) async =>
      HolidayYear.fromJson(_map(_body(await _api.get(url: Urls.holidays, queryParams: {'year': year}))));

  Future<void> saveHoliday(int? holidayId, {required DateTime date, required String name, required String type}) async {
    final data = {'date': _day(date), 'name': name.trim(), 'type': type};
    final r = holidayId == null
        ? await _api.post(url: Urls.holidays, data: data)
        : await _api.put(url: Urls.holiday(holidayId), data: data);
    _body(r);
  }

  Future<void> deleteHoliday(int holidayId) async => _body(await _api.delete(url: Urls.holiday(holidayId)));

  Future<HolidayYear> copyHolidays(int fromYear, int toYear) async {
    final r = await _api.post(url: Urls.holidaysCopy, data: {'fromYear': fromYear, 'toYear': toYear});
    return HolidayYear.fromJson(_map(_body(r)));
  }
}
