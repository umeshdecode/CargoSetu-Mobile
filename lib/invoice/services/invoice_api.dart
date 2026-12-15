import 'package:cargo_setu/network/api_request.dart';
import 'package:cargo_setu/util/url_const.dart';
import 'package:dio/dio.dart';

import '../models/invoice_model.dart';
import 'package:get/get.dart' show Trans;

/// A refusal from the server (validation, wrong status, not found) with its message.
class InvoiceApiException implements Exception {
  final String message;
  InvoiceApiException(this.message);
  @override
  String toString() => message;
}

/// Calls the GST invoice (/invoice) and payment / receipt (/payment) endpoints.
class InvoiceApi {
  ApiRequest get _api => ApiRequest();

  Map<String, dynamic> _body(Response response) {
    final body = response.data;
    if (body is! Map) throw InvoiceApiException('Unexpected response from server.'.tr);
    final map = Map<String, dynamic>.from(body);
    final code = map['responseCode'];
    if (code != null && code != 200) {
      throw InvoiceApiException((map['responseMessege'] ?? map['responseMessage'] ?? 'Request failed.'.tr).toString());
    }
    return map;
  }

  InvoiceModel _invoice(Response r) {
    final data = _body(r)['data'];
    if (data is! Map) throw InvoiceApiException('No invoice in response.'.tr);
    return InvoiceModel.fromJson(Map<String, dynamic>.from(data));
  }

  PaymentModel _payment(Response r) {
    final data = _body(r)['data'];
    if (data is! Map) throw InvoiceApiException('No receipt in response.'.tr);
    return PaymentModel.fromJson(Map<String, dynamic>.from(data));
  }

  static String messageOf(Object e) => e is InvoiceApiException ? e.message : ApiRequest.formatErrorMessage(e);

  // ── Invoices ────────────────────────────────────────────────────

  /// [paymentStatus] can be OVERDUE for invoices past their due date.
  Future<InvoicePage> list({
    String? status,
    String? paymentStatus,
    String? query,
    int? customerId,
    int? quotationId,
    int? lrId,
    bool proforma = false,
    int page = 0,
    int size = 20,
  }) async {
    final body = _body(await _api.get(url: Urls.invoices, queryParams: {
      'page': page,
      'size': size,
      if (status != null && status.isNotEmpty) 'status': status,
      if (paymentStatus != null && paymentStatus.isNotEmpty) 'paymentStatus': paymentStatus,
      if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
      if (customerId != null) 'customerId': customerId,
      if (quotationId != null) 'quotationId': quotationId,
      if (lrId != null) 'lrId': lrId,
      if (proforma) 'proforma': true,
    }));
    final rows = (body['dataList'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => InvoiceModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    return InvoicePage(rows, (body['totalPages'] as num?)?.toInt() ?? 1, (body['totalRecords'] as num?)?.toInt() ?? rows.length);
  }

  Future<InvoiceSummary> summary() async {
    final data = _body(await _api.get(url: Urls.invoiceSummary))['data'];
    return data is Map ? InvoiceSummary.fromJson(Map<String, dynamic>.from(data)) : const InvoiceSummary();
  }

  Future<InvoiceModel> get(String uuid) async => _invoice(await _api.get(url: Urls.invoice(uuid)));

  /// A new, unsaved invoice from an accepted quotation, LRs of one billing party, a shifting,
  /// or blank for a customer.
  Future<InvoiceModel> prefill({String? quotationUuid, List<String>? lrUuids, int? shiftingId, int? customerId}) async =>
      _invoice(await _api.get(url: Urls.invoicePrefill, queryParams: {
        if (quotationUuid != null) 'quotationUuid': quotationUuid,
        if (lrUuids != null && lrUuids.isNotEmpty) 'lrUuids': lrUuids.join(','),
        if (shiftingId != null) 'shiftingId': shiftingId,
        if (customerId != null) 'customerId': customerId,
      }));

  /// Works out the totals of an unsaved invoice (nothing is saved).
  Future<InvoiceModel> calculate(InvoiceModel inv) async =>
      _invoice(await _api.post(url: Urls.invoiceCalculate, data: inv.toJson()));

  Future<InvoiceModel> save(InvoiceModel inv) async {
    if (inv.isSaved) return _invoice(await _api.put(url: Urls.invoice(inv.uuid!), data: inv.toJson()));
    return _invoice(await _api.post(url: Urls.invoices, data: inv.toJson()));
  }

  Future<void> delete(String uuid) async => _body(await _api.delete(url: Urls.invoice(uuid)));

  /// Issues the draft. When the result is still a draft with [InvoiceModel.warnings], ask the
  /// user and call again with [confirm] true.
  Future<InvoiceModel> issue(String uuid, {bool confirm = false}) async =>
      _invoice(await _api.post(url: '${Urls.invoiceAction(uuid, 'issue')}?confirm=$confirm'));

  /// Turns an issued proforma into a new draft tax invoice and returns that draft.
  Future<InvoiceModel> convert(String uuid) async => _invoice(await _api.post(url: Urls.invoiceAction(uuid, 'convert')));

  Future<InvoiceModel> cancel(String uuid, {required String reason, String? note}) async =>
      _invoice(await _api.post(url: Urls.invoiceAction(uuid, 'cancel'), data: {'reason': reason, 'note': note}));

  /// [templateId] renders in that design instead of the invoice's own (for previews).
  Future<List<int>> pdf(String uuid, {List<String>? copies, int? templateId}) => _pdf(Urls.invoiceAction(uuid, 'pdf'), {
        if (copies != null && copies.isNotEmpty) 'copies': copies.join(','),
        if (templateId != null) 'templateId': templateId,
      }, 'Invoice');

  /// The LR invoice printed LR by LR (G4b). Only for invoices with LRs.
  Future<List<int>> freightBillPdf(String uuid) => _pdf('${Urls.invoiceAction(uuid, 'freight-bill')}/pdf', null, 'Freight bill');

  // ── Payments / receipts ─────────────────────────────────────────

  Future<PaymentPage> payments({int? customerId, String? invoiceUuid, String? status, String? query, int page = 0, int size = 20}) async {
    final body = _body(await _api.get(url: Urls.payments, queryParams: {
      'page': page,
      'size': size,
      if (customerId != null) 'customerId': customerId,
      if (invoiceUuid != null) 'invoiceUuid': invoiceUuid,
      if (status != null && status.isNotEmpty) 'status': status,
      if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
    }));
    final rows = (body['dataList'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => PaymentModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    return PaymentPage(rows, (body['totalPages'] as num?)?.toInt() ?? 1, (body['totalRecords'] as num?)?.toInt() ?? rows.length);
  }

  Future<PaymentModel> payment(String uuid) async => _payment(await _api.get(url: Urls.payment(uuid)));

  Future<PaymentModel> record(PaymentModel p) async => _payment(await _api.post(url: Urls.payments, data: p.toJson()));

  Future<PaymentModel> bounce(String uuid, {String? note}) async =>
      _payment(await _api.post(url: Urls.paymentAction(uuid, 'bounce'), data: {'note': note}));

  Future<PaymentModel> cancelPayment(String uuid, {required String note}) async =>
      _payment(await _api.post(url: Urls.paymentAction(uuid, 'cancel'), data: {'note': note}));

  Future<List<int>> receiptPdf(String uuid) => _pdf(Urls.paymentAction(uuid, 'pdf'), null, 'Receipt');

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
      throw InvoiceApiException('@what PDF could not be generated. Please try again.'.trParams({'what': '$what'}));
    }
    return data;
  }
}
