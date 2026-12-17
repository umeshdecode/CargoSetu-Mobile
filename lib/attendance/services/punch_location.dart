import 'package:dio/dio.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart' show Trans;

/// Where the phone is, for a punch.
class PunchPlace {
  final double latitude;
  final double longitude;
  final double accuracy;
  final bool mocked;
  final String? address;

  const PunchPlace({
    required this.latitude,
    required this.longitude,
    required this.accuracy,
    this.mocked = false,
    this.address,
  });
}

class PunchLocationException implements Exception {
  final String message;
  final bool openSettings;
  PunchLocationException(this.message, {this.openSettings = false});
  @override
  String toString() => message;
}

/// Gets the current location (asking for permission when needed) and a short address.
class PunchLocation {
  static Future<PunchPlace> current({bool withAddress = true}) async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw PunchLocationException('Turn on location to punch'.tr, openSettings: true);
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever) {
      throw PunchLocationException('Allow location for CargoSetu in phone settings to punch'.tr, openSettings: true);
    }
    if (permission != LocationPermission.always && permission != LocationPermission.whileInUse) {
      throw PunchLocationException('Allow location to punch'.tr);
    }
    final p = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 20)),
    );
    final address = withAddress ? await addressOf(p.latitude, p.longitude) : null;
    return PunchPlace(
      latitude: p.latitude,
      longitude: p.longitude,
      accuracy: p.accuracy,
      mocked: p.isMocked,
      address: address,
    );
  }

  /// A short address from OpenStreetMap (Photon reverse). Best effort: null when offline.
  static Future<String?> addressOf(double lat, double lng) async {
    try {
      final r = await Dio(BaseOptions(connectTimeout: const Duration(seconds: 4), receiveTimeout: const Duration(seconds: 4)))
          .get('https://photon.komoot.io/reverse', queryParameters: {'lat': lat, 'lon': lng, 'limit': 1});
      final features = r.data is Map ? (r.data['features'] as List?) : null;
      if (features == null || features.isEmpty) return null;
      final props = Map<String, dynamic>.from((features.first as Map)['properties'] as Map);
      final parts = <String>[];
      for (final k in ['name', 'street', 'district', 'locality', 'city', 'state']) {
        final v = props[k]?.toString();
        if (v != null && v.isNotEmpty && !parts.contains(v)) parts.add(v);
        if (parts.length >= 3) break;
      }
      return parts.isEmpty ? null : parts.join(', ');
    } catch (_) {
      return null;
    }
  }

  static Future<void> openSettings() => Geolocator.openLocationSettings();
}
