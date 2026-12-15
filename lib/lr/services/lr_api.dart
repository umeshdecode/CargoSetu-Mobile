import 'dart:convert';
import 'dart:typed_data';

import 'package:cargo_setu/network/api_request.dart';
import 'package:cargo_setu/util/url_const.dart';
import 'package:dio/dio.dart';

import '../models/challan_sheets_model.dart';
import '../models/delivery_receipt_model.dart';
import '../models/lr_model.dart';
import 'package:get/get.dart' show Trans;

/// A refusal from the server (validation, wrong status, not found) with its message.
class LrApiException implements Exception {
  final String message;
  LrApiException(this.message);
  @override
  String toString() => message;
}

/// Calls the LR (/lr) and truck hire challan (/challan) endpoints.
class LrApi {
  ApiRequest get _api => ApiRequest();

  Map<String, dynamic> _body(Response response) {
    final body = response.data;
    if (body is! Map) throw LrApiException('Unexpected response from server.'.tr);
    final map = Map<String, dynamic>.from(body);
    final code = map['responseCode'];
    if (code != null && code != 200) {
      throw LrApiException((map['responseMessege'] ?? map['responseMessage'] ?? 'Request failed.'.tr).toString());
    }
    return map;
  }

  LrModel _lr(Response r) {
    final data = _body(r)['data'];
    if (data is! Map) throw LrApiException('No LR in response.'.tr);
    return LrModel.fromJson(Map<String, dynamic>.from(data));
  }

  ChallanModel _challan(Response r) {
    final data = _body(r)['data'];
    if (data is! Map) throw LrApiException('No challan in response.'.tr);
    return ChallanModel.fromJson(Map<String, dynamic>.from(data));
  }

  static String messageOf(Object e) => e is LrApiException ? e.message : ApiRequest.formatErrorMessage(e);

  // ── LR ──────────────────────────────────────────────────────────

  /// [forInvoice] lists booked, in-transit and delivered LRs that are on no invoice yet.
  Future<LrPage> list({String? status, String? query, bool forChallan = false, bool forInvoice = false, int? customerId, int page = 0, int size = 20}) async {
    final body = _body(await _api.get(url: Urls.lrs, queryParams: {
      'page': page,
      'size': size,
      if (status != null && status.isNotEmpty) 'status': status,
      if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
      if (forChallan) 'forChallan': true,
      if (forInvoice) 'forInvoice': true,
      if (customerId != null) 'customerId': customerId,
    }));
    final rows = (body['dataList'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => LrModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    return LrPage(rows, (body['totalPages'] as num?)?.toInt() ?? 1, (body['totalRecords'] as num?)?.toInt() ?? rows.length);
  }

  Future<LrModel> get(String uuid) async => _lr(await _api.get(url: Urls.lr(uuid)));

  /// A new, unsaved LR filled from an accepted quotation or a shifting (or blank).
  Future<LrModel> prefill({String? quotationUuid, int? shiftingId}) async => _lr(await _api.get(url: Urls.lrPrefill, queryParams: {
        if (quotationUuid != null) 'quotationUuid': quotationUuid,
        if (shiftingId != null) 'shiftingId': shiftingId,
      }));

  Future<LrModel> save(LrModel lr) async {
    if (lr.isSaved) return _lr(await _api.put(url: Urls.lr(lr.uuid!), data: lr.toJson()));
    return _lr(await _api.post(url: Urls.lrs, data: lr.toJson()));
  }

  Future<void> delete(String uuid) async => _body(await _api.delete(url: Urls.lr(uuid)));

  /// Saves the design (template) of this LR's PDFs; null = the company's default design.
  Future<LrModel> setTemplate(String uuid, int? templateId) async =>
      _lr(await _api.put(url: Urls.lrAction(uuid, 'template'), data: {'templateId': templateId}));

  Future<LrModel> book(String uuid) async => _lr(await _api.post(url: Urls.lrAction(uuid, 'book')));

  Future<LrModel> dispatch(String uuid) async => _lr(await _api.post(url: Urls.lrAction(uuid, 'dispatch')));

  Future<LrModel> cancel(String uuid, {required String reason, String? note}) async =>
      _lr(await _api.post(url: Urls.lrAction(uuid, 'cancel'), data: {'reason': reason, 'note': note}));

  /// Records delivery with an optional photo (JPEG) and signature (PNG).
  Future<LrModel> recordPod(
    String uuid, {
    required String receivedBy,
    String? receiverPhone,
    required String condition,
    String? remarks,
    String? photoPath,
    Uint8List? signaturePng,
  }) async {
    final form = FormData.fromMap({
      'pod': MultipartFile.fromString(
        jsonEncode({
          'receivedBy': receivedBy,
          'receiverPhone': receiverPhone,
          'condition': condition,
          'remarks': remarks,
        }),
        contentType: DioMediaType('application', 'json'),
      ),
      if (photoPath != null)
        'photo': await MultipartFile.fromFile(photoPath, filename: 'pod.jpg', contentType: DioMediaType('image', 'jpeg')),
      if (signaturePng != null)
        'signature': MultipartFile.fromBytes(signaturePng, filename: 'signature.png', contentType: DioMediaType('image', 'png')),
    });
    return _lr(await _api.postMultipart(
      url: Urls.lrAction(uuid, 'pod'),
      data: form,
      sendTimeout: const Duration(minutes: 2),
      receiveTimeout: const Duration(minutes: 2),
    ));
  }

  // ── Delivery receipts (G4) ──────────────────────────────────────

  /// Delivery receipts of an LR, newest first (normally one; a cancelled one may be kept).
  Future<List<DeliveryReceiptModel>> deliveryReceipts(String lrUuid) async {
    final body = _body(await _api.get(url: Urls.lrDeliveryReceipts(lrUuid)));
    final rows = body['dataList'] ?? body['data'];
    return (rows is List ? rows : const [])
        .whereType<Map>()
        .map((e) => DeliveryReceiptModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<DeliveryReceiptModel> deliveryReceipt(String uuid) async {
    final data = _body(await _api.get(url: Urls.deliveryReceipt(uuid)))['data'];
    if (data is! Map) throw LrApiException('No delivery receipt in response.'.tr);
    return DeliveryReceiptModel.fromJson(Map<String, dynamic>.from(data));
  }

  /// Records delivery and makes the numbered delivery receipt in one step: who received the goods,
  /// their condition, shortage / damage [items], an optional photo (JPEG) and signature (PNG).
  Future<DeliveryReceiptModel> createDeliveryReceipt(
    String lrUuid, {
    required String receivedBy,
    String? receiverPhone,
    String? condition,
    String? remarks,
    List<DeliveryItem> items = const [],
    String? photoPath,
    Uint8List? signaturePng,
  }) async {
    final form = FormData.fromMap({
      'receipt': MultipartFile.fromString(
        jsonEncode({
          'receivedBy': receivedBy,
          'receiverPhone': receiverPhone,
          'condition': condition,
          'remarks': remarks,
          'items': items.map((i) => i.toJson()).toList(),
        }),
        contentType: DioMediaType('application', 'json'),
      ),
      if (photoPath != null)
        'photo': await MultipartFile.fromFile(photoPath, filename: 'pod.jpg', contentType: DioMediaType('image', 'jpeg')),
      if (signaturePng != null)
        'signature': MultipartFile.fromBytes(signaturePng, filename: 'signature.png', contentType: DioMediaType('image', 'png')),
    });
    final data = _body(await _api.postMultipart(
      url: Urls.lrDeliveryReceipts(lrUuid),
      data: form,
      sendTimeout: const Duration(minutes: 2),
      receiveTimeout: const Duration(minutes: 2),
    ))['data'];
    if (data is! Map) throw LrApiException('No delivery receipt in response.'.tr);
    return DeliveryReceiptModel.fromJson(Map<String, dynamic>.from(data));
  }

  Future<List<int>> deliveryReceiptPdf(String uuid) => _pdf('${Urls.deliveryReceipt(uuid)}/pdf', null, 'Delivery receipt');

  /// URL of a POD image for ApiImage ([kind] is photo or signature).
  static String podImageUrl(LrModel lr, String kind) =>
      '${Urls.lrAction(lr.uuid!, 'pod')}/$kind/content?v=${lr.deliveredAt?.millisecondsSinceEpoch ?? 0}';

  /// [templateId] renders in that design instead of the LR's own (for previews).
  Future<List<int>> pdf(String uuid, {List<String>? copies, int? templateId}) => _pdf(Urls.lrAction(uuid, 'pdf'), {
        if (copies != null && copies.isNotEmpty) 'copies': copies.join(','),
        if (templateId != null) 'templateId': templateId,
      }, 'LR');

  // ── Challans ────────────────────────────────────────────────────

  Future<ChallanPage> challans({String? status, String? query, int page = 0, int size = 20}) async {
    final body = _body(await _api.get(url: Urls.challans, queryParams: {
      'page': page,
      'size': size,
      if (status != null && status.isNotEmpty) 'status': status,
      if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
    }));
    final rows = (body['dataList'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => ChallanModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    return ChallanPage(rows, (body['totalPages'] as num?)?.toInt() ?? 1, (body['totalRecords'] as num?)?.toInt() ?? rows.length);
  }

  Future<ChallanModel> challan(String uuid) async => _challan(await _api.get(url: Urls.challan(uuid)));

  Future<ChallanModel> saveChallan(ChallanModel c) async {
    if (c.isSaved) return _challan(await _api.put(url: Urls.challan(c.uuid!), data: c.toJson()));
    return _challan(await _api.post(url: Urls.challans, data: c.toJson()));
  }

  Future<void> deleteChallan(String uuid) async => _body(await _api.delete(url: Urls.challan(uuid)));

  Future<ChallanModel> dispatchChallan(String uuid) async => _challan(await _api.post(url: Urls.challanAction(uuid, 'dispatch')));

  Future<ChallanModel> arriveChallan(String uuid) async => _challan(await _api.post(url: Urls.challanAction(uuid, 'arrive')));

  // ── Hire slip and trip sheet (G4b) ──────────────────────────────

  Map<String, dynamic> _data(Response r) {
    final data = _body(r)['data'];
    if (data is! Map) throw LrApiException('Unexpected response from server.'.tr);
    return Map<String, dynamic>.from(data);
  }

  Future<HireSlip> hireSlip(String challanUuid) async =>
      HireSlip.fromJson(_data(await _api.get(url: Urls.challanAction(challanUuid, 'hire-slip'))));

  Future<HireSlip> saveDeductions(String challanUuid, List<HireDeduction> list) async => HireSlip.fromJson(_data(
      await _api.put(url: '${Urls.challanAction(challanUuid, 'hire-slip')}/deductions', data: list.map((d) => d.toJson()).toList())));

  /// Pays the owner / broker; [amount] null pays the whole balance and settles the hire.
  Future<HireSlip> settleHire(String challanUuid,
          {double? amount, required String paymentMode, String? referenceNo, String? note}) async =>
      HireSlip.fromJson(_data(await _api.post(url: '${Urls.challanAction(challanUuid, 'hire-slip')}/settle', data: {
        'amount': amount,
        'paymentMode': paymentMode,
        'referenceNo': referenceNo,
        'note': note,
      })));

  Future<List<int>> hireSlipPdf(String challanUuid) =>
      _pdf('${Urls.challanAction(challanUuid, 'hire-slip')}/pdf', null, 'Hire slip');

  Future<TripSheet> tripSheet(String challanUuid) async =>
      TripSheet.fromJson(_data(await _api.get(url: Urls.challanAction(challanUuid, 'trip-sheet'))));

  Future<TripSheet> saveTripReadings(String challanUuid, {int? startKm, int? endKm, double? dieselLitres}) async =>
      TripSheet.fromJson(_data(await _api.put(
          url: Urls.challanAction(challanUuid, 'trip-sheet'),
          data: {'startKm': startKm, 'endKm': endKm, 'dieselLitres': dieselLitres})));

  Future<List<int>> tripSheetPdf(String challanUuid) =>
      _pdf('${Urls.challanAction(challanUuid, 'trip-sheet')}/pdf', null, 'Trip sheet');

  Future<List<int>> challanPdf(String uuid) => _pdf(Urls.challanAction(uuid, 'pdf'), null, 'Challan');

  Future<List<int>> _pdf(String url, Map<String, dynamic>? query, String what) async {
    final response = await _api.get<List<int>>(
      url: url,
      queryParams: query,
      responseType: ResponseType.bytes,
      headers: {'Accept': 'application/pdf, */*'},
      receiveTimeout: const Duration(minutes: 3),
    );
    final data = response.data;
    if (response.statusCode != 200 || data == null || data.isEmpty || data.length < 5 || data[0] != 0x25) {
      throw LrApiException('@what PDF could not be generated. Please try again.'.trParams({'what': '$what'}));
    }
    return data;
  }
}
