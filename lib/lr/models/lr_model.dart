/// LR (lorry receipt / consignment note), truck hire challan and POD, as the
/// backend's /lr and /challan endpoints send them. Totals, labels and numbers
/// come from the server.
library;

import 'package:get/get.dart' show Trans;

double? _d(dynamic v) => v == null ? null : (v is num ? v.toDouble() : double.tryParse(v.toString()));
int? _i(dynamic v) => v == null ? null : (v is num ? v.toInt() : int.tryParse(v.toString()));
String? _s(dynamic v) {
  final t = v?.toString();
  return t == null || t.trim().isEmpty ? null : t;
}

DateTime? _date(dynamic v) => v == null ? null : DateTime.tryParse(v.toString());
String? _day(DateTime? d) => d == null
    ? null
    : '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class LrStatus {
  static const draft = 'DRAFT';
  static const booked = 'BOOKED';
  static const inTransit = 'IN_TRANSIT';
  static const delivered = 'DELIVERED';
  static const cancelled = 'CANCELLED';
}

class ChallanStatus {
  static const draft = 'DRAFT';
  static const dispatched = 'DISPATCHED';
  static const arrived = 'ARRIVED';
}

/// A consignor, consignee or billing party: a picked customer ([customerId]) or a typed one-off party.
class LrParty {
  int? customerId;
  String? name;
  String? address;
  String? city;
  String? stateCode;
  String? pincode;
  String? gstin;
  String? phone;

  LrParty({this.customerId, this.name, this.address, this.city, this.stateCode, this.pincode, this.gstin, this.phone});

  factory LrParty.fromJson(Map<String, dynamic>? j) => j == null
      ? LrParty()
      : LrParty(
          customerId: _i(j['customerId']),
          name: _s(j['name']),
          address: _s(j['address']),
          city: _s(j['city']),
          stateCode: _s(j['stateCode']),
          pincode: _s(j['pincode']),
          gstin: _s(j['gstin']),
          phone: _s(j['phone']),
        );

  Map<String, dynamic> toJson() => {
        'customerId': customerId,
        'name': name,
        'address': address,
        'city': city,
        'stateCode': stateCode,
        'pincode': pincode,
        'gstin': gstin,
        'phone': phone,
      };

  bool get isEmpty => customerId == null && (name ?? '').trim().isEmpty;

  /// "City, PIN" style one-liner for cards.
  String get place => [city, pincode].where((e) => (e ?? '').isNotEmpty).join(' ');

  LrParty copy() => LrParty.fromJson(toJson());
}

class LrPackage {
  int? packageCount;
  String? packingType;
  String? packingTypeLabel;
  String? description;
  String? hsnCode;
  double? actualWeight;
  double? chargedWeight;

  LrPackage({this.packageCount, this.packingType, this.packingTypeLabel, this.description, this.hsnCode, this.actualWeight, this.chargedWeight});

  factory LrPackage.fromJson(Map<String, dynamic> j) => LrPackage(
        packageCount: _i(j['packageCount']),
        packingType: _s(j['packingType']),
        packingTypeLabel: _s(j['packingTypeLabel']),
        description: _s(j['description']),
        hsnCode: _s(j['hsnCode']),
        actualWeight: _d(j['actualWeight']),
        chargedWeight: _d(j['chargedWeight']),
      );

  Map<String, dynamic> toJson() => {
        'packageCount': packageCount,
        'packingType': packingType,
        'description': description,
        'hsnCode': hsnCode,
        'actualWeight': actualWeight,
        'chargedWeight': chargedWeight,
      };
}

class LrCharge {
  String? chargeCode;
  String? description;
  String? rateBasis;
  double? quantity;
  double? rate;
  double? amount;

  LrCharge({this.chargeCode, this.description, this.rateBasis, this.quantity, this.rate, this.amount});

  factory LrCharge.fromJson(Map<String, dynamic> j) => LrCharge(
        chargeCode: _s(j['chargeCode']),
        description: _s(j['description']),
        rateBasis: _s(j['rateBasis']),
        quantity: _d(j['quantity']),
        rate: _d(j['rate']),
        amount: _d(j['amount']),
      );

  Map<String, dynamic> toJson() => {
        'chargeCode': chargeCode,
        'description': description,
        'rateBasis': rateBasis,
        'quantity': quantity,
        'rate': rate,
      };

  /// Rate x quantity, as the server works it out (for the live total on screen).
  double get localAmount => ((rate ?? 0) * (quantity ?? 1) * 100).roundToDouble() / 100;
}

class LrModel {
  /// Language (EN / HI) for messages to the customer; null when not set. Filled on detail reads.
  String? customerLanguage;

  int? lrId;
  String? uuid;
  String? lrNo;
  String displayNo;
  DateTime? lrDate;
  String status;
  String? statusLabel;
  int? quotationId;
  String? quotationUuid;
  String? quotationNo;
  int? shiftingId;
  int? tripId;
  int? challanId;
  String? challanUuid;
  String? challanNo;
  int? customerId;

  LrParty consignor;
  LrParty consignee;
  String? billingParty;
  LrParty billing;
  String? payerName;

  String? fromCity;
  String? fromStateCode;
  String? toCity;
  String? toStateCode;

  int? vehicleId;
  String? vehicleNo;
  int? driverId;
  String? driverName;
  String? driverPhone;
  /// Driving licence printed on the LR; the server fills it from the picked driver.
  String? driverLicenseNo;
  /// Demurrage: free days after arrival, then this amount per day.
  int? demurrageFreeDays;
  double? demurragePerDay;

  String? goodsInvoiceNo;
  DateTime? goodsInvoiceDate;
  double? goodsValue;
  String? ewayBillNo;
  DateTime? ewayBillValidTill;
  double? declaredValue;

  String? paymentTerm;
  String? paymentTermLabel;
  String? gstPayer;
  String? riskType;
  String? insuranceCompany;
  String? insurancePolicyNo;
  double? insuranceAmount;

  List<LrPackage> packages;
  List<LrCharge> charges;
  int? totalPackages;
  double? totalActualWeight;
  double? totalChargedWeight;
  double? freightTotal;
  double? advanceReceived;
  double? balanceDue;
  String? remarks;
  /// The design (template) this LR's PDFs use; null = the company's default design.
  int? templateId;
  String? terms;

  DateTime? bookedAt;
  DateTime? dispatchedAt;
  DateTime? deliveredAt;
  DateTime? cancelledAt;
  String? cancelReason;
  String? cancelNote;

  String? podReceivedBy;
  String? podReceiverPhone;
  String? podCondition;
  String? podConditionLabel;
  String? podRemarks;
  bool hasPodPhoto;
  bool hasPodSignature;
  DateTime? createdAt;

  LrModel({
    this.lrId,
    this.uuid,
    this.lrNo,
    this.displayNo = 'Draft',
    this.lrDate,
    this.status = LrStatus.draft,
    this.statusLabel,
    this.quotationId,
    this.quotationUuid,
    this.quotationNo,
    this.shiftingId,
    this.tripId,
    this.challanId,
    this.challanUuid,
    this.challanNo,
    this.customerId,
    LrParty? consignor,
    LrParty? consignee,
    this.billingParty,
    LrParty? billing,
    this.payerName,
    this.fromCity,
    this.fromStateCode,
    this.toCity,
    this.toStateCode,
    this.vehicleId,
    this.vehicleNo,
    this.driverId,
    this.driverName,
    this.driverPhone,
    this.driverLicenseNo,
    this.demurrageFreeDays,
    this.demurragePerDay,
    this.goodsInvoiceNo,
    this.goodsInvoiceDate,
    this.goodsValue,
    this.ewayBillNo,
    this.ewayBillValidTill,
    this.declaredValue,
    this.paymentTerm,
    this.paymentTermLabel,
    this.gstPayer,
    this.riskType,
    this.insuranceCompany,
    this.insurancePolicyNo,
    this.insuranceAmount,
    List<LrPackage>? packages,
    List<LrCharge>? charges,
    this.totalPackages,
    this.totalActualWeight,
    this.totalChargedWeight,
    this.freightTotal,
    this.advanceReceived,
    this.balanceDue,
    this.remarks,
    this.templateId,
    this.terms,
    this.bookedAt,
    this.dispatchedAt,
    this.deliveredAt,
    this.cancelledAt,
    this.cancelReason,
    this.cancelNote,
    this.podReceivedBy,
    this.podReceiverPhone,
    this.podCondition,
    this.podConditionLabel,
    this.podRemarks,
    this.hasPodPhoto = false,
    this.hasPodSignature = false,
    this.createdAt,
  })  : consignor = consignor ?? LrParty(),
        consignee = consignee ?? LrParty(),
        billing = billing ?? LrParty(),
        packages = packages ?? [],
        charges = charges ?? [];

  factory LrModel.fromJson(Map<String, dynamic> j) {
    Map<String, dynamic>? m(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : null;
    List<Map<String, dynamic>> rows(dynamic v) =>
        (v as List? ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    return LrModel(
      lrId: _i(j['lrId']),
      uuid: _s(j['uuid']),
      lrNo: _s(j['lrNo']),
      displayNo: _s(j['displayNo']) ?? _s(j['lrNo']) ?? 'Draft'.tr,
      lrDate: _date(j['lrDate']),
      status: _s(j['status']) ?? LrStatus.draft,
      statusLabel: _s(j['statusLabel']),
      quotationId: _i(j['quotationId']),
      quotationUuid: _s(j['quotationUuid']),
      quotationNo: _s(j['quotationNo']),
      shiftingId: _i(j['shiftingId']),
      tripId: _i(j['tripId']),
      challanId: _i(j['challanId']),
      challanUuid: _s(j['challanUuid']),
      challanNo: _s(j['challanNo']),
      customerId: _i(j['customerId']),
      consignor: LrParty.fromJson(m(j['consignor'])),
      consignee: LrParty.fromJson(m(j['consignee'])),
      billingParty: _s(j['billingParty']),
      billing: LrParty.fromJson(m(j['billing'])),
      payerName: _s(j['payerName']),
      fromCity: _s(j['fromCity']),
      fromStateCode: _s(j['fromStateCode']),
      toCity: _s(j['toCity']),
      toStateCode: _s(j['toStateCode']),
      vehicleId: _i(j['vehicleId']),
      vehicleNo: _s(j['vehicleNo']),
      driverId: _i(j['driverId']),
      driverName: _s(j['driverName']),
      driverPhone: _s(j['driverPhone']),
      driverLicenseNo: _s(j['driverLicenseNo']),
      demurrageFreeDays: _i(j['demurrageFreeDays']),
      demurragePerDay: _d(j['demurragePerDay']),
      goodsInvoiceNo: _s(j['goodsInvoiceNo']),
      goodsInvoiceDate: _date(j['goodsInvoiceDate']),
      goodsValue: _d(j['goodsValue']),
      ewayBillNo: _s(j['ewayBillNo']),
      ewayBillValidTill: _date(j['ewayBillValidTill']),
      declaredValue: _d(j['declaredValue']),
      paymentTerm: _s(j['paymentTerm']),
      paymentTermLabel: _s(j['paymentTermLabel']),
      gstPayer: _s(j['gstPayer']),
      riskType: _s(j['riskType']),
      insuranceCompany: _s(j['insuranceCompany']),
      insurancePolicyNo: _s(j['insurancePolicyNo']),
      insuranceAmount: _d(j['insuranceAmount']),
      packages: rows(j['packages']).map(LrPackage.fromJson).toList(),
      charges: rows(j['charges']).map(LrCharge.fromJson).toList(),
      totalPackages: _i(j['totalPackages']),
      totalActualWeight: _d(j['totalActualWeight']),
      totalChargedWeight: _d(j['totalChargedWeight']),
      freightTotal: _d(j['freightTotal']),
      advanceReceived: _d(j['advanceReceived']),
      balanceDue: _d(j['balanceDue']),
      remarks: _s(j['remarks']),
      templateId: _i(j['templateId']),
      terms: _s(j['terms']),
      bookedAt: _date(j['bookedAt']),
      dispatchedAt: _date(j['dispatchedAt']),
      deliveredAt: _date(j['deliveredAt']),
      cancelledAt: _date(j['cancelledAt']),
      cancelReason: _s(j['cancelReason']),
      cancelNote: _s(j['cancelNote']),
      podReceivedBy: _s(j['podReceivedBy']),
      podReceiverPhone: _s(j['podReceiverPhone']),
      podCondition: _s(j['podCondition']),
      podConditionLabel: _s(j['podConditionLabel']),
      podRemarks: _s(j['podRemarks']),
      hasPodPhoto: j['hasPodPhoto'] == true,
      hasPodSignature: j['hasPodSignature'] == true,
      createdAt: _date(j['createdAt']),
    )..customerLanguage = j['customerLanguage'] as String?;
  }

  Map<String, dynamic> toJson() => {
        'lrDate': _day(lrDate),
        'quotationId': quotationId,
        'shiftingId': shiftingId,
        'tripId': tripId,
        'customerId': customerId,
        'consignor': consignor.toJson(),
        'consignee': consignee.toJson(),
        'billingParty': billingParty,
        'billing': billing.toJson(),
        'fromCity': fromCity,
        'fromStateCode': fromStateCode,
        'toCity': toCity,
        'toStateCode': toStateCode,
        'vehicleId': vehicleId,
        'vehicleNo': vehicleNo,
        'driverId': driverId,
        'driverName': driverName,
        'driverPhone': driverPhone,
        'driverLicenseNo': driverLicenseNo,
        'demurrageFreeDays': demurrageFreeDays,
        'demurragePerDay': demurragePerDay,
        'goodsInvoiceNo': goodsInvoiceNo,
        'goodsInvoiceDate': _day(goodsInvoiceDate),
        'goodsValue': goodsValue,
        'ewayBillNo': ewayBillNo,
        'ewayBillValidTill': _day(ewayBillValidTill),
        'declaredValue': declaredValue,
        'paymentTerm': paymentTerm,
        'gstPayer': gstPayer,
        'riskType': riskType,
        'insuranceCompany': insuranceCompany,
        'insurancePolicyNo': insurancePolicyNo,
        'insuranceAmount': insuranceAmount,
        'packages': packages.map((p) => p.toJson()).toList(),
        'charges': charges.map((c) => c.toJson()).toList(),
        'advanceReceived': advanceReceived,
        'remarks': remarks,
        'templateId': templateId,
        'terms': terms,
      };

  bool get isSaved => uuid != null;
  bool get isDraft => status == LrStatus.draft;
  bool get onDispatchedChallan => challanId != null && status != LrStatus.booked && status != LrStatus.draft;

  /// Draft and booked LRs can be edited until their challan leaves.
  bool get canEdit => status == LrStatus.draft || (status == LrStatus.booked);
  bool get canBook => status == LrStatus.draft;
  bool get canDispatch => status == LrStatus.booked && challanId == null;
  bool get canDeliver => status == LrStatus.booked || status == LrStatus.inTransit;
  bool get canCancel => status == LrStatus.booked;

  String get route => '${fromCity ?? '-'} → ${toCity ?? '-'}';
}

class LrPage {
  final List<LrModel> items;
  final int totalPages;
  final int total;
  LrPage(this.items, this.totalPages, this.total);
}

class ChallanModel {
  int? challanId;
  String? uuid;
  String? challanNo;
  String displayNo;
  DateTime? challanDate;
  String status;
  String? statusLabel;
  String? vehicleSource;
  int? vehicleId;
  String? vehicleNo;
  String? ownerName;
  String? ownerPhone;
  String? ownerPan;
  String? brokerName;
  String? brokerPhone;

  /// True once the hire of a hired truck is fully paid (hire slip settled).
  bool settled;
  int? driverId;
  String? driverName;
  String? driverPhone;
  String? driverLicenseNo;
  String? fromCity;
  String? toCity;
  double? hireAmount;
  double? advanceAmount;
  double? balanceAmount;
  String? remarks;
  List<String> lrUuids;
  List<LrModel> lrs;
  int? totalPackages;
  double? totalWeight;
  DateTime? dispatchedAt;
  DateTime? arrivedAt;

  ChallanModel({
    this.challanId,
    this.uuid,
    this.challanNo,
    this.displayNo = 'Draft',
    this.challanDate,
    this.status = ChallanStatus.draft,
    this.statusLabel,
    this.vehicleSource,
    this.vehicleId,
    this.vehicleNo,
    this.ownerName,
    this.ownerPhone,
    this.ownerPan,
    this.brokerName,
    this.brokerPhone,
    this.settled = false,
    this.driverId,
    this.driverName,
    this.driverPhone,
    this.driverLicenseNo,
    this.fromCity,
    this.toCity,
    this.hireAmount,
    this.advanceAmount,
    this.balanceAmount,
    this.remarks,
    List<String>? lrUuids,
    List<LrModel>? lrs,
    this.totalPackages,
    this.totalWeight,
    this.dispatchedAt,
    this.arrivedAt,
  })  : lrUuids = lrUuids ?? [],
        lrs = lrs ?? [];

  factory ChallanModel.fromJson(Map<String, dynamic> j) => ChallanModel(
        challanId: _i(j['challanId']),
        uuid: _s(j['uuid']),
        challanNo: _s(j['challanNo']),
        displayNo: _s(j['displayNo']) ?? 'Draft',
        challanDate: _date(j['challanDate']),
        status: _s(j['status']) ?? ChallanStatus.draft,
        statusLabel: _s(j['statusLabel']),
        vehicleSource: _s(j['vehicleSource']),
        vehicleId: _i(j['vehicleId']),
        vehicleNo: _s(j['vehicleNo']),
        ownerName: _s(j['ownerName']),
        ownerPhone: _s(j['ownerPhone']),
        ownerPan: _s(j['ownerPan']),
        brokerName: _s(j['brokerName']),
        brokerPhone: _s(j['brokerPhone']),
        settled: j['settled'] == true,
        driverId: _i(j['driverId']),
        driverName: _s(j['driverName']),
        driverPhone: _s(j['driverPhone']),
        driverLicenseNo: _s(j['driverLicenseNo']),
        fromCity: _s(j['fromCity']),
        toCity: _s(j['toCity']),
        hireAmount: _d(j['hireAmount']),
        advanceAmount: _d(j['advanceAmount']),
        balanceAmount: _d(j['balanceAmount']),
        remarks: _s(j['remarks']),
        lrUuids: (j['lrUuids'] as List? ?? const []).map((e) => e.toString()).toList(),
        lrs: (j['lrs'] as List? ?? const [])
            .whereType<Map>()
            .map((e) => LrModel.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        totalPackages: _i(j['totalPackages']),
        totalWeight: _d(j['totalWeight']),
        dispatchedAt: _date(j['dispatchedAt']),
        arrivedAt: _date(j['arrivedAt']),
      );

  Map<String, dynamic> toJson() => {
        'challanDate': _day(challanDate),
        'vehicleSource': vehicleSource,
        'vehicleId': vehicleId,
        'vehicleNo': vehicleNo,
        'ownerName': ownerName,
        'ownerPhone': ownerPhone,
        'ownerPan': ownerPan,
        'brokerName': brokerName,
        'brokerPhone': brokerPhone,
        'driverId': driverId,
        'driverName': driverName,
        'driverPhone': driverPhone,
        'driverLicenseNo': driverLicenseNo,
        'fromCity': fromCity,
        'toCity': toCity,
        'hireAmount': hireAmount,
        'advanceAmount': advanceAmount,
        'remarks': remarks,
        'lrUuids': lrUuids,
      };

  bool get isSaved => uuid != null;
  bool get isDraft => status == ChallanStatus.draft;
  String get route => '${fromCity ?? '-'} → ${toCity ?? '-'}';
}

class ChallanPage {
  final List<ChallanModel> items;
  final int totalPages;
  final int total;
  ChallanPage(this.items, this.totalPages, this.total);
}
