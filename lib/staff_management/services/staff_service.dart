import 'dart:developer';
import 'package:cargo_setu/network/api_request.dart';
import 'package:cargo_setu/profile/model/staff_model.dart';
import 'package:cargo_setu/util/url_const.dart';

/// Admin-facing CRUD for company staff, plus the role/department lookups
/// used to populate the staff form's pickers.
///
/// Endpoint reference:
/// - `GET    /api/v2/cargosetu/staff?page=&size=` (paginated — `Page<StaffDTO>`)
/// - `GET    /api/v2/cargosetu/staff/{staffId}`
/// - `POST   /api/v2/cargosetu/staff`
/// - `PUT    /api/v2/cargosetu/staff/{staffId}`
/// - `DELETE /api/v2/cargosetu/staff/{staffId}`
/// - `GET    /api/v2/cargosetu/role`
/// - `GET    /api/v2/cargosetu/department`
class StaffService {
  final ApiRequest _api = ApiRequest();

  /// Fetch all staff for the current company.
  ///
  /// The backend returns a Spring `Page<StaffDTO>`, so a single large page is
  /// requested (staff lists are small per company) and both the paginated
  /// (`content`) and flat-list response shapes are handled defensively.
  Future<List<StaffModel>> getStaff() async {
    try {
      final response = await _api.get(
        url: Urls.staff,
        queryParams: {'page': 0, 'size': 200},
      );

      if (response.statusCode == 200 && response.data != null) {
        final body = response.data;
        dynamic rawData = body is Map ? (body['data'] ?? body['dataList'] ?? body['content'] ?? body) : body;

        List items = [];
        if (rawData is List) {
          items = rawData;
        } else if (rawData is Map && rawData['content'] is List) {
          items = rawData['content'] as List;
        }

        return items
            .whereType<Map<String, dynamic>>()
            .map((e) => StaffModel.fromJson(e))
            .toList();
      }
      return [];
    } catch (e) {
      log('❌ getStaff error: $e');
      rethrow;
    }
  }

  /// Get single staff member by ID.
  Future<StaffModel?> getStaffById(int id) async {
    try {
      final response = await _api.get(url: Urls.staffById(id));
      if (response.statusCode == 200 && response.data != null) {
        final data = response.data is Map ? (response.data['data'] ?? response.data) : response.data;
        if (data is Map<String, dynamic>) {
          return StaffModel.fromJson(data);
        }
      }
      return null;
    } catch (e) {
      log('❌ getStaffById error: $e');
      rethrow;
    }
  }

  /// Create a new staff member.
  Future<StaffModel?> createStaff(Map<String, dynamic> payload) async {
    try {
      final response = await _api.post(url: Urls.staff, data: payload);

      if ((response.statusCode == 200 || response.statusCode == 201) && response.data != null) {
        final data = response.data is Map ? (response.data['data'] ?? response.data) : response.data;
        if (data is Map<String, dynamic>) {
          return StaffModel.fromJson(data);
        }
      }
      return null;
    } catch (e) {
      log('❌ createStaff error: $e');
      rethrow;
    }
  }

  /// Update an existing staff member.
  Future<StaffModel?> updateStaff(int id, Map<String, dynamic> payload) async {
    try {
      final response = await _api.put(url: Urls.staffById(id), data: payload);

      if (response.statusCode == 200 && response.data != null) {
        final data = response.data is Map ? (response.data['data'] ?? response.data) : response.data;
        if (data is Map<String, dynamic>) {
          return StaffModel.fromJson(data);
        }
      }
      return null;
    } catch (e) {
      log('❌ updateStaff error: $e');
      rethrow;
    }
  }

  /// Delete a staff member by ID.
  Future<bool> deleteStaff(int id) async {
    try {
      final response = await _api.delete(url: Urls.staffById(id));
      return response.statusCode == 200 || response.statusCode == 204;
    } catch (e) {
      log('❌ deleteStaff error: $e');
      rethrow;
    }
  }

  /// Fetch the roles available for assignment to staff.
  Future<List<StaffRole>> getRoles() async {
    try {
      final response = await _api.get(url: Urls.roles);
      if (response.statusCode == 200 && response.data != null) {
        final body = response.data;
        dynamic rawData = body is Map ? (body['data'] ?? body['dataList'] ?? body['content'] ?? body) : body;

        List items = [];
        if (rawData is List) {
          items = rawData;
        } else if (rawData is Map && rawData['content'] is List) {
          items = rawData['content'] as List;
        }

        return items.whereType<Map<String, dynamic>>().map((e) => StaffRole.fromJson(e)).toList();
      }
      return [];
    } catch (e) {
      log('❌ getRoles error: $e');
      return [];
    }
  }

  /// Fetch the departments available for assignment to staff.
  Future<List<StaffDepartment>> getDepartments() async {
    try {
      final response = await _api.get(url: Urls.departments);
      if (response.statusCode == 200 && response.data != null) {
        final body = response.data;
        dynamic rawData = body is Map ? (body['data'] ?? body['dataList'] ?? body['content'] ?? body) : body;

        List items = [];
        if (rawData is List) {
          items = rawData;
        } else if (rawData is Map && rawData['content'] is List) {
          items = rawData['content'] as List;
        }

        return items.whereType<Map<String, dynamic>>().map((e) => StaffDepartment.fromJson(e)).toList();
      }
      return [];
    } catch (e) {
      log('❌ getDepartments error: $e');
      return [];
    }
  }
}
