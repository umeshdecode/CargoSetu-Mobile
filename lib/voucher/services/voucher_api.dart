import 'package:cargo_setu/network/api_request.dart';
import 'package:cargo_setu/util/url_const.dart';
import 'package:dio/dio.dart';

import '../models/voucher_model.dart';
import 'package:get/get.dart' show Trans;

class VoucherApiException implements Exception {
  final String message;
  VoucherApiException(this.message);
  @override
  String toString() => message;
}

/// Calls the payment voucher (/voucher) endpoints.
class VoucherApi {
  ApiRequest get _api => ApiRequest();

  Map<String, dynamic> _body(Response response) {
    final body = response.data;
    if (body is! Map) throw VoucherApiException('Unexpected response from server.'.tr);
    final map = Map<String, dynamic>.from(body);
    final code = map['responseCode'];
    if (code != null && code != 200) {
      throw VoucherApiException((map['responseMessege'] ?? map['responseMessage'] ?? 'Request failed.'.tr).toString());
    }
    return map;
  }

  VoucherModel _voucher(Response r) {
    final data = _body(r)['data'];
    if (data is! Map) throw VoucherApiException('No voucher in response.'.tr);
    return VoucherModel.fromJson(Map<String, dynamic>.from(data));
  }

  static String messageOf(Object e) => e is VoucherApiException ? e.message : ApiRequest.formatErrorMessage(e);

  /// Cancelled vouchers are left out unless [status] is CANCELLED.
  Future<VoucherPage> list({
    String? type,
    String? status,
    String? lrUuid,
    String? challanUuid,
    int? tripId,
    int? shiftingId,
    String? query,
    int page = 0,
    int size = 20,
  }) async {
    final body = _body(await _api.get(url: Urls.vouchers, queryParams: {
      'page': page,
      'size': size,
      if (type != null && type.isNotEmpty) 'type': type,
      if (status != null && status.isNotEmpty) 'status': status,
      if (lrUuid != null) 'lrUuid': lrUuid,
      if (challanUuid != null) 'challanUuid': challanUuid,
      if (tripId != null) 'tripId': tripId,
      if (shiftingId != null) 'shiftingId': shiftingId,
      if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
    }));
    final rows = (body['dataList'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => VoucherModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    return VoucherPage(rows, (body['totalPages'] as num?)?.toInt() ?? 1, (body['totalRecords'] as num?)?.toInt() ?? rows.length);
  }

  Future<VoucherModel> get(String uuid) async => _voucher(await _api.get(url: Urls.voucher(uuid)));

  Future<VoucherModel> create(VoucherModel v) async => _voucher(await _api.post(url: Urls.vouchers, data: v.toJson()));

  Future<VoucherModel> cancel(String uuid, {required String note}) async =>
      _voucher(await _api.post(url: Urls.voucherAction(uuid, 'cancel'), data: {'note': note}));

  Future<List<int>> pdf(String uuid) async {
    final response = await _api.get<List<int>>(
      url: Urls.voucherAction(uuid, 'pdf'),
      responseType: ResponseType.bytes,
      headers: {'Accept': 'application/pdf, */*'},
      receiveTimeout: const Duration(minutes: 3),
    );
    final data = response.data;
    if (response.statusCode != 200 || data == null || data.length < 5 || data[0] != 0x25) {
      throw VoucherApiException('Voucher PDF could not be generated. Please try again.'.tr);
    }
    return data;
  }
}
