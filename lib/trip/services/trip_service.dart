import 'dart:developer';
import 'dart:io';
import 'package:dio/dio.dart' show FormData, MultipartFile;
import 'package:cargo_setu/network/api_request.dart';
import 'package:cargo_setu/util/url_const.dart';
import '../models/trip_model.dart';

class TripService {
  final ApiRequest _api = ApiRequest();

  /// Fetch all trips (no server-side filter/paging on this endpoint today).
  Future<List<TripModel>> getTrips() async {
    try {
      final response = await _api.get(url: Urls.trip);
      if (response.statusCode == 200 && response.data != null) {
        final body = response.data;
        final rawData = body is Map ? (body['data'] ?? body) : body;
        if (rawData is List) {
          return rawData
              .whereType<Map<String, dynamic>>()
              .map((e) => TripModel.fromJson(e))
              .toList();
        }
      }
      return [];
    } catch (e) {
      log('❌ getTrips error: $e');
      rethrow;
    }
  }

  /// Get a single trip by ID.
  Future<TripModel?> getTrip(int tripId) async {
    try {
      final response = await _api.get(url: Urls.tripById(tripId));
      if (response.statusCode == 200 && response.data != null) {
        final data = response.data is Map ? (response.data['data'] ?? response.data) : response.data;
        if (data is Map<String, dynamic>) {
          return TripModel.fromJson(data);
        }
      }
      return null;
    } catch (e) {
      log('❌ getTrip error: $e');
      rethrow;
    }
  }

  /// Advance (or otherwise update) a trip. The backend stamps actual start/end
  /// times, records status history, and fires lifecycle notifications itself
  /// when the status actually changes — this just sends the new status.
  Future<TripModel?> updateTrip(int tripId, Map<String, dynamic> payload) async {
    try {
      final response = await _api.put(url: Urls.tripById(tripId), data: payload);
      if (response.statusCode == 200 && response.data != null) {
        final data = response.data is Map ? (response.data['data'] ?? response.data) : response.data;
        if (data is Map<String, dynamic>) {
          return TripModel.fromJson(data);
        }
      }
      return null;
    } catch (e) {
      log('❌ updateTrip error: $e');
      rethrow;
    }
  }

  /// Upload a trip document (e.g. proof of delivery photo).
  Future<bool> uploadTripDocument({
    required int tripId,
    required File file,
    String? documentType,
  }) async {
    try {
      final formData = FormData.fromMap({
        'tripId': tripId,
        if (documentType != null) 'documentType': documentType,
        'file': await MultipartFile.fromFile(file.path, filename: file.path.split('/').last),
      });
      final response = await _api.postMultipart(url: Urls.tripDocument, data: formData);
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      log('❌ uploadTripDocument error: $e');
      rethrow;
    }
  }

  /// Push a live GPS ping for the given vehicle. Field names (`lat`/`lng`,
  /// not `latitude`/`longitude`) must match VehicleLocationController exactly.
  Future<bool> postVehicleLocation({
    required int vehicleId,
    required double latitude,
    required double longitude,
  }) async {
    try {
      final response = await _api.post(
        url: Urls.vehicleLocation,
        data: {
          'vehicleId': vehicleId,
          'lat': latitude,
          'lng': longitude,
        },
      );
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      log('❌ postVehicleLocation error: $e');
      return false;
    }
  }

  /// Latest known location for a vehicle. Unlike the rest of this API, this
  /// endpoint returns the VehicleLocation object directly, not wrapped in a
  /// GenericDataDTO envelope.
  Future<Map<String, dynamic>?> getVehicleLocation(int vehicleId) async {
    try {
      final response = await _api.get(url: Urls.vehicleLocationLatest(vehicleId));
      if (response.statusCode == 200 && response.data is Map<String, dynamic>) {
        return response.data as Map<String, dynamic>;
      }
      return null;
    } catch (e) {
      log('❌ getVehicleLocation error: $e');
      return null;
    }
  }
}
