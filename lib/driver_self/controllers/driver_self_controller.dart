import 'dart:async';
import 'dart:io';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:cargo_setu/network/api_request.dart';
import 'package:cargo_setu/trip/services/trip_service.dart' show TripService;
import 'package:cargo_setu/widgets/app_snackbar.dart';
import '../models/driver_self_models.dart';
import '../services/driver_self_service.dart';

/// Status flow mirrors com.cargosetu.model.TripStatus / TripStateMachine on the backend.
class DriverTripStatus {
  static const started = 'STARTED';
  static const reachedPickup = 'REACHED_PICKUP';
  static const loading = 'LOADING';
  static const inTransit = 'IN_TRANSIT';
  static const reachedDestination = 'REACHED_DESTINATION';
  static const unloading = 'UNLOADING';
  static const completed = 'COMPLETED';

  static const List<String> flow = [
    started,
    reachedPickup,
    loading,
    inTransit,
    reachedDestination,
    unloading,
    completed,
  ];

  static String? nextOf(String current) {
    final i = flow.indexOf(current);
    if (i < 0 || i >= flow.length - 1) return null;
    return flow[i + 1];
  }

  static String label(String status) {
    switch (status) {
      case started:
        return 'Start Trip'.tr;
      case reachedPickup:
        return 'Reached Pickup'.tr;
      case loading:
        return 'Begin Loading'.tr;
      case inTransit:
        return 'In Transit'.tr;
      case reachedDestination:
        return 'Reached Destination'.tr;
      case unloading:
        return 'Begin Unloading'.tr;
      case completed:
        return 'Complete'.tr;
      default:
        return status;
    }
  }
}

class DriverSelfController extends GetxController {
  final DriverSelfService _service = DriverSelfService();
  // Reused only for the vehicle-location ping/read endpoints (ungated for any
  // logged-in account) — never for its trip-status endpoints, which a DRIVER
  // token cannot reach (see DriverMeController's own status/pod endpoints).
  final TripService _sharedTripService = TripService();

  final Rx<DriverSelfProfile?> profile = Rx<DriverSelfProfile?>(null);
  final Rx<DriverSelfVehicle?> vehicle = Rx<DriverSelfVehicle?>(null);
  final RxList<DriverSelfTrip> trips = <DriverSelfTrip>[].obs;

  final RxBool isLoading = false.obs;
  final RxBool isAdvancing = false.obs;
  final RxBool isUploadingPod = false.obs;
  final RxString error = ''.obs;

  final Rx<double?> currentLat = Rx<double?>(null);
  final Rx<double?> currentLng = Rx<double?>(null);

  Timer? _locationTimer;
  static const _pingInterval = Duration(seconds: 30);

  @override
  void onInit() {
    super.onInit();
    loadAll();
  }

  @override
  void onClose() {
    _locationTimer?.cancel();
    super.onClose();
  }

  Future<void> loadAll() async {
    isLoading.value = true;
    error.value = '';
    try {
      final results = await Future.wait([
        _service.getProfile(),
        _service.getVehicle(),
        _service.getCurrentTrips(),
      ]);
      profile.value = results[0] as DriverSelfProfile?;
      vehicle.value = results[1] as DriverSelfVehicle?;
      trips.value = results[2] as List<DriverSelfTrip>;
      await _syncLocationTimer();
    } catch (e) {
      error.value = ApiRequest.formatErrorMessage(e, defaultMessage: 'Unable to load your details.'.tr);
    } finally {
      isLoading.value = false;
    }
  }

  DriverSelfTrip? get activeTrip => trips.isEmpty ? null : trips.first;

  Future<void> advanceTrip(DriverSelfTrip trip) async {
    if (trip.tripId == null) return;
    final next = DriverTripStatus.nextOf(trip.status);
    if (next == null) return;

    isAdvancing.value = true;
    try {
      await _service.updateTripStatus(trip.tripId!, next);
      AppSnackbar.success('Trip is now @label'.trParams({'label': '${DriverTripStatus.label(next)}'}));
      await loadAll();
    } catch (e) {
      AppSnackbar.error(ApiRequest.formatErrorMessage(e, defaultMessage: 'Unable to update trip status.'.tr));
    } finally {
      isAdvancing.value = false;
    }
  }

  Future<void> uploadProofOfDelivery(DriverSelfTrip trip, File photo) async {
    if (trip.tripId == null) return;
    isUploadingPod.value = true;
    try {
      final ok = await _service.uploadProofOfDelivery(trip.tripId!, photo);
      if (ok) {
        AppSnackbar.success('Proof of delivery uploaded.'.tr);
      } else {
        AppSnackbar.error('Unable to upload proof of delivery.'.tr);
      }
    } catch (e) {
      AppSnackbar.error(ApiRequest.formatErrorMessage(e, defaultMessage: 'Unable to upload proof of delivery.'.tr));
    } finally {
      isUploadingPod.value = false;
    }
  }

  /// Starts/stops the periodic GPS ping to match whether the active trip is IN_TRANSIT.
  Future<void> _syncLocationTimer() async {
    final trip = activeTrip;
    final shouldTrack = trip != null && trip.status == DriverTripStatus.inTransit && trip.vehicleId != null;

    if (shouldTrack && _locationTimer == null) {
      await _pingLocation(trip.vehicleId!);
      _locationTimer = Timer.periodic(_pingInterval, (_) => _pingLocation(trip.vehicleId!));
    } else if (!shouldTrack && _locationTimer != null) {
      _locationTimer?.cancel();
      _locationTimer = null;
    }
  }

  Future<void> _pingLocation(int vehicleId) async {
    try {
      if (!await _ensureLocationPermission()) return;

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
      );
      currentLat.value = position.latitude;
      currentLng.value = position.longitude;

      await _sharedTripService.postVehicleLocation(
        vehicleId: vehicleId,
        latitude: position.latitude,
        longitude: position.longitude,
      );
    } catch (_) {
      // Best-effort: a missed ping just means a slightly stale map for viewers.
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
