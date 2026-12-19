import 'package:cargo_setu/attendance/models/attendance_models.dart' show dayKey;
import 'package:cargo_setu/attendance/services/attendance_service.dart' show AttendanceApiException, AttendanceService;
import 'package:cargo_setu/network/api_request.dart';
import 'package:cargo_setu/util/url_const.dart';
import 'package:dio/dio.dart';
import 'package:get/get.dart' show Trans;

import '../models/leave_models.dart';

/// A document picked for a leave request (photo or PDF).
class LeaveDocument {
  final List<int> bytes;
  final String fileName;
  const LeaveDocument(this.bytes, this.fileName);

  bool get isPdf => fileName.toLowerCase().endsWith('.pdf');
}

/// Leave and comp off calls (HR phase S3).
class LeaveService {
  LeaveService({ApiRequest? api}) : _apiOverride = api;

  final ApiRequest? _apiOverride;
  ApiRequest get _api => _apiOverride ?? ApiRequest();

  static String messageOf(Object e, {String? fallback}) => AttendanceService.messageOf(e, fallback: fallback);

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

  List<Map<String, dynamic>> _rows(dynamic v, String key) {
    final m = _map(v);
    final l = m[key];
    return l is List ? l.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : const [];
  }

  // ─── My leave ─────────────────────────────────────────

  Future<LeaveHome> me() async => LeaveHome.fromJson(_map(_body(await _api.get(url: Urls.leaveMe))));

  Future<List<LeaveBalance>> balances({int? staffId, int? year}) async {
    final r = await _api.get(url: Urls.leaveBalances, queryParams: {
      if (staffId != null) 'staffId': staffId,
      if (year != null) 'year': year,
    });
    return _rows(_body(r), 'balances').map(LeaveBalance.fromJson).toList();
  }

  Future<BalanceHistory> history(int leaveTypeId, {int? staffId, int? year}) async {
    final r = await _api.get(url: Urls.leaveHistory(leaveTypeId), queryParams: {
      if (staffId != null) 'staffId': staffId,
      if (year != null) 'year': year,
    });
    return BalanceHistory.fromJson(_map(_body(r)));
  }

  Future<void> adjust({required int staffId, required int leaveTypeId, required double days, required String note, int? year}) async {
    _body(await _api.post(url: Urls.leaveAdjust, data: {
      'staffId': staffId,
      'leaveTypeId': leaveTypeId,
      'days': days,
      'note': note.trim(),
      if (year != null) 'year': year,
    }));
  }

  // ─── Apply ────────────────────────────────────────────

  Map<String, dynamic> _input(int leaveTypeId, DateTime from, DateTime? to, String dayPart) => {
        'leaveTypeId': leaveTypeId,
        'fromDate': dayKey(from),
        'toDate': dayKey(to ?? from),
        'dayPart': dayPart,
      };

  Future<LeavePreview> preview({required int leaveTypeId, required DateTime from, DateTime? to, String dayPart = 'FULL'}) async {
    final r = await _api.post(url: Urls.leavePreview, data: _input(leaveTypeId, from, to, dayPart));
    return LeavePreview.fromJson(_map(_body(r)));
  }

  Future<LeaveRequestItem> apply({
    required int leaveTypeId,
    required DateTime from,
    DateTime? to,
    String dayPart = 'FULL',
    required String reason,
    bool acceptUnpaid = false,
    LeaveDocument? document,
  }) async {
    final fields = {
      ..._input(leaveTypeId, from, to, dayPart),
      'reason': reason.trim(),
      'acceptUnpaid': acceptUnpaid,
      if (document != null)
        'document': MultipartFile.fromBytes(
          document.bytes,
          filename: document.fileName,
          contentType: document.isPdf ? DioMediaType('application', 'pdf') : DioMediaType('image', 'jpeg'),
        ),
    };
    final r = await _api.postMultipart(url: Urls.leaveRequests, data: FormData.fromMap(fields));
    return LeaveRequestItem.fromJson(_map(_body(r)));
  }

  // ─── Requests ─────────────────────────────────────────

  /// Requests and how many are waiting. [mine] = my own, else the ones I may decide.
  Future<(List<LeaveRequestItem>, int)> requests({required bool mine, String? status}) async {
    final r = await _api.get(url: Urls.leaveRequests, queryParams: {'mine': mine, if (status != null) 'status': status});
    final data = _body(r);
    return (_rows(data, 'requests').map(LeaveRequestItem.fromJson).toList(), (_map(data)['waiting'] as num?)?.toInt() ?? 0);
  }

  Future<LeaveRequestItem> request(int id) async =>
      LeaveRequestItem.fromJson(_map(_body(await _api.get(url: Urls.leaveRequest(id)))));

  Future<LeaveRequestItem> _action(int id, String action, Map<String, dynamic> data) async =>
      LeaveRequestItem.fromJson(_map(_body(await _api.post(url: Urls.leaveRequestAction(id, action), data: data))));

  Future<LeaveRequestItem> approve(int id, {String? note}) => _action(id, 'approve', {'note': note});
  Future<LeaveRequestItem> reject(int id, {required String note}) => _action(id, 'reject', {'note': note});
  Future<LeaveRequestItem> cancel(int id, {String? reason}) => _action(id, 'cancel', {'reason': reason});
  Future<LeaveRequestItem> approveCancel(int id, {String? note}) => _action(id, 'cancel/approve', {'note': note});
  Future<LeaveRequestItem> rejectCancel(int id, {String? note}) => _action(id, 'cancel/reject', {'note': note});

  /// The attached document's bytes.
  Future<List<int>> document(int id) async {
    final r = await _api.get<List<int>>(url: Urls.leaveDocument(id), responseType: ResponseType.bytes);
    return r.data ?? const [];
  }

  Future<LeaveCalendar> calendar(DateTime month) async {
    final m = '${month.year}-${month.month.toString().padLeft(2, '0')}';
    return LeaveCalendar.fromJson(_map(_body(await _api.get(url: Urls.leaveCalendar, queryParams: {'month': m}))));
  }

  // ─── Leave types ──────────────────────────────────────

  Future<LeaveTypes> types() async => LeaveTypes.fromJson(_map(_body(await _api.get(url: Urls.leaveTypes))));

  Future<LeaveTypeItem> saveType(int? id, Map<String, dynamic> data) async {
    final r = id == null ? await _api.post(url: Urls.leaveTypes, data: data) : await _api.put(url: Urls.leaveType(id), data: data);
    return LeaveTypeItem.fromJson(_map(_body(r)));
  }

  // ─── Comp off ─────────────────────────────────────────

  Future<CompOffMine> compOffMine() async => CompOffMine.fromJson(_map(_body(await _api.get(url: Urls.compOffMe))));

  Future<void> askCompOff(DateTime workDate, {String? reason}) async =>
      _body(await _api.post(url: Urls.compOff, data: {'workDate': dayKey(workDate), 'reason': reason}));

  Future<(List<CompOffRequestItem>, int)> compOffRequests({String? status}) async {
    final r = await _api.get(url: Urls.compOff, queryParams: {if (status != null) 'status': status});
    final data = _body(r);
    return (_rows(data, 'requests').map(CompOffRequestItem.fromJson).toList(), (_map(data)['waiting'] as num?)?.toInt() ?? 0);
  }

  Future<void> approveCompOff(int id, {String? note}) async =>
      _body(await _api.post(url: Urls.compOffAction(id, 'approve'), data: {'note': note}));

  Future<void> rejectCompOff(int id, {required String note}) async =>
      _body(await _api.post(url: Urls.compOffAction(id, 'reject'), data: {'note': note}));

  Future<void> cancelCompOff(int id) async => _body(await _api.post(url: Urls.compOffAction(id, 'cancel')));
}
