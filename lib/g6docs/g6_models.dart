/// Phase G6 documents as the server sends them: delivery run sheet, fleet documents and their
/// expiry sheet, damage claim, transit insurance certificate, service agreement and claim pack.
library;

double _z(dynamic v) => v == null ? 0 : (v is num ? v.toDouble() : double.tryParse(v.toString()) ?? 0);
double? _zn(dynamic v) => v == null ? null : _z(v);
int? _i(dynamic v) => v == null ? null : (v is num ? v.toInt() : int.tryParse(v.toString()));
String? _s(dynamic v) {
  final t = v?.toString();
  return t == null || t.trim().isEmpty ? null : t;
}

DateTime? _date(dynamic v) => v == null ? null : DateTime.tryParse(v.toString());
List<Map<String, dynamic>> _maps(dynamic v) =>
    (v as List? ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();

/// yyyy-MM-dd for the server.
String? apiDay(DateTime? d) => d == null
    ? null
    : '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// A page of a list endpoint.
class G6Page<T> {
  final List<T> items;
  final int totalPages;
  const G6Page(this.items, this.totalPages);
}

// ── Delivery run sheet ─────────────────────────────────────────────

class RunSheetStop {
  final int? stopId;
  final String? lrUuid;
  final String? lrNo;
  final String? consigneeName;
  final String? consigneePhone;
  final String? address;
  final int? packages;
  final double toCollect;
  String? result;
  final String? resultLabel;
  final String? resultColor;
  double? collected;
  String? receivedBy;
  String? note;
  final DateTime? reportedAt;

  RunSheetStop.fromJson(Map<String, dynamic> j)
      : stopId = _i(j['stopId']),
        lrUuid = _s(j['lrUuid']),
        lrNo = _s(j['lrNo']),
        consigneeName = _s(j['consigneeName']),
        consigneePhone = _s(j['consigneePhone']),
        address = _s(j['address']),
        packages = _i(j['packages']),
        toCollect = _z(j['toCollect']),
        result = _s(j['result']),
        resultLabel = _s(j['resultLabel']),
        resultColor = _s(j['resultColor']),
        collected = _zn(j['collected']),
        receivedBy = _s(j['receivedBy']),
        note = _s(j['note']),
        reportedAt = _date(j['reportedAt']);

  bool get isPending => result == null || result == 'PENDING';
}

class RunSheet {
  final String? uuid;
  final String? runSheetNo;
  final DateTime? runDate;
  final String? vehicleNo;
  final String? driverName;
  final String? driverPhone;
  final String? area;
  final int? startKm;
  final int? endKm;
  final String? remarks;
  final String status;
  final String? cancelNote;
  final List<RunSheetStop> stops;
  final int totalPackages;
  final double totalToCollect;
  final double totalCollected;
  final int delivered;
  final int pending;

  RunSheet.fromJson(Map<String, dynamic> j)
      : uuid = _s(j['uuid']),
        runSheetNo = _s(j['runSheetNo']),
        runDate = _date(j['runDate']),
        vehicleNo = _s(j['vehicleNo']),
        driverName = _s(j['driverName']),
        driverPhone = _s(j['driverPhone']),
        area = _s(j['area']),
        startKm = _i(j['startKm']),
        endKm = _i(j['endKm']),
        remarks = _s(j['remarks']),
        status = _s(j['status']) ?? 'OPEN',
        cancelNote = _s(j['cancelNote']),
        stops = _maps(j['stops']).map(RunSheetStop.fromJson).toList(),
        totalPackages = _i(j['totalPackages']) ?? 0,
        totalToCollect = _z(j['totalToCollect']),
        totalCollected = _z(j['totalCollected']),
        delivered = _i(j['delivered']) ?? 0,
        pending = _i(j['pending']) ?? 0;

  String get displayNo => runSheetNo ?? '-';
  bool get isOpen => status == 'OPEN';
}

/// An LR that can go on a run sheet.
class RunSheetCandidate {
  final String lrUuid;
  final String? lrNo;
  final DateTime? lrDate;
  final String? consigneeName;
  final String? toCity;
  final String? address;
  final int? packages;
  final double toCollect;
  final String? vehicleNo;

  RunSheetCandidate.fromJson(Map<String, dynamic> j)
      : lrUuid = j['lrUuid']?.toString() ?? '',
        lrNo = _s(j['lrNo']),
        lrDate = _date(j['lrDate']),
        consigneeName = _s(j['consigneeName']),
        toCity = _s(j['toCity']),
        address = _s(j['address']),
        packages = _i(j['packages']),
        toCollect = _z(j['toCollect']),
        vehicleNo = _s(j['vehicleNo']);
}

// ── Fleet documents ───────────────────────────────────────────────

class FleetDocument {
  String? uuid;
  int? vehicleId;
  String? vehicleNo;
  String? docType;
  String? docTypeLabel;
  String? docNo;
  String? issuer;
  DateTime? issuedOn;
  DateTime? validTill;
  double? amount;
  String? remarks;
  bool hasFile;
  String? fileType;

  FleetDocument({this.vehicleId, this.docType, this.hasFile = false});

  FleetDocument.fromJson(Map<String, dynamic> j)
      : uuid = _s(j['uuid']),
        vehicleId = _i(j['vehicleId']),
        vehicleNo = _s(j['vehicleNo']),
        docType = _s(j['docType']),
        docTypeLabel = _s(j['docTypeLabel']),
        docNo = _s(j['docNo']),
        issuer = _s(j['issuer']),
        issuedOn = _date(j['issuedOn']),
        validTill = _date(j['validTill']),
        amount = _zn(j['amount']),
        remarks = _s(j['remarks']),
        hasFile = j['hasFile'] == true,
        fileType = _s(j['fileType']);

  Map<String, dynamic> toJson() => {
        'vehicleId': vehicleId,
        'docType': docType,
        'docNo': docNo,
        'issuer': issuer,
        'issuedOn': apiDay(issuedOn),
        'validTill': apiDay(validTill),
        'amount': amount,
        'remarks': remarks,
      };
}

class ExpiryRow {
  final String kind;
  final int? vehicleId;
  final String? vehicleNo;
  final String? driverName;
  final String? docType;
  final String? docTypeLabel;
  final String? docNo;
  final String? uuid;
  final DateTime? validTill;
  final int? daysLeft;
  final String state;
  final String? stateLabel;
  final String? stateColor;
  final String? source;

  ExpiryRow.fromJson(Map<String, dynamic> j)
      : kind = _s(j['kind']) ?? 'VEHICLE',
        vehicleId = _i(j['vehicleId']),
        vehicleNo = _s(j['vehicleNo']),
        driverName = _s(j['driverName']),
        docType = _s(j['docType']),
        docTypeLabel = _s(j['docTypeLabel']),
        docNo = _s(j['docNo']),
        uuid = _s(j['uuid']),
        validTill = _date(j['validTill']),
        daysLeft = _i(j['daysLeft']),
        state = _s(j['state']) ?? 'VALID',
        stateLabel = _s(j['stateLabel']),
        stateColor = _s(j['stateColor']),
        source = _s(j['source']);

  String get owner => kind == 'DRIVER' ? (driverName ?? '-') : (vehicleNo ?? '-');
}

class ExpirySheet {
  final int expired;
  final int dueSoon;
  final int missing;
  final int valid;
  final int withinDays;
  final List<ExpiryRow> rows;

  ExpirySheet.fromJson(Map<String, dynamic> j)
      : expired = _i(j['expired']) ?? 0,
        dueSoon = _i(j['dueSoon']) ?? 0,
        missing = _i(j['missing']) ?? 0,
        valid = _i(j['valid']) ?? 0,
        withinDays = _i(j['withinDays']) ?? 30,
        rows = _maps(j['rows']).map(ExpiryRow.fromJson).toList();
}

// ── Damage claim ─────────────────────────────────────────────────

class ClaimItem {
  String description;
  String? damageType;
  String? damageTypeLabel;
  int quantity;
  double claimedAmount;
  double? approvedAmount;
  String? note;

  ClaimItem({required this.description, this.damageType, this.quantity = 1, this.claimedAmount = 0, this.note});

  ClaimItem.fromJson(Map<String, dynamic> j)
      : description = j['description']?.toString() ?? '',
        damageType = _s(j['damageType']),
        damageTypeLabel = _s(j['damageTypeLabel']),
        quantity = _i(j['quantity']) ?? 1,
        claimedAmount = _z(j['claimedAmount']),
        approvedAmount = _zn(j['approvedAmount']),
        note = _s(j['note']);

  Map<String, dynamic> toJson() => {
        'description': description,
        'damageType': damageType,
        'quantity': quantity,
        'claimedAmount': claimedAmount,
        'note': note,
      };
}

class DamageClaim {
  String? uuid;
  String? claimNo;
  DateTime? claimDate;
  String? lrUuid;
  String? lrNo;
  int? shiftingId;
  String? insuranceUuid;
  String? insuranceNo;
  String? claimantName;
  String? claimantPhone;
  String? claimantAddress;
  DateTime? incidentDate;
  String? incidentPlace;
  String? description;
  List<ClaimItem> items;
  double claimedTotal;
  double? approvedTotal;
  double? settledAmount;
  String? settlementModeLabel;
  String? settlementRef;
  DateTime? settledOn;
  String? settlementNote;
  String? voucherUuid;
  String? voucherNo;
  String? rejectReason;
  String status;
  String? statusLabel;
  String? cancelNote;

  DamageClaim.fromJson(Map<String, dynamic> j)
      : uuid = _s(j['uuid']),
        claimNo = _s(j['claimNo']),
        claimDate = _date(j['claimDate']),
        lrUuid = _s(j['lrUuid']),
        lrNo = _s(j['lrNo']),
        shiftingId = _i(j['shiftingId']),
        insuranceUuid = _s(j['insuranceUuid']),
        insuranceNo = _s(j['insuranceNo']),
        claimantName = _s(j['claimantName']),
        claimantPhone = _s(j['claimantPhone']),
        claimantAddress = _s(j['claimantAddress']),
        incidentDate = _date(j['incidentDate']),
        incidentPlace = _s(j['incidentPlace']),
        description = _s(j['description']),
        items = _maps(j['items']).map(ClaimItem.fromJson).toList(),
        claimedTotal = _z(j['claimedTotal']),
        approvedTotal = _zn(j['approvedTotal']),
        settledAmount = _zn(j['settledAmount']),
        settlementModeLabel = _s(j['settlementModeLabel']),
        settlementRef = _s(j['settlementRef']),
        settledOn = _date(j['settledOn']),
        settlementNote = _s(j['settlementNote']),
        voucherUuid = _s(j['voucherUuid']),
        voucherNo = _s(j['voucherNo']),
        rejectReason = _s(j['rejectReason']),
        status = _s(j['status']) ?? 'FILED',
        statusLabel = _s(j['statusLabel']),
        cancelNote = _s(j['cancelNote']);

  double get itemsTotal => items.fold(0, (s, i) => s + i.claimedAmount);
  String get displayNo => claimNo ?? '-';
  bool get isFiled => status == 'FILED';
  bool get hasLetter => status == 'SETTLED' || status == 'REJECTED';

  Map<String, dynamic> toJson() => {
        'claimDate': apiDay(claimDate),
        'lrUuid': lrUuid,
        'shiftingId': shiftingId,
        'insuranceUuid': insuranceUuid,
        'claimantName': claimantName,
        'claimantPhone': claimantPhone,
        'claimantAddress': claimantAddress,
        'incidentDate': apiDay(incidentDate),
        'incidentPlace': incidentPlace,
        'description': description,
        'items': items.map((e) => e.toJson()).toList(),
      };
}

// ── Transit insurance ───────────────────────────────────────────

class TransitInsurance {
  String? uuid;
  String? certificateNo;
  int? shiftingId;
  DateTime? issueDate;
  String? insurerName;
  String? policyNo;
  String? coverType;
  String? coverTypeLabel;
  String? insuredName;
  String? insuredPhone;
  String? insuredAddress;
  String? fromCity;
  String? toCity;
  DateTime? transitStart;
  DateTime? validTill;
  String? vehicleNo;
  String? goodsDescription;
  int? packages;
  double declaredValue;
  String? valueSource;
  double? premiumRate;
  double premium;
  double? gstRate;
  double gstAmount;
  double totalPremium;
  String? remarks;
  String status;
  String? cancelNote;

  TransitInsurance.fromJson(Map<String, dynamic> j)
      : uuid = _s(j['uuid']),
        certificateNo = _s(j['certificateNo']),
        shiftingId = _i(j['shiftingId']),
        issueDate = _date(j['issueDate']),
        insurerName = _s(j['insurerName']),
        policyNo = _s(j['policyNo']),
        coverType = _s(j['coverType']),
        coverTypeLabel = _s(j['coverTypeLabel']),
        insuredName = _s(j['insuredName']),
        insuredPhone = _s(j['insuredPhone']),
        insuredAddress = _s(j['insuredAddress']),
        fromCity = _s(j['fromCity']),
        toCity = _s(j['toCity']),
        transitStart = _date(j['transitStart']),
        validTill = _date(j['validTill']),
        vehicleNo = _s(j['vehicleNo']),
        goodsDescription = _s(j['goodsDescription']),
        packages = _i(j['packages']),
        declaredValue = _z(j['declaredValue']),
        valueSource = _s(j['valueSource']),
        premiumRate = _zn(j['premiumRate']),
        premium = _z(j['premium']),
        gstRate = _zn(j['gstRate']),
        gstAmount = _z(j['gstAmount']),
        totalPremium = _z(j['totalPremium']),
        remarks = _s(j['remarks']),
        status = _s(j['status']) ?? 'ACTIVE',
        cancelNote = _s(j['cancelNote']);

  String get displayNo => certificateNo ?? '-';
  bool get isCancelled => status == 'CANCELLED';

  Map<String, dynamic> toJson() => {
        'issueDate': apiDay(issueDate),
        'insurerName': insurerName,
        'policyNo': policyNo,
        'coverType': coverType,
        'insuredName': insuredName,
        'insuredPhone': insuredPhone,
        'insuredAddress': insuredAddress,
        'fromCity': fromCity,
        'toCity': toCity,
        'transitStart': apiDay(transitStart),
        'validTill': apiDay(validTill),
        'vehicleNo': vehicleNo,
        'goodsDescription': goodsDescription,
        'packages': packages,
        'declaredValue': declaredValue,
        'premiumRate': premiumRate,
        'remarks': remarks,
      };
}

// ── Service agreement ──────────────────────────────────────────

class ScopeLine {
  String description;
  double? amount;
  ScopeLine({required this.description, this.amount});
  ScopeLine.fromJson(Map<String, dynamic> j)
      : description = j['description']?.toString() ?? '',
        amount = _zn(j['amount']);
  Map<String, dynamic> toJson() => {'description': description, 'amount': amount};
}

class AgreementClause {
  String? code;
  String title;
  String text;
  AgreementClause({this.code, required this.title, required this.text});
  AgreementClause.fromJson(Map<String, dynamic> j)
      : code = _s(j['code']),
        title = j['title']?.toString() ?? '',
        text = j['text']?.toString() ?? '';
  Map<String, dynamic> toJson() => {'code': code, 'title': title, 'text': text};
}

class ServiceAgreement {
  String? uuid;
  String? agreementNo;
  DateTime? agreementDate;
  String? quotationUuid;
  String? quotationNo;
  int? shiftingId;
  String? customerName;
  String? customerPhone;
  String? customerEmail;
  String? customerAddress;
  String? fromCity;
  String? toCity;
  DateTime? serviceDate;
  List<ScopeLine> scope;
  double? totalAmount;
  double? advanceAmount;
  String? paymentTerms;
  List<AgreementClause> clauses;
  String status;
  String? statusLabel;
  String? signMethod;
  String? signerName;
  DateTime? signedAt;
  String? signerIp;
  String? contentHash;
  bool signed;
  String? signUrl;
  DateTime? signUrlExpiresAt;
  String? cancelNote;
  String? customerLanguage;

  ServiceAgreement.fromJson(Map<String, dynamic> j)
      : uuid = _s(j['uuid']),
        agreementNo = _s(j['agreementNo']),
        agreementDate = _date(j['agreementDate']),
        quotationUuid = _s(j['quotationUuid']),
        quotationNo = _s(j['quotationNo']),
        shiftingId = _i(j['shiftingId']),
        customerName = _s(j['customerName']),
        customerPhone = _s(j['customerPhone']),
        customerEmail = _s(j['customerEmail']),
        customerAddress = _s(j['customerAddress']),
        fromCity = _s(j['fromCity']),
        toCity = _s(j['toCity']),
        serviceDate = _date(j['serviceDate']),
        scope = _maps(j['scope']).map(ScopeLine.fromJson).toList(),
        totalAmount = _zn(j['totalAmount']),
        advanceAmount = _zn(j['advanceAmount']),
        paymentTerms = _s(j['paymentTerms']),
        clauses = _maps(j['clauses']).map(AgreementClause.fromJson).toList(),
        status = _s(j['status']) ?? 'PENDING',
        statusLabel = _s(j['statusLabel']),
        signMethod = _s(j['signMethod']),
        signerName = _s(j['signerName']),
        signedAt = _date(j['signedAt']),
        signerIp = _s(j['signerIp']),
        contentHash = _s(j['contentHash']),
        signed = j['signed'] == true,
        signUrl = _s(j['signUrl']),
        signUrlExpiresAt = _date(j['signUrlExpiresAt']),
        cancelNote = _s(j['cancelNote']),
        customerLanguage = _s(j['customerLanguage']);

  String get displayNo => agreementNo ?? '-';
  bool get isPending => status == 'PENDING';

  Map<String, dynamic> toJson() => {
        'agreementDate': apiDay(agreementDate),
        'quotationUuid': quotationUuid,
        'shiftingId': shiftingId,
        'customerName': customerName,
        'customerPhone': customerPhone,
        'customerEmail': customerEmail,
        'customerAddress': customerAddress,
        'fromCity': fromCity,
        'toCity': toCity,
        'serviceDate': apiDay(serviceDate),
        'scope': scope.map((e) => e.toJson()).toList(),
        'totalAmount': totalAmount,
        'advanceAmount': advanceAmount,
        'paymentTerms': paymentTerms,
        'clauses': clauses.map((e) => e.toJson()).toList(),
      };
}

// ── Claim pack ─────────────────────────────────────────────────

class ClaimPackPart {
  final String type;
  final String? typeLabel;
  final String? number;
  final DateTime? date;
  final double? amount;

  ClaimPackPart.fromJson(Map<String, dynamic> j)
      : type = j['type']?.toString() ?? '',
        typeLabel = _s(j['typeLabel']),
        number = _s(j['number']),
        date = _date(j['date']),
        amount = _zn(j['amount']);
}

class ClaimPack {
  final String? customerName;
  final String? fromCity;
  final String? toCity;
  final DateTime? moveDate;
  final double billed;
  final double paid;
  final double balance;
  final List<ClaimPackPart> parts;

  ClaimPack.fromJson(Map<String, dynamic> j)
      : customerName = _s(j['customerName']),
        fromCity = _s(j['fromCity']),
        toCity = _s(j['toCity']),
        moveDate = _date(j['moveDate']),
        billed = _z(j['billed']),
        paid = _z(j['paid']),
        balance = _z(j['balance']),
        parts = _maps(j['parts']).map(ClaimPackPart.fromJson).toList();
}
