import 'package:cargo_setu/network/api_request.dart';
import 'package:cargo_setu/util/url_const.dart';
import 'package:dio/dio.dart';

import '../models/quotation_model.dart';
import 'package:get/get.dart' show Trans;

/// A refusal from the server (validation, wrong status, not found) with its message.
class QuotationApiException implements Exception {
  final String message;
  QuotationApiException(this.message);
  @override
  String toString() => message;
}

/// Calls the saved-quotation endpoints (/api/v2/cargosetu/quotation).
class QuotationApi {
  ApiRequest get _api => ApiRequest();

  /// The server answers HTTP 200 with its own responseCode; anything but 200 is a refusal.
  Map<String, dynamic> _body(Response response) {
    final body = response.data;
    if (body is! Map) throw QuotationApiException('Unexpected response from server.'.tr);
    final map = Map<String, dynamic>.from(body);
    final code = map['responseCode'];
    if (code != null && code != 200) {
      final msg = map['responseMessege'] ?? map['responseMessage'] ?? 'Request failed.'.tr;
      throw QuotationApiException(msg.toString());
    }
    return map;
  }

  QuotationModel _quotation(Response response) {
    final data = _body(response)['data'];
    if (data is! Map) throw QuotationApiException('No quotation in response.'.tr);
    return QuotationModel.fromJson(Map<String, dynamic>.from(data));
  }

  /// Turns a Dio error or refusal into a message for a snackbar.
  static String messageOf(Object e) {
    if (e is QuotationApiException) return e.message;
    return ApiRequest.formatErrorMessage(e);
  }

  Future<QuotationPage> list({
    String? status,
    String? type,
    int? customerId,
    int? shiftingId,
    String? query,
    int page = 0,
    int size = 20,
  }) async {
    final response = await _api.get(url: Urls.quotations, queryParams: {
      'page': page,
      'size': size,
      if (status != null && status.isNotEmpty) 'status': status,
      if (type != null && type.isNotEmpty) 'type': type,
      if (customerId != null) 'customerId': customerId,
      if (shiftingId != null) 'shiftingId': shiftingId,
      if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
    });
    final body = _body(response);
    final rows = (body['dataList'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => QuotationModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    final pages = (body['totalPages'] as num?)?.toInt() ?? 1;
    final total = (body['totalRecords'] as num?)?.toInt() ?? rows.length;
    return QuotationPage(rows, pages, total);
  }

  Future<QuotationModel> get(String uuid) async => _quotation(await _api.get(url: Urls.quotation(uuid)));

  /// A new, unsaved quotation filled from a shifting (move) or a customer (freight).
  Future<QuotationModel> prefill({int? shiftingId, int? customerId, String? type}) async {
    return _quotation(await _api.get(url: Urls.quotationPrefill, queryParams: {
      if (shiftingId != null) 'shiftingId': shiftingId,
      if (customerId != null) 'customerId': customerId,
      if (type != null) 'type': type,
    }));
  }

  /// Survey totals and the truck suggestion for a shifting.
  Future<QuotationModel> survey(int shiftingId) async =>
      _quotation(await _api.get(url: Urls.quotationSurvey, queryParams: {'shiftingId': shiftingId}));

  Future<QuotationModel> calculate(QuotationModel q) async =>
      _quotation(await _api.post(url: Urls.quotationCalculate, data: q.toJson()));

  Future<QuotationModel> save(QuotationModel q) async {
    if (q.isSaved) return _quotation(await _api.put(url: Urls.quotation(q.uuid!), data: q.toJson()));
    return _quotation(await _api.post(url: Urls.quotations, data: q.toJson()));
  }

  Future<void> delete(String uuid) async => _body(await _api.delete(url: Urls.quotation(uuid)));

  /// Marks the quotation sent (allocating its number). [email] also emails the PDF.
  Future<QuotationModel> send(String uuid, {bool email = false}) async => _quotation(await _api.post(
        url: Urls.quotationAction(uuid, 'send'),
        queryParams: email ? {'channel': 'EMAIL'} : null,
        receiveTimeout: const Duration(minutes: 3),
      ));

  Future<QuotationModel> revise(String uuid) async =>
      _quotation(await _api.post(url: Urls.quotationAction(uuid, 'revise')));

  Future<QuotationModel> accept(String uuid) async =>
      _quotation(await _api.post(url: Urls.quotationAction(uuid, 'accept')));

  Future<QuotationModel> reject(String uuid, {required String reason, String? note}) async => _quotation(
      await _api.post(url: Urls.quotationAction(uuid, 'reject'), data: {'reason': reason, 'note': note}));

  /// Saves the design (template) of this quotation's PDFs; null = the company's default design.
  Future<QuotationModel> setTemplate(String uuid, int? templateId) async =>
      _quotation(await _api.put(url: Urls.quotationAction(uuid, 'template'), data: {'templateId': templateId}));

  Future<List<int>> pdf(String uuid, {int? templateId}) async {
    final response = await _api.get<List<int>>(
      url: Urls.quotationAction(uuid, 'pdf'),
      queryParams: templateId != null ? {'templateId': templateId} : null,
      responseType: ResponseType.bytes,
      headers: {'Accept': 'application/pdf, */*'},
      receiveTimeout: const Duration(minutes: 3),
    );
    final data = response.data;
    if (response.statusCode != 200 || data == null || data.isEmpty) {
      throw QuotationApiException('Quotation PDF could not be generated. Please try again.'.tr);
    }
    return data;
  }

  Future<List<ChargeHead>> chargeHeads() async {
    final body = _body(await _api.get(url: Urls.quotationChargeHeads));
    return (body['dataList'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => ChargeHead.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<List<ChargeHead>> updateChargeHeads(List<ChargeHead> heads) async {
    final body = _body(await _api.put(
      url: Urls.quotationChargeHeads,
      data: heads.map((h) => h.toUpdateJson()).toList(),
    ));
    return (body['dataList'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => ChargeHead.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }
}
