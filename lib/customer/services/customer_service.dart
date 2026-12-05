import 'dart:developer';
import 'package:cargo_setu/customer/models/customer_model.dart';
import 'package:cargo_setu/network/api_request.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/util/url_const.dart';

/// Outcome of a create/update: [ok] plus the server's message (e.g. a GSTIN error).
class CustomerSaveResult {
  final bool ok;
  final String? message;
  const CustomerSaveResult(this.ok, [this.message]);
}

/// Customers that already use a mobile number or GSTIN.
class DuplicateCheck {
  final List<Map<String, dynamic>> mobileMatches;
  final List<Map<String, dynamic>> gstinMatches;
  final bool blocked;
  const DuplicateCheck({this.mobileMatches = const [], this.gstinMatches = const [], this.blocked = false});

  static String nameOf(Map<String, dynamic> m) {
    final code = m['customerCode']?.toString();
    final name = m['displayName']?.toString() ?? '';
    return code != null && code.isNotEmpty ? '$name ($code)' : name;
  }
}

class CustomerService {
  final ApiRequest _api = ApiRequest();

  /// Fetch paginated list of customers
  Future<List<CustomerModel>> getCustomers({
    int pageNumber = 0,
    int pageSize = 10,
    String? type,
    String? tag,
    String? role,
    String? query,
  }) async {
    try {
      final response = await _api.get(
        url: '${Urls.baseUrl}/api/v2/cargosetu/customer',
        queryParams: {
          'pageNumber': pageNumber,
          'pageSize': pageSize,
          if (type != null && type.isNotEmpty) 'type': type,
          if (tag != null && tag.isNotEmpty) 'tag': tag,
          if (role != null && role.isNotEmpty) 'role': role,
          if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
        },
      );

      if (response.statusCode == 200 && response.data != null) {
        final body = response.data;
        dynamic rawData = body is Map ? (body['data'] ?? body['dataList'] ?? body) : body;

        List items = [];
        if (rawData is Map && rawData['content'] is List) {
          items = rawData['content'] as List;
        } else if (rawData is List) {
          items = rawData;
        }

        return items
            .whereType<Map<String, dynamic>>()
            .map((e) => CustomerModel.fromJson(e))
            .toList();
      }
      return [];
    } catch (e) {
      log('❌ Fetch customers error: $e');
      rethrow;
    }
  }

  /// Get single customer details by UUID
  Future<CustomerModel?> getCustomerByUuid(String uuid) async {
    try {
      final response = await _api.get(
        url: '${Urls.baseUrl}/api/v2/cargosetu/customer/$uuid',
      );

      if (response.statusCode == 200 && response.data != null) {
        final body = response.data;
        final data = body is Map ? (body['data'] ?? body) : body;
        if (data is Map<String, dynamic>) {
          return CustomerModel.fromJson(data);
        }
      }
      return null;
    } catch (e) {
      log('❌ Get customer by UUID error: $e');
      rethrow;
    }
  }

  /// Create a new customer. A validation error from the server comes back as the result's message.
  Future<CustomerSaveResult> createCustomer(CustomerModel customer) async {
    try {
      final response = await _api.post(
        url: '${Urls.baseUrl}/api/v2/cargosetu/customer',
        data: customer.toJson(),
      );
      return _saveResult(response.statusCode, response.data);
    } catch (e) {
      log('❌ createCustomer error: $e');
      rethrow;
    }
  }

  /// Update an existing customer. A validation error from the server comes back as the result's message.
  Future<CustomerSaveResult> updateCustomer(CustomerModel customer) async {
    try {
      final response = await _api.put(
        url: '${Urls.baseUrl}/api/v2/cargosetu/customer',
        data: customer.toJson(),
      );
      return _saveResult(response.statusCode, response.data);
    } catch (e) {
      log('❌ updateCustomer error: $e');
      rethrow;
    }
  }

  CustomerSaveResult _saveResult(int? statusCode, dynamic body) {
    final message = body is Map ? body['responseMessege']?.toString() : null;
    if (statusCode == 200 || statusCode == 201) {
      if (body is Map && body['responseCode'] != null) {
        final code = body['responseCode'];
        return CustomerSaveResult(code == 200 || code == 201, message);
      }
      return CustomerSaveResult(true, message);
    }
    return CustomerSaveResult(false, message);
  }

  /// Customers of this company with the same mobile (warning) or GSTIN (blocks saving).
  Future<DuplicateCheck> checkDuplicate({String? mobileCode, String? mobile, String? gstin, int? excludeCustomerId}) async {
    try {
      final response = await _api.get(
        url: '${Urls.baseUrl}/api/v2/cargosetu/customer/check-duplicate',
        queryParams: {
          if (mobile != null && mobile.trim().isNotEmpty) 'mobile': mobile.trim(),
          if (mobile != null && mobileCode != null && mobileCode.isNotEmpty) 'mobileCode': mobileCode,
          if (gstin != null && gstin.trim().isNotEmpty) 'gstin': gstin.trim().toUpperCase(),
          if (excludeCustomerId != null) 'excludeCustomerId': excludeCustomerId,
        },
      );
      final data = response.data is Map ? (response.data as Map)['data'] : null;
      if (data is! Map) return const DuplicateCheck();
      List<Map<String, dynamic>> maps(dynamic v) =>
          v is List ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : [];
      return DuplicateCheck(
        mobileMatches: maps(data['mobileMatches']),
        gstinMatches: maps(data['gstinMatches']),
        blocked: data['blocked'] == true,
      );
    } catch (e) {
      // The server still blocks a duplicate GSTIN on save, so a failed check is not fatal.
      log('⚠️ Duplicate check failed: $e');
      return const DuplicateCheck();
    }
  }

  /// Delete customer
  Future<bool> deleteCustomer(CustomerModel customer) async {
    try {
      final response = await _api.delete(
        url: '${Urls.baseUrl}/api/v2/cargosetu/customer',
        data: customer.toDeletePayload(),
      );

      if (response.statusCode == 200) {
        final body = response.data;
        if (body is Map && body['responseCode'] != null) {
          return body['responseCode'] == 200;
        }
        return true;
      }
      return false;
    } catch (e) {
      log('❌ Delete customer error: $e');
      rethrow;
    }
  }

  /// Shifting type labels from the server option list SHIFTING_TYPE.
  Future<List<String>> getShiftingTypes() async {
    await OptionController.to.load(const ['SHIFTING_TYPE']);
    return OptionController.to.list('SHIFTING_TYPE').map((o) => o.label).toList();
  }
}
