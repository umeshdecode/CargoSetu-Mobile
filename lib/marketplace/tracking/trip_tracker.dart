import 'dart:async';
import 'dart:developer';

import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

import '../services/marketplace_service.dart';
import 'trip_tracking_model.dart';

/// Sends the driver's phone location for a marketplace trip, also with the screen off.
///
/// Android runs it as a foreground service with a permanent notification ("Trip in progress"),
/// so the phone keeps sending while the driver uses other apps or locks the screen. Points are
/// kept on the phone while there is no network and sent together later. Tracking stops by itself
/// when the server says the trip is delivered or cancelled.
class TripTracker extends GetxService {
  static const _storeTripKey = 'mkt_tracking_trip_id';
  static const sendEvery = Duration(minutes: 2);
  static const _maxBuffer = 500;

  static TripTracker get to =>
      Get.isRegistered<TripTracker>() ? Get.find<TripTracker>() : Get.put(TripTracker(), permanent: true);

  /// [remember] keeps the trip id on the phone so tracking resumes after a restart (off in tests).
  TripTracker({MarketplaceService? service, Stream<TrackPoint> Function()? positions, this.remember = true})
      : _service = service ?? MarketplaceService(),
        _positionsOverride = positions;

  final MarketplaceService _service;
  final Stream<TrackPoint> Function()? _positionsOverride;
  final bool remember;

  /// Trip being tracked now, or null.
  final RxnInt tripId = RxnInt();
  final Rxn<DateTime> lastSentAt = Rxn<DateTime>();
  final RxInt waiting = 0.obs;
  /// Why tracking could not start (permission off, GPS off), shown on the driver screen.
  final RxnString problem = RxnString();
  /// Step the server reported with the last batch.
  final RxInt serverStep = 0.obs;

  final List<TrackPoint> _buffer = [];
  StreamSubscription<TrackPoint>? _sub;
  Timer? _timer;
  bool _sending = false;

  bool get isRunning => tripId.value != null;

  GetStorage? get _store {
    try {
      return remember ? GetStorage() : null;
    } catch (_) {
      return null;
    }
  }

  /// Starts sending the location for [id]. Returns false (and fills [problem]) when it can't.
  Future<bool> start(int id, {bool askPermission = true}) async {
    if (tripId.value == id && _sub != null) return true;
    await stop(keepStored: false);
    if (_positionsOverride == null && !await _permissionOk(askPermission)) return false;
    problem.value = null;
    tripId.value = id;
    try {
      _store?.write(_storeTripKey, id);
    } catch (_) {}
    _sub = (_positionsOverride ?? _platformPositions)().listen(_onPoint, onError: (Object e) {
      log('Trip tracking position error: $e');
    });
    _timer = Timer.periodic(sendEvery, (_) => flush());
    return true;
  }

  /// Starts again after the app was closed and reopened during a trip.
  Future<void> resume() async {
    if (isRunning) return;
    final stored = _store?.read(_storeTripKey);
    final id = stored is int ? stored : int.tryParse('${stored ?? ''}');
    if (id != null) await start(id, askPermission: false);
  }

  Future<void> stop({bool keepStored = false}) async {
    await _sub?.cancel();
    _sub = null;
    _timer?.cancel();
    _timer = null;
    if (!keepStored) {
      try {
        _store?.remove(_storeTripKey);
      } catch (_) {}
    }
    tripId.value = null;
  }

  void _onPoint(TrackPoint p) {
    _buffer.add(p);
    if (_buffer.length > _maxBuffer) _buffer.removeRange(0, _buffer.length - _maxBuffer);
    waiting.value = _buffer.length;
    final last = lastSentAt.value;
    if (last == null || DateTime.now().difference(last) >= sendEvery) flush();
  }

  /// Sends what is waiting. Keeps the points when the network is down.
  Future<void> flush() async {
    final id = tripId.value;
    if (id == null || _sending || _buffer.isEmpty) return;
    _sending = true;
    final batch = List<TrackPoint>.of(_buffer);
    try {
      final res = await _service.sendDriverLocations(id, batch);
      if (res == null) return;
      _buffer.removeRange(0, batch.length.clamp(0, _buffer.length));
      waiting.value = _buffer.length;
      lastSentAt.value = DateTime.now();
      serverStep.value = res.step;
      if (!res.track) await stop();
    } finally {
      _sending = false;
    }
  }

  Future<bool> _permissionOk(bool ask) async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      problem.value = 'Turn on location (GPS) to share the truck location.'.tr;
      if (ask) await Geolocator.openLocationSettings();
      return false;
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied && ask) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever) {
      problem.value = 'Location permission is off for CargoSetu. Allow it in phone settings.'.tr;
      if (ask) await Geolocator.openAppSettings();
      return false;
    }
    if (permission == LocationPermission.denied) {
      problem.value = 'Allow location so the shipper can see the truck.'.tr;
      return false;
    }
    return true;
  }

  Stream<TrackPoint> _platformPositions() {
    final settings = GetPlatform.isAndroid
        ? AndroidSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 0,
            intervalDuration: sendEvery,
            foregroundNotificationConfig: ForegroundNotificationConfig(
              notificationTitle: 'Trip in progress'.tr,
              notificationText: 'CargoSetu is sharing the truck location with the order.'.tr,
              notificationChannelName: 'Trip tracking'.tr,
              enableWakeLock: true,
              setOngoing: true,
            ),
          )
        : const LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: 200);
    return Geolocator.getPositionStream(locationSettings: settings)
        .map((p) => TrackPoint(p.latitude, p.longitude, p.timestamp, accuracy: p.accuracy));
  }
}
