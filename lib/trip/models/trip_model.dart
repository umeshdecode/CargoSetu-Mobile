import 'package:get/get.dart' show Trans;
/// Mirrors the backend TripStatus enum (com.cargosetu.model.TripStatus).
/// Kept as plain strings (not a Dart enum) so an unrecognised value from the
/// server never throws — it just won't match any of the known constants.
class TripStatus {
  static const created = 'CREATED';
  static const driverAssigned = 'DRIVER_ASSIGNED';
  static const vehicleAssigned = 'VEHICLE_ASSIGNED';
  static const readyForDispatch = 'READY_FOR_DISPATCH';
  static const started = 'STARTED';
  static const reachedPickup = 'REACHED_PICKUP';
  static const loading = 'LOADING';
  static const inTransit = 'IN_TRANSIT';
  static const reachedDestination = 'REACHED_DESTINATION';
  static const unloading = 'UNLOADING';
  static const completed = 'COMPLETED';
  static const closed = 'CLOSED';
  static const onHold = 'ON_HOLD';
  static const breakdown = 'BREAKDOWN';
  static const delayed = 'DELAYED';
  static const cancelled = 'CANCELLED';

  /// Staff-facing flow, in order. Interruption statuses (ON_HOLD/BREAKDOWN/
  /// DELAYED/CANCELLED) aren't part of this straight-line path.
  static const List<String> flow = [
    created,
    driverAssigned,
    vehicleAssigned,
    readyForDispatch,
    started,
    reachedPickup,
    loading,
    inTransit,
    reachedDestination,
    unloading,
    completed,
    closed,
  ];

  static String nextOf(String current) {
    final i = flow.indexOf(current);
    if (i < 0 || i >= flow.length - 1) return current;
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
      case closed:
        return 'Close Trip'.tr;
      default:
        return status;
    }
  }
}

class TripModel {
  final int? tripId;
  final String? tripNumber;
  final int? shiftingId;
  final int? driverId;
  final int? vehicleId;
  final String? plannedStartTime;
  final String? actualStartTime;
  final String? actualEndTime;
  final double? plannedDistanceKm;
  final double? actualDistanceKm;
  final String status;
  final String? remarks;
  final bool? active;

  TripModel({
    this.tripId,
    this.tripNumber,
    this.shiftingId,
    this.driverId,
    this.vehicleId,
    this.plannedStartTime,
    this.actualStartTime,
    this.actualEndTime,
    this.plannedDistanceKm,
    this.actualDistanceKm,
    this.status = TripStatus.created,
    this.remarks,
    this.active,
  });

  factory TripModel.fromJson(Map<String, dynamic> json) {
    return TripModel(
      tripId: json['tripId'] is int ? json['tripId'] : int.tryParse(json['tripId']?.toString() ?? ''),
      tripNumber: json['tripNumber']?.toString(),
      shiftingId: json['shiftingId'] is int ? json['shiftingId'] : int.tryParse(json['shiftingId']?.toString() ?? ''),
      driverId: json['driverId'] is int ? json['driverId'] : int.tryParse(json['driverId']?.toString() ?? ''),
      vehicleId: json['vehicleId'] is int ? json['vehicleId'] : int.tryParse(json['vehicleId']?.toString() ?? ''),
      plannedStartTime: json['plannedStartTime']?.toString(),
      actualStartTime: json['actualStartTime']?.toString(),
      actualEndTime: json['actualEndTime']?.toString(),
      plannedDistanceKm: json['plannedDistanceKm'] != null ? double.tryParse(json['plannedDistanceKm'].toString()) : null,
      actualDistanceKm: json['actualDistanceKm'] != null ? double.tryParse(json['actualDistanceKm'].toString()) : null,
      status: (json['status'] ?? TripStatus.created).toString(),
      remarks: json['remarks']?.toString(),
      active: json['active'] is bool ? json['active'] : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (tripId != null) 'tripId': tripId,
      if (tripNumber != null) 'tripNumber': tripNumber,
      if (shiftingId != null) 'shiftingId': shiftingId,
      if (driverId != null) 'driverId': driverId,
      if (vehicleId != null) 'vehicleId': vehicleId,
      'status': status,
      if (remarks != null) 'remarks': remarks,
    };
  }
}
