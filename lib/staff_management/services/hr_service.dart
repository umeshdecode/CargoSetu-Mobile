import 'dart:io';

import 'package:cargo_setu/network/api_request.dart';
import 'package:cargo_setu/profile/model/staff_model.dart';
import 'package:cargo_setu/util/url_const.dart';
import 'package:dio/dio.dart';
import 'package:get/get.dart' show Trans;

import '../models/hr_models.dart';

/// Thrown when the server answers with an error inside a 200 body.
class HrApiException implements Exception {
  final String message;
  HrApiException(this.message);
  @override
  String toString() => message;
}

/// Staff HR and role calls (HR phase S1). Staff CRUD stays in [StaffService].
class HrService {
  final ApiRequest _api = ApiRequest();

  /// Human message for any error from these calls.
  static String messageOf(Object e, {String? fallback}) {
    if (e is HrApiException) return e.message;
    return ApiRequest.formatErrorMessage(e, defaultMessage: fallback ?? 'Something went wrong. Please try again.'.tr);
  }

  /// Body of a GenericDataDTO answer; throws its message when responseCode says it failed.
  dynamic _body(Response response, {String key = 'data'}) {
    final body = response.data;
    if (body is Map) {
      final code = body['responseCode'];
      if (code is num && code >= 400) {
        throw HrApiException(
          (body['responseMessege'] ?? body['responseMessage'] ?? 'Something went wrong. Please try again.'.tr)
              .toString(),
        );
      }
      return body[key] ?? (key == 'data' ? body['dataList'] : body['data']);
    }
    return body;
  }

  Map<String, dynamic> _map(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

  List<Map<String, dynamic>> _list(dynamic v) =>
      v is List ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : const [];

  // ─── ME ───────────────────────────────────────────────

  Future<MyAccess> myAccess() async {
    final r = await _api.get(url: Urls.myAccess);
    return MyAccess.fromJson(_map(_body(r)));
  }

  // ─── STAFF ────────────────────────────────────────────

  Future<StaffModel> staff(int staffId) async {
    final r = await _api.get(url: Urls.staffById(staffId));
    return StaffModel.fromJson(_map(_body(r)));
  }

  /// Marks the person as left. Their login stops working at once.
  Future<StaffModel> exit(int staffId, {required DateTime exitDate, required String exitReason, String? note}) async {
    final r = await _api.post(
      url: Urls.staffExit(staffId),
      data: {
        'exitDate': _day(exitDate),
        'exitReason': exitReason,
        if (note != null && note.trim().isNotEmpty) 'exitNote': note.trim(),
      },
    );
    return StaffModel.fromJson(_map(_body(r)));
  }

  Future<StaffModel> rejoin(int staffId) async {
    final r = await _api.post(url: Urls.staffRejoin(staffId));
    return StaffModel.fromJson(_map(_body(r)));
  }

  Future<void> makeOwner(int staffId) async {
    final r = await _api.post(url: Urls.staffMakeOwner(staffId));
    _body(r);
  }

  // ─── DOCUMENTS ────────────────────────────────────────

  Future<List<StaffDocument>> documents(int staffId) async {
    final r = await _api.get(url: Urls.staffDocuments(staffId));
    return _list(_body(r, key: 'dataList')).map(StaffDocument.fromJson).toList();
  }

  Future<void> addDocument(
    int staffId, {
    required String docType,
    String? docNumber,
    DateTime? expiryDate,
    String? note,
    List<int>? bytes,
    String? fileName,
  }) async {
    final form = FormData.fromMap({
      'docType': docType,
      if (docNumber != null && docNumber.trim().isNotEmpty) 'docNumber': docNumber.trim(),
      if (expiryDate != null) 'expiryDate': _day(expiryDate),
      if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      if (bytes != null)
        'file': MultipartFile.fromBytes(bytes, filename: fileName ?? 'document', contentType: _mediaType(fileName)),
    });
    final r = await _api.postMultipart(url: Urls.staffDocuments(staffId), data: form);
    _body(r);
  }

  Future<void> deleteDocument(int documentId) async {
    final r = await _api.delete(url: Urls.staffDocument(documentId));
    _body(r);
  }

  /// Downloads the document file into the app's temp folder and answers its path.
  Future<String> downloadDocument(StaffDocument doc) async {
    final r = await _api.get<List<int>>(
      url: Urls.staffDocumentContent(doc.documentId),
      responseType: ResponseType.bytes,
    );
    final dir = Directory('${Directory.systemTemp.path}/staff-docs');
    if (!await dir.exists()) await dir.create(recursive: true);
    final safe = (doc.fileName ?? 'document-${doc.documentId}').replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final file = File('${dir.path}/${doc.documentId}_$safe');
    await file.writeAsBytes(r.data ?? const []);
    return file.path;
  }

  // ─── ROLES ────────────────────────────────────────────

  Future<List<RoleView>> roles() async {
    final r = await _api.get(url: Urls.roles);
    return _list(_body(r, key: 'dataList')).map(RoleView.fromJson).toList();
  }

  Future<RoleView> role(int roleId) async {
    final r = await _api.get(url: Urls.roleById(roleId));
    return RoleView.fromJson(_map(_body(r)));
  }

  Future<PermissionCatalog> catalog() async {
    final r = await _api.get(url: Urls.permissionCatalog);
    return PermissionCatalog.fromJson(_map(_body(r)));
  }

  Future<List<RoleTemplate>> templates() async {
    final r = await _api.get(url: Urls.roleTemplates);
    return _list(_body(r, key: 'dataList')).map(RoleTemplate.fromJson).toList();
  }

  /// Creates a company role from a ready-made template and answers it.
  Future<RoleView> applyTemplate(String code) async {
    final r = await _api.post(url: Urls.applyRoleTemplate(code));
    return RoleView.fromJson(_map(_body(r)));
  }

  /// Creates ([roleId] null) or updates a role with its permissions and their scopes.
  Future<void> saveRole({
    int? roleId,
    required String roleName,
    String? description,
    required Map<int, String> scopes,
  }) async {
    final data = {
      if (roleId != null) 'roleId': roleId,
      if (roleId != null) 'rolesId': roleId,
      'roleName': roleName.trim(),
      'description': description?.trim() ?? '',
      'permissionIds': scopes.keys.toList(),
      'permissionScopes': scopes.map((k, v) => MapEntry(k.toString(), v)),
    };
    final r = roleId == null
        ? await _api.post(url: Urls.roles, data: data)
        : await _api.put(url: Urls.roles, data: data);
    _body(r);
  }

  Future<void> deleteRole(int roleId) async {
    final r = await _api.delete(url: Urls.roleById(roleId));
    _body(r);
  }

  static DioMediaType? _mediaType(String? fileName) {
    final ext = (fileName ?? '').split('.').last.toLowerCase();
    return switch (ext) {
      'pdf' => DioMediaType('application', 'pdf'),
      'png' => DioMediaType('image', 'png'),
      'webp' => DioMediaType('image', 'webp'),
      'jpg' || 'jpeg' => DioMediaType('image', 'jpeg'),
      _ => null,
    };
  }

  static String _day(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
