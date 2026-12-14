/// Saved quotations (Phase C). Amounts and tax are always worked out by the server;
/// the app sends the editable fields and shows what comes back.
library;

double? _d(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString());
}

int? _i(dynamic v) {
  if (v == null) return null;
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString());
}

DateTime? _date(dynamic v) => v == null ? null : DateTime.tryParse(v.toString());

String? _ymd(DateTime? d) => d == null
    ? null
    : '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Quotation statuses, as stored by the server (labels come from QUOTATION_STATUS).
class QuotationStatus {
  static const draft = 'DRAFT';
  static const sent = 'SENT';
  static const accepted = 'ACCEPTED';
  static const rejected = 'REJECTED';
  static const expired = 'EXPIRED';
  static const superseded = 'SUPERSEDED';
}

class QuotationLine {
  int? lineId;
  String? chargeCode;
  String description;
  String? sacCode;
  String? rateBasis;
  double quantity;
  double rate;
  double gstRate;
  /// False leaves this charge out of GST.
  bool gstApplicable;
  /// CHARGE_TREATMENT code (INCLUDED, EXTRA_ACTUALS, OPTIONAL, NOT_INCLUDED); null = included.
  String? chargeTreatment;
  // Filled by the server
  /// False when the treatment leaves this charge out of the total.
  bool counted;
  double amount;
  double discount;
  double taxableValue;
  double cgst;
  double sgst;
  double igst;
  bool reverseCharge;
  bool percentOfDeclared;

  QuotationLine({
    this.lineId,
    this.chargeCode,
    this.description = '',
    this.sacCode,
    this.rateBasis,
    this.quantity = 1,
    this.rate = 0,
    this.gstRate = 0,
    this.gstApplicable = true,
    this.chargeTreatment,
    this.counted = true,
    this.amount = 0,
    this.discount = 0,
    this.taxableValue = 0,
    this.cgst = 0,
    this.sgst = 0,
    this.igst = 0,
    this.reverseCharge = false,
    this.percentOfDeclared = false,
  });

  factory QuotationLine.fromJson(Map<String, dynamic> j) => QuotationLine(
        lineId: _i(j['lineId']),
        chargeCode: j['chargeCode']?.toString(),
        description: j['description']?.toString() ?? '',
        sacCode: j['sacCode']?.toString(),
        rateBasis: j['rateBasis']?.toString(),
        quantity: _d(j['quantity']) ?? 1,
        rate: _d(j['rate']) ?? 0,
        gstRate: _d(j['gstRate']) ?? 0,
        gstApplicable: j['gstApplicable'] != false,
        chargeTreatment: j['chargeTreatment']?.toString(),
        counted: j['counted'] != false,
        amount: _d(j['amount']) ?? 0,
        discount: _d(j['discount']) ?? 0,
        taxableValue: _d(j['taxableValue']) ?? 0,
        cgst: _d(j['cgst']) ?? 0,
        sgst: _d(j['sgst']) ?? 0,
        igst: _d(j['igst']) ?? 0,
        reverseCharge: j['reverseCharge'] == true,
        percentOfDeclared: j['percentOfDeclared'] == true,
      );

  Map<String, dynamic> toJson(int sortOrder) => {
        if (lineId != null) 'lineId': lineId,
        'sortOrder': sortOrder,
        'chargeCode': chargeCode,
        'description': description,
        'sacCode': sacCode,
        'rateBasis': rateBasis,
        'quantity': quantity,
        'rate': rate,
        'gstRate': gstRate,
        'gstApplicable': gstApplicable,
        'chargeTreatment': chargeTreatment,
      };

  double get tax => cgst + sgst + igst;
}

class QuotationRevision {
  final String uuid;
  final String displayNo;
  final int revisionNo;
  final String status;
  final double grandTotal;
  final DateTime? createdAt;

  const QuotationRevision({
    required this.uuid,
    required this.displayNo,
    required this.revisionNo,
    required this.status,
    required this.grandTotal,
    this.createdAt,
  });

  factory QuotationRevision.fromJson(Map<String, dynamic> j) => QuotationRevision(
        uuid: j['uuid']?.toString() ?? '',
        displayNo: j['displayNo']?.toString() ?? '',
        revisionNo: _i(j['revisionNo']) ?? 0,
        status: j['status']?.toString() ?? '',
        grandTotal: _d(j['grandTotal']) ?? 0,
        createdAt: _date(j['createdAt']),
      );
}

class QuotationModel {
  /// Language (EN / HI) for messages to the customer; null when not set. Filled on detail reads.
  String? customerLanguage;

  String? uuid;
  String? quotationNo;
  String displayNo;
  int revisionNo;
  String quoteType;
  int? customerId;
  String customerName;
  String? customerCode;
  String? customerMobile;
  String? customerGstin;
  int? shiftingId;
  String status;
  bool editable;
  DateTime? quoteDate;
  DateTime? validTill;

  String? fromCity;
  String? fromAddress;
  String? fromStateCode;
  String? fromPincode;
  String? toCity;
  String? toAddress;
  String? toStateCode;
  String? toPincode;
  DateTime? moveDate;

  String? vehicleType;
  String? material;
  double? weightKg;
  double? declaredValue;

  int? itemCount;
  int? roomCount;
  double? totalCft;
  String? suggestedTruck;
  String? suggestedTruckLabel;
  int? truckTrips;

  String? lrPaymentTerm;
  String? placeOfSupply;
  String? placeOfSupplyName;
  String? taxMode;
  /// GST_MODE code: a rate per charge, or [commonGstRate] on every charge.
  String? gstMode;
  double? commonGstRate;
  double subtotal;
  double? discountPercent;
  double? discountAmount;
  double taxableTotal;
  double cgst;
  double sgst;
  double igst;
  double rcmTax;
  double roundOff;
  double grandTotal;
  double? advanceAmount;
  String? terms;
  String? notes;
  int? templateId;

  DateTime? sentAt;
  DateTime? acceptedAt;
  DateTime? rejectedAt;
  String? rejectReason;
  String? rejectNote;
  DateTime? createdAt;

  List<QuotationLine> lines;
  List<QuotationRevision> revisions;

  QuotationModel({
    this.uuid,
    this.quotationNo,
    this.displayNo = 'Draft',
    this.revisionNo = 0,
    this.quoteType = 'MOVE',
    this.customerId,
    this.customerName = '',
    this.customerCode,
    this.customerMobile,
    this.customerGstin,
    this.shiftingId,
    this.status = QuotationStatus.draft,
    this.editable = true,
    this.quoteDate,
    this.validTill,
    this.fromCity,
    this.fromAddress,
    this.fromStateCode,
    this.fromPincode,
    this.toCity,
    this.toAddress,
    this.toStateCode,
    this.toPincode,
    this.moveDate,
    this.vehicleType,
    this.material,
    this.weightKg,
    this.declaredValue,
    this.itemCount,
    this.roomCount,
    this.totalCft,
    this.suggestedTruck,
    this.suggestedTruckLabel,
    this.truckTrips,
    this.lrPaymentTerm,
    this.placeOfSupply,
    this.placeOfSupplyName,
    this.taxMode,
    this.gstMode,
    this.commonGstRate,
    this.subtotal = 0,
    this.discountPercent,
    this.discountAmount,
    this.taxableTotal = 0,
    this.cgst = 0,
    this.sgst = 0,
    this.igst = 0,
    this.rcmTax = 0,
    this.roundOff = 0,
    this.grandTotal = 0,
    this.advanceAmount,
    this.terms,
    this.notes,
    this.templateId,
    this.sentAt,
    this.acceptedAt,
    this.rejectedAt,
    this.rejectReason,
    this.rejectNote,
    this.createdAt,
    List<QuotationLine>? lines,
    List<QuotationRevision>? revisions,
  })  : lines = lines ?? [],
        revisions = revisions ?? [];

  bool get isSaved => uuid != null && uuid!.isNotEmpty;
  bool get isMove => quoteType == 'MOVE';
  double get totalTax => cgst + sgst + igst;
  String get route {
    final from = (fromCity ?? '').trim();
    final to = (toCity ?? '').trim();
    if (from.isEmpty && to.isEmpty) return '';
    return '$from → $to';
  }

  bool get canRevise =>
      status == QuotationStatus.sent || status == QuotationStatus.expired || status == QuotationStatus.rejected;
  bool get canAccept => status == QuotationStatus.sent || status == QuotationStatus.expired;
  bool get canReject => status == QuotationStatus.sent;

  factory QuotationModel.fromJson(Map<String, dynamic> j) => QuotationModel(
        uuid: j['uuid']?.toString(),
        quotationNo: j['quotationNo']?.toString(),
        displayNo: j['displayNo']?.toString() ?? (j['quotationNo']?.toString() ?? 'Draft'),
        revisionNo: _i(j['revisionNo']) ?? 0,
        quoteType: j['quoteType']?.toString() ?? 'MOVE',
        customerId: _i(j['customerId']),
        customerName: j['customerName']?.toString() ?? '',
        customerCode: j['customerCode']?.toString(),
        customerMobile: j['customerMobile']?.toString(),
        customerGstin: j['customerGstin']?.toString(),
        shiftingId: _i(j['shiftingId']),
        status: j['status']?.toString() ?? QuotationStatus.draft,
        editable: j['editable'] != false,
        quoteDate: _date(j['quoteDate']),
        validTill: _date(j['validTill']),
        fromCity: j['fromCity']?.toString(),
        fromAddress: j['fromAddress']?.toString(),
        fromStateCode: j['fromStateCode']?.toString(),
        fromPincode: j['fromPincode']?.toString(),
        toCity: j['toCity']?.toString(),
        toAddress: j['toAddress']?.toString(),
        toStateCode: j['toStateCode']?.toString(),
        toPincode: j['toPincode']?.toString(),
        moveDate: _date(j['moveDate']),
        vehicleType: j['vehicleType']?.toString(),
        material: j['material']?.toString(),
        weightKg: _d(j['weightKg']),
        declaredValue: _d(j['declaredValue']),
        itemCount: _i(j['itemCount']),
        roomCount: _i(j['roomCount']),
        totalCft: _d(j['totalCft']),
        suggestedTruck: j['suggestedTruck']?.toString(),
        suggestedTruckLabel: j['suggestedTruckLabel']?.toString(),
        truckTrips: _i(j['truckTrips']),
        lrPaymentTerm: j['lrPaymentTerm']?.toString(),
        placeOfSupply: j['placeOfSupply']?.toString(),
        placeOfSupplyName: j['placeOfSupplyName']?.toString(),
        taxMode: j['taxMode']?.toString(),
        gstMode: j['gstMode']?.toString(),
        commonGstRate: _d(j['commonGstRate']),
        subtotal: _d(j['subtotal']) ?? 0,
        discountPercent: _d(j['discountPercent']),
        discountAmount: _d(j['discountAmount']),
        taxableTotal: _d(j['taxableTotal']) ?? 0,
        cgst: _d(j['cgst']) ?? 0,
        sgst: _d(j['sgst']) ?? 0,
        igst: _d(j['igst']) ?? 0,
        rcmTax: _d(j['rcmTax']) ?? 0,
        roundOff: _d(j['roundOff']) ?? 0,
        grandTotal: _d(j['grandTotal']) ?? 0,
        advanceAmount: _d(j['advanceAmount']),
        terms: j['terms']?.toString(),
        notes: j['notes']?.toString(),
        templateId: _i(j['templateId']),
        sentAt: _date(j['sentAt']),
        acceptedAt: _date(j['acceptedAt']),
        rejectedAt: _date(j['rejectedAt']),
        rejectReason: j['rejectReason']?.toString(),
        rejectNote: j['rejectNote']?.toString(),
        createdAt: _date(j['createdAt']),
        lines: (j['lines'] as List? ?? const [])
            .whereType<Map>()
            .map((e) => QuotationLine.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        revisions: (j['revisions'] as List? ?? const [])
            .whereType<Map>()
            .map((e) => QuotationRevision.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      )..customerLanguage = j['customerLanguage'] as String?;

  /// The editable fields, as the server expects them on calculate/create/update.
  Map<String, dynamic> toJson() => {
        if (uuid != null) 'uuid': uuid,
        'quoteType': quoteType,
        'customerId': customerId,
        'shiftingId': shiftingId,
        'quoteDate': _ymd(quoteDate),
        'validTill': _ymd(validTill),
        'fromCity': fromCity,
        'fromAddress': fromAddress,
        'fromStateCode': fromStateCode,
        'fromPincode': fromPincode,
        'toCity': toCity,
        'toAddress': toAddress,
        'toStateCode': toStateCode,
        'toPincode': toPincode,
        'moveDate': _ymd(moveDate),
        'vehicleType': vehicleType,
        'material': material,
        'weightKg': weightKg,
        'declaredValue': declaredValue,
        'itemCount': itemCount,
        'roomCount': roomCount,
        'totalCft': totalCft,
        'suggestedTruck': suggestedTruck,
        'truckTrips': truckTrips,
        'lrPaymentTerm': lrPaymentTerm,
        'discountPercent': discountPercent,
        'discountAmount': discountAmount,
        'gstMode': gstMode,
        'commonGstRate': commonGstRate,
        'advanceAmount': advanceAmount,
        'terms': terms,
        'notes': notes,
        'templateId': templateId,
        'lines': [for (var i = 0; i < lines.length; i++) lines[i].toJson(i)],
      };

  /// Copies the server's worked-out totals and line amounts onto this quotation,
  /// keeping what the user is editing.
  void applyTotals(QuotationModel calc) {
    subtotal = calc.subtotal;
    taxableTotal = calc.taxableTotal;
    cgst = calc.cgst;
    sgst = calc.sgst;
    igst = calc.igst;
    rcmTax = calc.rcmTax;
    roundOff = calc.roundOff;
    grandTotal = calc.grandTotal;
    taxMode = calc.taxMode;
    placeOfSupply = calc.placeOfSupply;
    placeOfSupplyName = calc.placeOfSupplyName;
    suggestedTruckLabel = calc.suggestedTruckLabel ?? suggestedTruckLabel;
    if (calc.lines.length == lines.length) {
      for (var i = 0; i < lines.length; i++) {
        final s = calc.lines[i];
        final l = lines[i];
        l.amount = s.amount;
        l.discount = s.discount;
        l.taxableValue = s.taxableValue;
        l.cgst = s.cgst;
        l.sgst = s.sgst;
        l.igst = s.igst;
        l.reverseCharge = s.reverseCharge;
        l.percentOfDeclared = s.percentOfDeclared;
      }
    }
  }
}

/// A company's charge head: its SAC, GST rate and default rate for quotation lines.
class ChargeHead {
  final String code;
  String label;
  String? sacCode;
  double gstRate;
  String? rateBasis;
  double? defaultRate;
  int sortOrder;
  bool isActive;
  final List<String> types;
  final bool optional;
  final bool gta;
  final bool percentOfDeclared;

  ChargeHead({
    required this.code,
    required this.label,
    this.sacCode,
    this.gstRate = 0,
    this.rateBasis,
    this.defaultRate,
    this.sortOrder = 0,
    this.isActive = true,
    this.types = const [],
    this.optional = false,
    this.gta = false,
    this.percentOfDeclared = false,
  });

  factory ChargeHead.fromJson(Map<String, dynamic> j) => ChargeHead(
        code: j['code']?.toString() ?? '',
        label: j['label']?.toString() ?? '',
        sacCode: j['sacCode']?.toString(),
        gstRate: _d(j['gstRate']) ?? 0,
        rateBasis: j['rateBasis']?.toString(),
        defaultRate: _d(j['defaultRate']),
        sortOrder: _i(j['sortOrder']) ?? 0,
        isActive: j['isActive'] != false,
        types: (j['types'] as List? ?? const []).map((e) => e.toString()).toList(),
        optional: j['optional'] == true,
        gta: j['gta'] == true,
        percentOfDeclared: j['percentOfDeclared'] == true,
      );

  Map<String, dynamic> toUpdateJson() => {
        'code': code,
        'label': label,
        'sacCode': sacCode,
        'gstRate': gstRate,
        'rateBasis': rateBasis,
        'defaultRate': defaultRate,
        'sortOrder': sortOrder,
        'isActive': isActive,
      };

  bool appliesTo(String quoteType) => types.isEmpty || types.contains(quoteType);

  /// A new line for this head, with its defaults.
  QuotationLine toLine() => QuotationLine(
        chargeCode: code,
        description: label,
        sacCode: sacCode,
        rateBasis: rateBasis,
        quantity: 1,
        rate: defaultRate ?? 0,
        gstRate: gstRate,
        percentOfDeclared: percentOfDeclared,
      );
}

/// One page of the quotation list.
class QuotationPage {
  final List<QuotationModel> items;
  final int totalPages;
  final int totalRecords;
  const QuotationPage(this.items, this.totalPages, this.totalRecords);
}
