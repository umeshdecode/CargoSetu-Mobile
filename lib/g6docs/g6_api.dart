import 'dart:convert';
import 'dart:typed_data';

import 'package:cargo_setu/lr/services/lr_api.dart' show LrApiException;
import 'package:cargo_setu/network/api_request.dart';
import 'package:cargo_setu/util/url_const.dart';
import 'package:dio/dio.dart';
import 'package:get/get.dart' show Trans;

import 'g6_models.dart';

/// Phase G6 endpoints: run sheets, fleet documents, damage claims, transit insurance, service
/// agreements and the bill-for-claim pack.
class G6Api {
  ApiRequest get _api => ApiRequest();

  static String messageOf(Object e) => e is LrApiException ? e.message : ApiRequest.formatErrorMessage(e);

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

  Map<String, dynamic> _map(Response r) {
    final d = _body(r)['data'];
    if (d is! Map) throw LrApiException('Unexpected response from server.'.tr);
    return Map<String, dynamic>.from(d);
  }

  List<Map<String, dynamic>> _list(Response r) =>
      (_body(r)['data'] as List? ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();

  G6Page<T> _page<T>(Response r, T Function(Map<String, dynamic>) f) {
    final body = _body(r);
    final rows = (body['dataList'] as List? ?? const []).whereType<Map>().map((e) => f(Map<String, dynamic>.from(e))).toList();
    return G6Page(rows, (body['totalPages'] as num?)?.toInt() ?? 1);
  }

  MultipartFile _json(Map<String, dynamic> m) => MultipartFile.fromString(jsonEncode(m), contentType: DioMediaType('application', 'json'));

  Map<String, dynamic> _q(Map<String, dynamic> m) => {
        for (final e in m.entries)
          if (e.value != null && e.value.toString().trim().isNotEmpty) e.key: e.value,
      };

  Future<List<int>> _pdf(String url, String what, {Map<String, dynamic>? query}) async {
    final response = await _api.get<List<int>>(
      url: url,
      queryParams: query,
      responseType: ResponseType.bytes,
      headers: {'Accept': 'application/pdf, */*'},
      receiveTimeout: const Duration(minutes: 3),
    );
    final data = response.data;
    if (response.statusCode != 200 || data == null || data.length < 5 || data[0] != 0x25) {
      throw LrApiException('@what PDF could not be generated. Please try again.'.trParams({'what': what}));
    }
    return data;
  }

  // ── Run sheets ────────────────────────────────────────────────

  Future<G6Page<RunSheet>> runSheets({String? status, String? query, int page = 0}) async => _page(
      await _api.get(url: Urls.runSheets, queryParams: _q({'status': status, 'q': query, 'page': page, 'size': 20})), RunSheet.fromJson);

  Future<List<RunSheetCandidate>> runSheetCandidates({String? query}) async =>
      _list(await _api.get(url: '${Urls.runSheets}/candidate-lrs', queryParams: _q({'q': query}))).map(RunSheetCandidate.fromJson).toList();

  Future<RunSheet> createRunSheet(Map<String, dynamic> body) async => RunSheet.fromJson(_map(await _api.post(url: Urls.runSheets, data: body)));

  Future<RunSheet> runSheet(String uuid) async => RunSheet.fromJson(_map(await _api.get(url: '${Urls.runSheets}/$uuid')));

  Future<RunSheet> reportStops(String uuid, List<Map<String, dynamic>> reports) async =>
      RunSheet.fromJson(_map(await _api.put(url: '${Urls.runSheets}/$uuid/stops', data: reports)));

  Future<RunSheet> closeRunSheet(String uuid, {int? endKm, bool markLrsDelivered = true}) async => RunSheet.fromJson(
      _map(await _api.post(url: '${Urls.runSheets}/$uuid/close', data: {'endKm': endKm, 'markLrsDelivered': markLrsDelivered})));

  Future<RunSheet> cancelRunSheet(String uuid, String? note) async =>
      RunSheet.fromJson(_map(await _api.post(url: '${Urls.runSheets}/$uuid/cancel', data: {'note': note})));

  Future<List<int>> runSheetPdf(String uuid) => _pdf('${Urls.runSheets}/$uuid/pdf', 'Run sheet'.tr);

  // ── Fleet documents ───────────────────────────────────────────

  Future<List<FleetDocument>> fleetDocuments({int? vehicleId}) async =>
      _list(await _api.get(url: Urls.fleetDocuments, queryParams: _q({'vehicleId': vehicleId}))).map(FleetDocument.fromJson).toList();

  Future<ExpirySheet> expirySheet({int? days, int? vehicleId}) async =>
      ExpirySheet.fromJson(_map(await _api.get(url: '${Urls.fleetDocuments}/expiry', queryParams: _q({'days': days, 'vehicleId': vehicleId}))));

  Future<List<int>> expirySheetPdf({int? days, int? vehicleId}) =>
      _pdf('${Urls.fleetDocuments}/expiry/pdf', 'Expiry sheet'.tr, query: _q({'days': days, 'vehicleId': vehicleId}));

  Future<FleetDocument> fleetDocument(String uuid) async => FleetDocument.fromJson(_map(await _api.get(url: '${Urls.fleetDocuments}/$uuid')));

  Future<FleetDocument> saveFleetDocument(FleetDocument d, {String? filePath, String? fileName}) async {
    final form = FormData();
    form.files.add(MapEntry('document', _json(d.toJson())));
    if (filePath != null) {
      final name = fileName ?? filePath.split('/').last;
      final pdf = name.toLowerCase().endsWith('.pdf');
      form.files.add(MapEntry(
          'file',
          await MultipartFile.fromFile(filePath,
              filename: name, contentType: pdf ? DioMediaType('application', 'pdf') : DioMediaType('image', 'jpeg'))));
    }
    final url = d.uuid == null ? Urls.fleetDocuments : '${Urls.fleetDocuments}/${d.uuid}';
    final r = d.uuid == null
        ? await _api.postMultipart(url: url, data: form, sendTimeout: const Duration(minutes: 2))
        : await _api.putMultipart(url: url, data: form, sendTimeout: const Duration(minutes: 2));
    return FleetDocument.fromJson(_map(r));
  }

  Future<void> deleteFleetDocument(String uuid) async => _body(await _api.delete(url: '${Urls.fleetDocuments}/$uuid'));

  Future<Uint8List> fleetDocumentFile(String uuid) async {
    final r = await _api.get<List<int>>(url: '${Urls.fleetDocuments}/$uuid/file', responseType: ResponseType.bytes);
    final data = r.data;
    if (r.statusCode != 200 || data == null || data.isEmpty) throw LrApiException('File not found.'.tr);
    return Uint8List.fromList(data);
  }

  // ── Damage claims ─────────────────────────────────────────────

  Future<G6Page<DamageClaim>> claims({String? status, String? lrUuid, int? shiftingId, String? query, int page = 0}) async => _page(
      await _api.get(
          url: Urls.damageClaims,
          queryParams: _q({'status': status, 'lrUuid': lrUuid, 'shiftingId': shiftingId, 'q': query, 'page': page, 'size': 20})),
      DamageClaim.fromJson);

  Future<DamageClaim> claimDraft({String? lrUuid, int? shiftingId}) async => DamageClaim.fromJson(
      _map(await _api.get(url: '${Urls.damageClaims}/draft', queryParams: _q({'lrUuid': lrUuid, 'shiftingId': shiftingId}))));

  Future<DamageClaim> saveClaim(DamageClaim c) async => DamageClaim.fromJson(_map(c.uuid == null
      ? await _api.post(url: Urls.damageClaims, data: c.toJson())
      : await _api.put(url: '${Urls.damageClaims}/${c.uuid}', data: c.toJson())));

  Future<DamageClaim> claim(String uuid) async => DamageClaim.fromJson(_map(await _api.get(url: '${Urls.damageClaims}/$uuid')));

  Future<DamageClaim> settleClaim(String uuid, Map<String, dynamic> body) async =>
      DamageClaim.fromJson(_map(await _api.post(url: '${Urls.damageClaims}/$uuid/settle', data: body)));

  Future<DamageClaim> rejectClaim(String uuid, String reason) async =>
      DamageClaim.fromJson(_map(await _api.post(url: '${Urls.damageClaims}/$uuid/reject', data: {'reason': reason})));

  Future<DamageClaim> cancelClaim(String uuid, String? note) async =>
      DamageClaim.fromJson(_map(await _api.post(url: '${Urls.damageClaims}/$uuid/cancel', data: {'note': note})));

  Future<List<int>> claimPdf(String uuid) => _pdf('${Urls.damageClaims}/$uuid/pdf', 'Claim'.tr);

  Future<List<int>> settlementLetterPdf(String uuid) => _pdf('${Urls.damageClaims}/$uuid/settlement-letter/pdf', 'Letter'.tr);

  // ── Transit insurance ─────────────────────────────────────────

  Future<List<TransitInsurance>> insurances(int shiftId) async =>
      _list(await _api.get(url: Urls.shiftingDoc(shiftId, 'transit-insurance'))).map(TransitInsurance.fromJson).toList();

  Future<TransitInsurance> insuranceDraft(int shiftId) async =>
      TransitInsurance.fromJson(_map(await _api.get(url: '${Urls.shiftingDoc(shiftId, 'transit-insurance')}/draft')));

  Future<TransitInsurance> createInsurance(int shiftId, TransitInsurance t) async =>
      TransitInsurance.fromJson(_map(await _api.post(url: Urls.shiftingDoc(shiftId, 'transit-insurance'), data: t.toJson())));

  Future<TransitInsurance> insurance(String uuid) async => TransitInsurance.fromJson(_map(await _api.get(url: '${Urls.transitInsurance}/$uuid')));

  Future<TransitInsurance> cancelInsurance(String uuid, String? note) async =>
      TransitInsurance.fromJson(_map(await _api.post(url: '${Urls.transitInsurance}/$uuid/cancel', data: {'note': note})));

  Future<List<int>> insurancePdf(String uuid) => _pdf('${Urls.transitInsurance}/$uuid/pdf', 'Certificate'.tr);

  // ── Service agreements ────────────────────────────────────────

  Future<G6Page<ServiceAgreement>> agreements({String? status, int? shiftingId, String? quotationUuid, String? query, int page = 0}) async =>
      _page(
          await _api.get(
              url: Urls.serviceAgreements,
              queryParams: _q({
                'status': status,
                'shiftingId': shiftingId,
                'quotationUuid': quotationUuid,
                'q': query,
                'page': page,
                'size': 20,
              })),
          ServiceAgreement.fromJson);

  Future<ServiceAgreement> agreementDraft({String? quotationUuid, int? shiftingId}) async => ServiceAgreement.fromJson(_map(await _api
      .get(url: '${Urls.serviceAgreements}/draft', queryParams: _q({'quotationUuid': quotationUuid, 'shiftingId': shiftingId}))));

  Future<ServiceAgreement> createAgreement(ServiceAgreement a) async =>
      ServiceAgreement.fromJson(_map(await _api.post(url: Urls.serviceAgreements, data: a.toJson())));

  Future<ServiceAgreement> agreement(String uuid) async => ServiceAgreement.fromJson(_map(await _api.get(url: '${Urls.serviceAgreements}/$uuid')));

  Future<ServiceAgreement> sendSignLink(String uuid, {int days = 7}) async =>
      ServiceAgreement.fromJson(_map(await _api.post(url: '${Urls.serviceAgreements}/$uuid/send-link', data: {'validDays': days})));

  Future<ServiceAgreement> signInPerson(String uuid, String signerName, Uint8List png) async {
    final form = FormData.fromMap({
      'signerName': signerName,
      'signature': MultipartFile.fromBytes(png, filename: 'signature.png', contentType: DioMediaType('image', 'png')),
    });
    return ServiceAgreement.fromJson(_map(await _api.postMultipart(url: '${Urls.serviceAgreements}/$uuid/sign', data: form)));
  }

  Future<ServiceAgreement> cancelAgreement(String uuid, String? note) async =>
      ServiceAgreement.fromJson(_map(await _api.post(url: '${Urls.serviceAgreements}/$uuid/cancel', data: {'note': note})));

  Future<List<int>> agreementPdf(String uuid, {String? lang}) =>
      _pdf('${Urls.serviceAgreements}/$uuid/pdf', 'Agreement'.tr, query: _q({'lang': lang}));

  // ── Claim pack ────────────────────────────────────────────────

  Future<ClaimPack> claimPack(int shiftId) async => ClaimPack.fromJson(_map(await _api.get(url: Urls.shiftingDoc(shiftId, 'claim-pack'))));

  Future<List<int>> claimPackPdf(int shiftId, {Set<String> types = const {}}) => _pdf(
      '${Urls.shiftingDoc(shiftId, 'claim-pack')}/pdf', 'Claim pack'.tr,
      query: _q({'types': types.join(',')}));
}
