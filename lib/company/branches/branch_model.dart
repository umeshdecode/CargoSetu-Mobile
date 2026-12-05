/// A branch office of the company (`/api/v2/cargosetu/branches`).
class BranchModel {
  final int? branchId;
  final String branchName;
  final String? branchCode;
  final String? contactPerson;
  final String mobile;
  final String? email;
  final String? gstNumber;
  final String? addressLine1;
  final String? city;
  final String? state;
  final String? country;
  final String? pincode;

  /// The company's main branch (head office). Only one per company.
  final bool headOffice;
  final int? companyId;

  const BranchModel({
    this.branchId,
    required this.branchName,
    this.branchCode,
    this.contactPerson,
    required this.mobile,
    this.email,
    this.gstNumber,
    this.addressLine1,
    this.city,
    this.state,
    this.country,
    this.pincode,
    this.headOffice = false,
    this.companyId,
  });

  factory BranchModel.fromJson(Map<String, dynamic> json) {
    String? str(String k) {
      final v = json[k];
      if (v == null) return null;
      final t = v.toString().trim();
      return t.isEmpty ? null : t;
    }

    int? asInt(dynamic v) => v is int ? v : int.tryParse('${v ?? ''}');

    return BranchModel(
      branchId: asInt(json['branchId']),
      branchName: str('branchName') ?? '',
      branchCode: str('branchCode'),
      contactPerson: str('contactPerson'),
      mobile: str('mobile') ?? '',
      email: str('email'),
      gstNumber: str('gstNumber'),
      addressLine1: str('addressLine1'),
      city: str('city'),
      state: str('state'),
      country: str('country'),
      pincode: str('pincode'),
      headOffice: json['headOffice'] == true,
      companyId: asInt(json['companyId']),
    );
  }

  Map<String, dynamic> toJson() => {
        if (branchId != null) 'branchId': branchId,
        'branchName': branchName,
        'branchCode': branchCode,
        'contactPerson': contactPerson,
        'mobile': mobile,
        'email': email,
        'gstNumber': gstNumber,
        'addressLine1': addressLine1,
        'city': city,
        'state': state,
        'country': country,
        'pincode': pincode,
        'headOffice': headOffice,
        'active': true,
        if (companyId != null) 'companyId': companyId,
      };

  String get cityLine =>
      [city, state].whereType<String>().where((e) => e.isNotEmpty).join(', ');
}
