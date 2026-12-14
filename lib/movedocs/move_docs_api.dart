import 'dart:convert';
import 'dart:typed_data';

import 'package:cargo_setu/lr/services/lr_api.dart' show LrApiException;
import 'package:cargo_setu/network/api_request.dart';
import 'package:cargo_setu/util/url_const.dart';
import 'package:dio/dio.dart';

import 'move_docs_model.dart';
import 'package:get/get.dart' show Trans;

/// Goods declaration, vehicle condition report and survey link endpoints (Phase G4c).
class MoveDocsApi {
  ApiRequest get _api => ApiRequest();

  static String messageOf(Object e) => e is LrApiException ? e.message : ApiRequest.formatErrorMessage(e);

  dynamic _data(Response response) {
    final body = response.data;
    if (body is! Map) throw LrApiException('Unexpected response from server.'.tr);
    final map = Map<String, dynamic>.from(body);
    final code = map['responseCode'];
    if (code != null && code != 200) {
      throw LrApiException((map['responseMessege'] ?? map['responseMessage'] ?? 'Request failed.'.tr).toString());
    }
    return map['data'];
  }

  Map<String, dynamic> _map(Response r) {
    final d = _data(r);
    if (d is! Map) throw LrApiException('Unexpected response from server.'.tr);
    return Map<String, dynamic>.from(d);
  }

  List<Map<String, dynamic>> _list(Response r) =>
      (_data(r) as List? ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();

  MultipartFile _json(Map<String, dynamic> m) => MultipartFile.fromString(jsonEncode(m), contentType: DioMediaType('application', 'json'));

  MultipartFile _png(Uint8List bytes, String name) =>
      MultipartFile.fromBytes(bytes, filename: '$name.png', contentType: DioMediaType('image', 'png'));

  // ── Goods declaration ───────────────────────────────────────────

  Future<List<GoodsDeclaration>> declarations(int shiftId) async =>
      _list(await _api.get(url: Urls.shiftingDoc(shiftId, 'goods-declaration'))).map(GoodsDeclaration.fromJson).toList();

  Future<GoodsDeclaration> declarationDraft(int shiftId) async =>
      GoodsDeclaration.fromJson(_map(await _api.get(url: '${Urls.shiftingDoc(shiftId, 'goods-declaration')}/draft')));

  Future<GoodsDeclaration> declaration(String uuid) async =>
      GoodsDeclaration.fromJson(_map(await _api.get(url: '${Urls.goodsDeclarations}/$uuid')));

  Future<GoodsDeclaration> createDeclaration(int shiftId, GoodsDeclaration d, {Uint8List? signaturePng}) async {
    final form = FormData.fromMap({
      'declaration': _json(d.toJson()),
      if (signaturePng != null) 'signature': _png(signaturePng, 'signature'),
    });
    return GoodsDeclaration.fromJson(_map(await _api.postMultipart(
      url: Urls.shiftingDoc(shiftId, 'goods-declaration'),
      data: form,
      sendTimeout: const Duration(minutes: 2),
      receiveTimeout: const Duration(minutes: 2),
    )));
  }

  Future<GoodsDeclaration> cancelDeclaration(String uuid, String? note) async =>
      GoodsDeclaration.fromJson(_map(await _api.post(url: '${Urls.goodsDeclarations}/$uuid/cancel', data: {'note': note})));

  Future<List<int>> declarationPdf(String uuid) => _pdf('${Urls.goodsDeclarations}/$uuid/pdf', 'Declaration');

  // ── Vehicle condition report ────────────────────────────────────

  Future<List<VehicleReport>> vehicleReports({int? shiftId, String? lrUuid}) async => _list(await _api.get(
        url: Urls.vehicleReports,
        queryParams: {if (shiftId != null) 'shiftingId': shiftId, if (lrUuid != null) 'lrUuid': lrUuid},
      )).map(VehicleReport.fromJson).toList();

  Future<VehicleReport> vehicleReport(String uuid) async => VehicleReport.fromJson(_map(await _api.get(url: '${Urls.vehicleReports}/$uuid')));

  Future<VehicleReport> createVehicleReport(VehicleReport r,
      {List<String> photoPaths = const [], List<String?> captions = const [], Uint8List? customerSignature, Uint8List? staffSignature}) async {
    final form = FormData();
    form.files.add(MapEntry('report', _json(r.toJson(captions: captions))));
    for (var i = 0; i < photoPaths.length; i++) {
      form.files.add(MapEntry('photos',
          await MultipartFile.fromFile(photoPaths[i], filename: 'photo_${i + 1}.jpg', contentType: DioMediaType('image', 'jpeg'))));
    }
    if (customerSignature != null) form.files.add(MapEntry('customerSignature', _png(customerSignature, 'customer')));
    if (staffSignature != null) form.files.add(MapEntry('staffSignature', _png(staffSignature, 'staff')));
    return VehicleReport.fromJson(_map(await _api.postMultipart(
      url: Urls.vehicleReports,
      data: form,
      sendTimeout: const Duration(minutes: 3),
      receiveTimeout: const Duration(minutes: 2),
    )));
  }

  Future<VehicleReport> cancelVehicleReport(String uuid, String? note) async =>
      VehicleReport.fromJson(_map(await _api.post(url: '${Urls.vehicleReports}/$uuid/cancel', data: {'note': note})));

  /// Photo by position, or "customer" / "staff" for a signature.
  String vehicleImageUrl(String uuid, String which) => '${Urls.vehicleReports}/$uuid/image/$which';

  Future<Uint8List> vehicleImage(String uuid, String which) async {
    final r = await _api.get<List<int>>(url: vehicleImageUrl(uuid, which), responseType: ResponseType.bytes);
    final data = r.data;
    if (r.statusCode != 200 || data == null || data.isEmpty) throw LrApiException('Image not found.'.tr);
    return Uint8List.fromList(data);
  }

  Future<List<int>> vehicleReportPdf(String uuid) => _pdf('${Urls.vehicleReports}/$uuid/pdf', 'Vehicle report');

  // ── Survey links ────────────────────────────────────────────────

  Future<List<SurveyLink>> surveyLinks(int shiftId) async =>
      _list(await _api.get(url: Urls.shiftingDoc(shiftId, 'survey-link'))).map(SurveyLink.fromJson).toList();

  Future<SurveyLink> createSurveyLink(int shiftId, {int validDays = 7}) async =>
      SurveyLink.fromJson(_map(await _api.post(url: Urls.shiftingDoc(shiftId, 'survey-link'), data: {'validDays': validDays})));

  Future<SurveyLink> revokeSurveyLink(String token) async => SurveyLink.fromJson(_map(await _api.post(url: Urls.surveyLinkRevoke(token))));

  Future<List<int>> _pdf(String url, String what) async {
    final response = await _api.get<List<int>>(
      url: url,
      responseType: ResponseType.bytes,
      headers: {'Accept': 'application/pdf, */*'},
      receiveTimeout: const Duration(minutes: 3),
    );
    final data = response.data;
    if (response.statusCode != 200 || data == null || data.length < 5 || data[0] != 0x25) {
      throw LrApiException('@what PDF could not be generated. Please try again.'.trParams({'what': '$what'}));
    }
    return data;
  }
}
