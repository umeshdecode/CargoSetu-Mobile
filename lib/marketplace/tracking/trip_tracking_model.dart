/// One trip as the order screen shows it: six steps, where the truck is, who to call.
/// Mirrors the backend's TripTrackingResponse.
class TripStepModel {
  final int number;
  final String code;
  final bool done;
  final bool current;
  final DateTime? at;

  const TripStepModel({required this.number, required this.code, this.done = false, this.current = false, this.at});

  factory TripStepModel.fromJson(Map<String, dynamic> j) => TripStepModel(
        number: (j['number'] as num?)?.toInt() ?? 0,
        code: j['code']?.toString() ?? '',
        done: j['done'] == true,
        current: j['current'] == true,
        at: TripTrackingModel.parseTime(j['at']),
      );
}

class TripTrackingModel {
  static const stepCodes = [
    'ORDER_CONFIRMED',
    'REACHED_LOADING',
    'LOADING_COMPLETED',
    'IN_TRANSIT',
    'REACHED_UNLOADING',
    'DELIVERED',
  ];

  final int? tripId;
  final String? tripNumber;
  final int? bookingId;
  final String? bookingNumber;
  final String? status;
  final int step;
  final String? exception;
  final List<TripStepModel> steps;
  final String? startCity;
  final String? startAddress;
  final double? startLat;
  final double? startLng;
  final String? endCity;
  final String? endAddress;
  final double? endLat;
  final double? endLng;
  final String? vehicleNumber;
  final String? driverName;
  final String? driverPhone;
  final bool locationShared;
  final double? lat;
  final double? lng;
  final DateTime? locationAt;
  final int? minutesSinceLocation;
  final bool locationStale;
  final bool transporterView;

  const TripTrackingModel({
    this.tripId,
    this.tripNumber,
    this.bookingId,
    this.bookingNumber,
    this.status,
    this.step = 1,
    this.exception,
    this.steps = const [],
    this.startCity,
    this.startAddress,
    this.startLat,
    this.startLng,
    this.endCity,
    this.endAddress,
    this.endLat,
    this.endLng,
    this.vehicleNumber,
    this.driverName,
    this.driverPhone,
    this.locationShared = false,
    this.lat,
    this.lng,
    this.locationAt,
    this.minutesSinceLocation,
    this.locationStale = false,
    this.transporterView = false,
  });

  bool get hasLocation => lat != null && lng != null;
  bool get delivered => step >= 6;

  /// The step after the current one (what the driver marks next), or null when delivered.
  String? get nextStepCode => step >= 1 && step < 6 ? stepCodes[step] : null;

  /// The phone should keep sending its location: from booking until delivery.
  bool get phoneShouldTrack => step >= 1 && step < 6 && exception != 'CANCELLED';

  static DateTime? parseTime(dynamic v) {
    if (v == null) return null;
    if (v is List && v.length >= 3) {
      final n = v.map((e) => (e as num).toInt()).toList();
      return DateTime(n[0], n[1], n[2], n.length > 3 ? n[3] : 0, n.length > 4 ? n[4] : 0, n.length > 5 ? n[5] : 0);
    }
    return DateTime.tryParse(v.toString());
  }

  static double? _d(dynamic v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}');

  factory TripTrackingModel.fromJson(Map<String, dynamic> j) {
    final rawSteps = j['steps'];
    return TripTrackingModel(
      tripId: (j['tripId'] as num?)?.toInt(),
      tripNumber: j['tripNumber']?.toString(),
      bookingId: (j['bookingId'] as num?)?.toInt(),
      bookingNumber: j['bookingNumber']?.toString(),
      status: j['status']?.toString(),
      step: (j['step'] as num?)?.toInt() ?? 1,
      exception: j['exception']?.toString(),
      steps: rawSteps is List
          ? rawSteps.whereType<Map>().map((e) => TripStepModel.fromJson(Map<String, dynamic>.from(e))).toList()
          : const [],
      startCity: j['startCity']?.toString(),
      startAddress: j['startAddress']?.toString(),
      startLat: _d(j['startLat']),
      startLng: _d(j['startLng']),
      endCity: j['endCity']?.toString(),
      endAddress: j['endAddress']?.toString(),
      endLat: _d(j['endLat']),
      endLng: _d(j['endLng']),
      vehicleNumber: j['vehicleNumber']?.toString(),
      driverName: j['driverName']?.toString(),
      driverPhone: j['driverPhone']?.toString(),
      locationShared: j['locationShared'] == true,
      lat: _d(j['lat']),
      lng: _d(j['lng']),
      locationAt: parseTime(j['locationAt']),
      minutesSinceLocation: (j['minutesSinceLocation'] as num?)?.toInt(),
      locationStale: j['locationStale'] == true,
      transporterView: j['transporterView'] == true,
    );
  }
}

/// A point the driver's phone took, waiting to be sent.
class TrackPoint {
  final double lat;
  final double lng;
  final double? accuracy;
  final DateTime at;

  const TrackPoint(this.lat, this.lng, this.at, {this.accuracy});

  Map<String, dynamic> toJson() => {
        'lat': lat,
        'lng': lng,
        if (accuracy != null) 'accuracy': accuracy,
        'at': at.millisecondsSinceEpoch,
      };

  factory TrackPoint.fromJson(Map<String, dynamic> j) => TrackPoint(
        (j['lat'] as num).toDouble(),
        (j['lng'] as num).toDouble(),
        DateTime.fromMillisecondsSinceEpoch((j['at'] as num).toInt()),
        accuracy: (j['accuracy'] as num?)?.toDouble(),
      );
}
