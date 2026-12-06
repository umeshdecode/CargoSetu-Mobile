class DriverModel {
  final int? id;
  final String name;
  final String phoneNumber;
  final String? phoneCode;
  final String? email;
  final String? licenseNumber;
  final String? licenseExpiryDate;
  final int? experienceYears;
  final String? address;
  final String status;
  final String? joiningDate;
  final String? createdAt;
  final String? updatedAt;

  /// Set once "Enable App Login" has been provisioned for this driver — see
  /// DriverProvisioningService (backend) and Driver.loginStaffId.
  final int? loginStaffId;

  DriverModel({
    this.id,
    required this.name,
    required this.phoneNumber,
    this.phoneCode,
    this.email,
    this.licenseNumber,
    this.licenseExpiryDate,
    this.experienceYears,
    this.address,
    this.status = 'ACTIVE',
    this.joiningDate,
    this.createdAt,
    this.updatedAt,
    this.loginStaffId,
  });

  bool get hasAppLogin => loginStaffId != null;

  String get initials {
    final parts = name.trim().split(' ');
    if (parts.length >= 2 && parts[0].isNotEmpty && parts[1].isNotEmpty) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return name.isNotEmpty ? name[0].toUpperCase() : 'D';
  }

  factory DriverModel.fromJson(Map<String, dynamic> json) {
    return DriverModel(
      id: json['id'] is int ? json['id'] : (json['id'] != null ? int.tryParse(json['id'].toString()) : null),
      name: (json['name'] ?? '').toString(),
      phoneNumber: (json['phoneNumber'] ?? '').toString(),
      phoneCode: json['phoneCountryCode']?.toString(),
      email: json['email']?.toString(),
      licenseNumber: json['licenseNumber']?.toString(),
      licenseExpiryDate: json['licenseExpiryDate']?.toString(),
      experienceYears: json['experienceYears'] != null
          ? int.tryParse(json['experienceYears'].toString())
          : null,
      address: json['address']?.toString(),
      status: (json['status'] ?? 'ACTIVE').toString(),
      joiningDate: json['joiningDate']?.toString(),
      createdAt: json['createdAt']?.toString(),
      updatedAt: json['updatedAt']?.toString(),
      loginStaffId: json['loginStaffId'] is int
          ? json['loginStaffId']
          : (json['loginStaffId'] != null ? int.tryParse(json['loginStaffId'].toString()) : null),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'name': name,
      'phoneNumber': phoneNumber,
      if (phoneCode != null) 'phoneCountryCode': phoneCode,
      if (email != null && email!.isNotEmpty) 'email': email,
      if (licenseNumber != null && licenseNumber!.isNotEmpty) 'licenseNumber': licenseNumber,
      if (licenseExpiryDate != null) 'licenseExpiryDate': licenseExpiryDate,
      if (experienceYears != null) 'experienceYears': experienceYears,
      if (address != null) 'address': address,
      'status': status,
      if (joiningDate != null) 'joiningDate': joiningDate,
    };
  }

  DriverModel copyWith({
    int? id,
    String? name,
    String? phoneNumber,
    String? phoneCode,
    String? email,
    String? licenseNumber,
    String? licenseExpiryDate,
    int? experienceYears,
    String? address,
    String? status,
    String? joiningDate,
    String? createdAt,
    String? updatedAt,
    int? loginStaffId,
  }) {
    return DriverModel(
      id: id ?? this.id,
      name: name ?? this.name,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      phoneCode: phoneCode ?? this.phoneCode,
      email: email ?? this.email,
      licenseNumber: licenseNumber ?? this.licenseNumber,
      licenseExpiryDate: licenseExpiryDate ?? this.licenseExpiryDate,
      experienceYears: experienceYears ?? this.experienceYears,
      address: address ?? this.address,
      status: status ?? this.status,
      joiningDate: joiningDate ?? this.joiningDate,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      loginStaffId: loginStaffId ?? this.loginStaffId,
    );
  }
}
