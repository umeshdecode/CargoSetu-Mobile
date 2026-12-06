class DriverSelfProfile {
  final int? driverId;
  final String? name;
  final String? phoneNumber;
  final String? email;
  final String? licenseNumber;
  final String? licenseExpiryDate;
  final String? address;
  final String? status;
  final int? companyId;
  final String? companyName;

  DriverSelfProfile({
    this.driverId,
    this.name,
    this.phoneNumber,
    this.email,
    this.licenseNumber,
    this.licenseExpiryDate,
    this.address,
    this.status,
    this.companyId,
    this.companyName,
  });

  factory DriverSelfProfile.fromJson(Map<String, dynamic> json) {
    return DriverSelfProfile(
      driverId: json['driverId'] is int ? json['driverId'] : int.tryParse(json['driverId']?.toString() ?? ''),
      name: json['name']?.toString(),
      phoneNumber: json['phoneNumber']?.toString(),
      email: json['email']?.toString(),
      licenseNumber: json['licenseNumber']?.toString(),
      licenseExpiryDate: json['licenseExpiryDate']?.toString(),
      address: json['address']?.toString(),
      status: json['status']?.toString(),
      companyId: json['companyId'] is int ? json['companyId'] : int.tryParse(json['companyId']?.toString() ?? ''),
      companyName: json['companyName']?.toString(),
    );
  }
}

class DriverSelfVehicle {
  final int? vehicleId;
  final String? registrationNumber;
  final String? vehicleType;
  final String? model;
  final String? manufacturer;
  final int? capacityKg;
  final String? status;
  final String? truckType;
  final String? bodyType;
  final String? currentLocation;

  DriverSelfVehicle({
    this.vehicleId,
    this.registrationNumber,
    this.vehicleType,
    this.model,
    this.manufacturer,
    this.capacityKg,
    this.status,
    this.truckType,
    this.bodyType,
    this.currentLocation,
  });

  factory DriverSelfVehicle.fromJson(Map<String, dynamic> json) {
    return DriverSelfVehicle(
      vehicleId: json['vehicleId'] is int ? json['vehicleId'] : int.tryParse(json['vehicleId']?.toString() ?? ''),
      registrationNumber: json['registrationNumber']?.toString(),
      vehicleType: json['vehicleType']?.toString(),
      model: json['model']?.toString(),
      manufacturer: json['manufacturer']?.toString(),
      capacityKg: json['capacityKg'] is int ? json['capacityKg'] : int.tryParse(json['capacityKg']?.toString() ?? ''),
      status: json['status']?.toString(),
      truckType: json['truckType']?.toString(),
      bodyType: json['bodyType']?.toString(),
      currentLocation: json['currentLocation']?.toString(),
    );
  }
}

class DriverSelfTrip {
  final int? tripId;
  final String? tripNumber;
  final String status;
  final String? plannedStartTime;
  final String? actualStartTime;
  final String? remarks;
  final String? fromCity;
  final String? toCity;
  final String? fromAddress;
  final String? toAddress;
  final String? customerName;
  final int? vehicleId;
  final String? vehicleRegistrationNumber;

  DriverSelfTrip({
    this.tripId,
    this.tripNumber,
    required this.status,
    this.plannedStartTime,
    this.actualStartTime,
    this.remarks,
    this.fromCity,
    this.toCity,
    this.fromAddress,
    this.toAddress,
    this.customerName,
    this.vehicleId,
    this.vehicleRegistrationNumber,
  });

  factory DriverSelfTrip.fromJson(Map<String, dynamic> json) {
    return DriverSelfTrip(
      tripId: json['tripId'] is int ? json['tripId'] : int.tryParse(json['tripId']?.toString() ?? ''),
      tripNumber: json['tripNumber']?.toString(),
      status: (json['status'] ?? 'CREATED').toString(),
      plannedStartTime: json['plannedStartTime']?.toString(),
      actualStartTime: json['actualStartTime']?.toString(),
      remarks: json['remarks']?.toString(),
      fromCity: json['fromCity']?.toString(),
      toCity: json['toCity']?.toString(),
      fromAddress: json['fromAddress']?.toString(),
      toAddress: json['toAddress']?.toString(),
      customerName: json['customerName']?.toString(),
      vehicleId: json['vehicleId'] is int ? json['vehicleId'] : int.tryParse(json['vehicleId']?.toString() ?? ''),
      vehicleRegistrationNumber: json['vehicleRegistrationNumber']?.toString(),
    );
  }
}
