import 'dart:async';
import 'dart:io';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:cargo_setu/network/api_request.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import '../models/trip_model.dart';
import '../services/trip_service.dart';

/// Drives a single trip's status flow and, while IN_TRANSIT, periodically
/// pushes the device's current location as the trip's vehicle location.
///
/// Scoped to foreground use only: the ping timer runs while this controller
/// (and therefore its screen) is alive, not as a background service.
class TripController extends GetxController {
  final TripService _service = TripService();
  final int tripId;

  TripController(this.tripId);

  final Rx<TripModel?> trip = Rx<TripModel?>(null);
  final RxBool isLoading = false.obs;
  final RxBool isAdvancing = false.obs;
  final RxBool isUploadingDocument = false.obs;
  final RxString error = ''.obs;

  final Rx<double?> currentLat = Rx<double?>(null);
  final Rx<double?> currentLng = Rx<double?>(null);

  Timer? _locationTimer;
  static const _pingInterval = Duration(seconds: 30);

  @override
  void onInit() {
    super.onInit();
    loadTrip();
  }

  @override
  void onClose() {
    _locationTimer?.cancel();
    super.onClose();
  }

  Future<void> loadTrip() async {
    isLoading.value = true;
    error.value = '';
    try {
      trip.value = await _service.getTrip(tripId);
      _syncLocationTimer();
      if (trip.value?.vehicleId != null) {
        await _loadLastKnownLocation(trip.value!.vehicleId!);
      }
    } catch (e) {
      error.value = ApiRequest.formatErrorMessage(e, defaultMessage: 'Unable to load trip.'.tr);
    } finally {
      isLoading.value = false;
    }
  }

  /// Advance the trip to its next status in the staff-facing flow.
  Future<void> advanceStatus() async {
    final current = trip.value;
    if (current?.tripId == null) return;

    final next = TripStatus.nextOf(current!.status);
    if (next == current.status) return;

    isAdvancing.value = true;
    try {
      final updated = await _service.updateTrip(current.tripId!, {'status': next});
      if (updated != null) {
        trip.value = updated;
        _syncLocationTimer();
        AppSnackbar.success('Trip is now @label'.trParams({'label': '${TripStatus.label(next)}'}));
      } else {
        AppSnackbar.error('Unable to update trip status.'.tr);
      }
    } catch (e) {
      AppSnackbar.error(ApiRequest.formatErrorMessage(e, defaultMessage: 'Unable to update trip status.'.tr));
    } finally {
      isAdvancing.value = false;
    }
  }

  /// Capture a proof-of-delivery photo and attach it to the trip.
  Future<void> uploadProofOfDelivery(File photo) async {
    final current = trip.value;
    if (current?.tripId == null) return;

    isUploadingDocument.value = true;
    try {
      final ok = await _service.uploadTripDocument(
        tripId: current!.tripId!,
        file: photo,
        documentType: 'POD',
      );
      if (ok) {
        AppSnackbar.success('Proof of delivery uploaded.'.tr);
      } else {
        AppSnackbar.error('Unable to upload proof of delivery.'.tr);
      }
    } catch (e) {
      AppSnackbar.error(ApiRequest.formatErrorMessage(e, defaultMessage: 'Unable to upload proof of delivery.'.tr));
    } finally {
      isUploadingDocument.value = false;
    }
  }

  /// Start/stop the periodic GPS ping to match whether the trip is IN_TRANSIT.
  void _syncLocationTimer() {
    final status = trip.value?.status;
    final vehicleId = trip.value?.vehicleId;
    final shouldTrack = status == TripStatus.inTransit && vehicleId != null;

    if (shouldTrack && _locationTimer == null) {
      _pingLocation();
      _locationTimer = Timer.periodic(_pingInterval, (_) => _pingLocation());
    } else if (!shouldTrack && _locationTimer != null) {
      _locationTimer?.cancel();
      _locationTimer = null;
    }
  }

  Future<void> _pingLocation() async {
    final vehicleId = trip.value?.vehicleId;
    if (vehicleId == null) return;

    try {
      final hasPermission = await _ensureLocationPermission();
      if (!hasPermission) return;

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
      );
      currentLat.value = position.latitude;
      currentLng.value = position.longitude;

      await _service.postVehicleLocation(
        vehicleId: vehicleId,
        latitude: position.latitude,
        longitude: position.longitude,
      );
    } catch (_) {
      // Best-effort: a missed ping just means a slightly stale map for viewers.
    }
  }

  Future<void> _loadLastKnownLocation(int vehicleId) async {
    final data = await _service.getVehicleLocation(vehicleId);
    if (data == null) return;
    final lat = data['latitude'] != null ? double.tryParse(data['latitude'].toString()) : null;
    final lng = data['longitude'] != null ? double.tryParse(data['longitude'].toString()) : null;
    if (lat != null && lng != null) {
      currentLat.value = lat;
      currentLng.value = lng;
    }
  }

  Future<bool> _ensureLocationPermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) return false;

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    return permission == LocationPermission.always || permission == LocationPermission.whileInUse;
  }
}
