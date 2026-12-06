import 'dart:developer';
import 'dart:io';
import 'package:dio/dio.dart' show FormData, MultipartFile;
import 'package:cargo_setu/network/api_request.dart';
import 'package:cargo_setu/util/url_const.dart';
import '../models/driver_self_models.dart';

class DriverSelfService {
  final ApiRequest _api = ApiRequest();

  Future<DriverSelfProfile?> getProfile() async {
    try {
      final response = await _api.get(url: Urls.driverMeProfile);
      if (response.statusCode == 200 && response.data != null) {
        final data = response.data is Map ? (response.data['data'] ?? response.data) : response.data;
        if (data is Map<String, dynamic>) {
          return DriverSelfProfile.fromJson(data);
        }
      }
      return null;
    } catch (e) {
      log('❌ getProfile error: $e');
      rethrow;
    }
  }

  Future<bool> updateProfile({required String address}) async {
    try {
      final response = await _api.put(url: Urls.driverMeProfile, data: {'address': address});
      return response.statusCode == 200;
    } catch (e) {
      log('❌ updateProfile error: $e');
      rethrow;
    }
  }

  /// Returns null when no vehicle is currently assigned (404), rather than throwing.
  Future<DriverSelfVehicle?> getVehicle() async {
    try {
      final response = await _api.get(url: Urls.driverMeVehicle);
      if (response.statusCode == 200 && response.data != null) {
        final data = response.data is Map ? (response.data['data'] ?? response.data) : response.data;
        if (data is Map<String, dynamic>) {
          return DriverSelfVehicle.fromJson(data);
        }
      }
      return null;
    } catch (e) {
      log('❌ getVehicle error: $e');
      return null;
    }
  }

  Future<List<DriverSelfTrip>> getCurrentTrips() async {
    try {
      final response = await _api.get(url: Urls.driverMeTrip);
      if (response.statusCode == 200 && response.data != null) {
        final body = response.data;
        final rawData = body is Map ? (body['dataList'] ?? body['data'] ?? body) : body;
        if (rawData is List) {
          return rawData
              .whereType<Map<String, dynamic>>()
              .map((e) => DriverSelfTrip.fromJson(e))
              .toList();
        }
      }
      return [];
    } catch (e) {
      log('❌ getCurrentTrips error: $e');
      rethrow;
    }
  }

  Future<bool> uploadProofOfDelivery(int tripId, File photo) async {
    try {
      final formData = FormData.fromMap({
        'file': await MultipartFile.fromFile(photo.path, filename: photo.path.split('/').last),
      });
      final response = await _api.postMultipart(url: Urls.driverMeTripPod(tripId), data: formData);
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      log('❌ uploadProofOfDelivery error: $e');
      rethrow;
    }
  }

  Future<DriverSelfTrip?> updateTripStatus(int tripId, String status) async {
    try {
      final response = await _api.put(
        url: Urls.driverMeTripStatus(tripId),
        data: {'status': status},
      );
      if (response.statusCode == 200 && response.data != null) {
        final data = response.data is Map ? (response.data['data'] ?? response.data) : response.data;
        if (data is Map<String, dynamic>) {
          return DriverSelfTrip.fromJson(data);
        }
      }
      return null;
    } catch (e) {
      log('❌ updateTripStatus error: $e');
      rethrow;
    }
  }
}
