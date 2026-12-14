import 'package:cargo_setu/network/api_request.dart';
import 'package:cargo_setu/util/url_const.dart';
import 'package:dio/dio.dart';

/// Fetches/saves a business card's look — the company's shared card, or the
/// logged-in staff member's own personal card.
class CardConfigService {
  final ApiRequest _api = ApiRequest();

  Future<Response> getCompanyCard() {
    return _api.get(url: Urls.businessCardCompany);
  }

  Future<Response> updateCompanyCard(Map<String, dynamic> payload) {
    return _api.put(url: Urls.businessCardCompany, data: payload);
  }

  Future<Response> getMyCard() {
    return _api.get(url: Urls.businessCardMe);
  }

  Future<Response> updateMyCard(Map<String, dynamic> payload) {
    return _api.put(url: Urls.businessCardMe, data: payload);
  }
}
