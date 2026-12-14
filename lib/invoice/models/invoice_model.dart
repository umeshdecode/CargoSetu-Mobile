/// GST invoices, payments and money receipts, as the backend's /invoice and /payment
/// endpoints send them. Totals, numbers, labels and statuses always come from the server.
library;

import 'package:cargo_setu/lr/models/lr_model.dart' show LrParty;

double? _d(dynamic v) => v == null ? null : (v is num ? v.toDouble() : double.tryParse(v.toString()));
double _z(dynamic v) => _d(v) ?? 0;
int? _i(dynamic v) => v == null ? null : (v is num ? v.toInt() : int.tryParse(v.toString()));
String? _s(dynamic v) {
  final t = v?.toString();
  return t == null || t.trim().isEmpty ? null : t;
}

DateTime? _date(dynamic v) => v == null ? null : DateTime.tryParse(v.toString());
String? _day(DateTime? d) => d == null
    ? null
    : '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

List<Map<String, dynamic>> _maps(dynamic v) =>
    (v as List? ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();

class InvoiceStatus {
  static const draft = 'DRAFT';
  static const issued = 'ISSUED';
  static const partlyPaid = 'PARTLY_PAID';
  static const paid = 'PAID';
  static const cancelled = 'CANCELLED';

  /// A proforma that has been issued (sent to the customer), and one turned into a tax invoice.
  static const proforma = 'PROFORMA';
  static const converted = 'CONVERTED';

  /// Payment status filter value for invoices past their due date.
  static const overdue = 'OVERDUE';
}

class ReceiptStatus {
  static const received = 'RECEIVED';
  static const bounced = 'BOUNCED';
  static const cancelled = 'CANCELLED';
}

class InvoiceLine {
  int? lineId;
  String? chargeCode;
  String description;
  String? sacCode;
  String? rateBasis;
  double quantity;
  double rate;
  double gstRate;
  bool gstApplicable;
  int? lrId;
  double amount;
  double discount;
  double taxableValue;
  double cgst;
  double sgst;
  double igst;
  bool reverseCharge;

  InvoiceLine({
    this.lineId,
    this.chargeCode,
    this.description = '',
    this.sacCode,
    this.rateBasis,
    this.quantity = 1,
    this.rate = 0,
    this.gstRate = 0,
    this.gstApplicable = true,
    this.lrId,
    this.amount = 0,
    this.discount = 0,
    this.taxableValue = 0,
    this.cgst = 0,
    this.sgst = 0,
    this.igst = 0,
    this.reverseCharge = false,
  });

  factory InvoiceLine.fromJson(Map<String, dynamic> j) => InvoiceLine(
        lineId: _i(j['lineId']),
        chargeCode: _s(j['chargeCode']),
        description: j['description']?.toString() ?? '',
        sacCode: _s(j['sacCode']),
        rateBasis: _s(j['rateBasis']),
        quantity: _d(j['quantity']) ?? 1,
        rate: _z(j['rate']),
        gstRate: _z(j['gstRate']),
        gstApplicable: j['gstApplicable'] != false,
        lrId: _i(j['lrId']),
        amount: _z(j['amount']),
        discount: _z(j['discount']),
        taxableValue: _z(j['taxableValue']),
        cgst: _z(j['cgst']),
        sgst: _z(j['sgst']),
        igst: _z(j['igst']),
        reverseCharge: j['reverseCharge'] == true,
      );

  Map<String, dynamic> toJson() => {
        'lineId': lineId,
        'chargeCode': chargeCode,
        'description': description,
        'sacCode': sacCode,
        'rateBasis': rateBasis,
        'quantity': quantity,
        'rate': rate,
        'gstRate': gstRate,
        'gstApplicable': gstApplicable,
        'lrId': lrId,
        'discount': discount,
      };

  double get tax => cgst + sgst + igst;
}

/// An LR billed on the invoice.
class InvoiceLrRef {
  final int? lrId;
  final String? uuid;
  final String? lrNo;
  final DateTime? lrDate;
  final String? fromCity;
  final String? toCity;
  final double freightTotal;

  InvoiceLrRef({this.lrId, this.uuid, this.lrNo, this.lrDate, this.fromCity, this.toCity, this.freightTotal = 0});

  factory InvoiceLrRef.fromJson(Map<String, dynamic> j) => InvoiceLrRef(
        lrId: _i(j['lrId']),
        uuid: _s(j['uuid']),
        lrNo: _s(j['lrNo']),
        lrDate: _date(j['lrDate']),
        fromCity: _s(j['fromCity']),
        toCity: _s(j['toCity']),
        freightTotal: _z(j['freightTotal']),
      );
}

/// A receipt shown on an invoice.
class InvoicePaymentRef {
  final String? uuid;
  final String? receiptNo;
  final DateTime? receiptDate;
  final String? mode;
  final String? modeLabel;
  final String? status;
  final double amount;

  InvoicePaymentRef({this.uuid, this.receiptNo, this.receiptDate, this.mode, this.modeLabel, this.status, this.amount = 0});

  factory InvoicePaymentRef.fromJson(Map<String, dynamic> j) => InvoicePaymentRef(
        uuid: _s(j['uuid']),
        receiptNo: _s(j['receiptNo']),
        receiptDate: _date(j['receiptDate']),
        mode: _s(j['mode']),
        modeLabel: _s(j['modeLabel']),
        status: _s(j['status']),
        amount: _z(j['amount']),
      );
}

class InvoiceModel {
  /// Language (EN / HI) for messages to the customer; null when not set. Filled on detail reads.
  String? customerLanguage;

  int? invoiceId;
  String? uuid;
  String? docKind;
  String? docKindLabel;
  String? invoiceNo;
  String displayNo;
  DateTime? invoiceDate;
  DateTime? dueDate;
  String status;
  String? statusLabel;
  String? paymentStatus;
  String? paymentStatusLabel;
  int? overdueDays;
  String? sourceType;
  int? quotationId;
  String? quotationUuid;
  String? quotationNo;
  int? shiftingId;
  List<String> lrUuids;
  List<InvoiceLrRef> lrs;
  int? customerId;
  LrParty billTo;
  String? fromCity;
  String? fromStateCode;
  String? toCity;
  String? toStateCode;
  double? declaredValue;
  String? gstPayer;
  String? placeOfSupply;
  String? placeOfSupplyName;
  String? taxMode;
  bool reverseCharge;
  String? gstMode;
  double? commonGstRate;
  List<InvoiceLine> lines;
  double subtotal;
  double? discountPercent;
  double discountAmount;
  double taxableTotal;
  double cgst;
  double sgst;
  double igst;
  double rcmTax;
  double roundOff;
  double grandTotal;
  double amountReceived;
  double amountCredited;
  double balanceDue;
  double advanceAvailable;
  String? terms;
  String? notes;
  int? templateId;
  String? irn;
  String? cancelReason;
  String? cancelNote;
  bool canCancel;
  List<InvoicePaymentRef> payments;
  List<String> warnings;

  /// A proforma invoice: own number series, no payments, turns into a tax invoice.
  bool proforma;
  String? proformaUuid;
  String? proformaNo;
  String? convertedInvoiceUuid;
  String? convertedInvoiceNo;

  InvoiceModel({
    this.invoiceId,
    this.uuid,
    this.docKind,
    this.docKindLabel,
    this.invoiceNo,
    this.displayNo = 'Draft',
    this.invoiceDate,
    this.dueDate,
    this.status = InvoiceStatus.draft,
    this.statusLabel,
    this.paymentStatus,
    this.paymentStatusLabel,
    this.overdueDays,
    this.sourceType,
    this.quotationId,
    this.quotationUuid,
    this.quotationNo,
    this.shiftingId,
    List<String>? lrUuids,
    List<InvoiceLrRef>? lrs,
    this.customerId,
    LrParty? billTo,
    this.fromCity,
    this.fromStateCode,
    this.toCity,
    this.toStateCode,
    this.declaredValue,
    this.gstPayer,
    this.placeOfSupply,
    this.placeOfSupplyName,
    this.taxMode,
    this.reverseCharge = false,
    this.gstMode,
    this.commonGstRate,
    List<InvoiceLine>? lines,
    this.subtotal = 0,
    this.discountPercent,
    this.discountAmount = 0,
    this.taxableTotal = 0,
    this.cgst = 0,
    this.sgst = 0,
    this.igst = 0,
    this.rcmTax = 0,
    this.roundOff = 0,
    this.grandTotal = 0,
    this.amountReceived = 0,
    this.amountCredited = 0,
    this.balanceDue = 0,
    this.advanceAvailable = 0,
    this.terms,
    this.notes,
    this.templateId,
    this.irn,
    this.cancelReason,
    this.cancelNote,
    this.canCancel = false,
    List<InvoicePaymentRef>? payments,
    List<String>? warnings,
    this.proforma = false,
    this.proformaUuid,
    this.proformaNo,
    this.convertedInvoiceUuid,
    this.convertedInvoiceNo,
  })  : lrUuids = lrUuids ?? [],
        lrs = lrs ?? [],
        billTo = billTo ?? LrParty(),
        lines = lines ?? [],
        payments = payments ?? [],
        warnings = warnings ?? [];

  factory InvoiceModel.fromJson(Map<String, dynamic> j) => InvoiceModel(
        invoiceId: _i(j['invoiceId']),
        uuid: _s(j['uuid']),
        docKind: _s(j['docKind']),
        docKindLabel: _s(j['docKindLabel']),
        invoiceNo: _s(j['invoiceNo']),
        displayNo: _s(j['displayNo']) ?? 'Draft',
        invoiceDate: _date(j['invoiceDate']),
        dueDate: _date(j['dueDate']),
        status: _s(j['status']) ?? InvoiceStatus.draft,
        statusLabel: _s(j['statusLabel']),
        paymentStatus: _s(j['paymentStatus']),
        paymentStatusLabel: _s(j['paymentStatusLabel']),
        overdueDays: _i(j['overdueDays']),
        sourceType: _s(j['sourceType']),
        quotationId: _i(j['quotationId']),
        quotationUuid: _s(j['quotationUuid']),
        quotationNo: _s(j['quotationNo']),
        shiftingId: _i(j['shiftingId']),
        lrUuids: (j['lrUuids'] as List? ?? const []).map((e) => e.toString()).toList(),
        lrs: _maps(j['lrs']).map(InvoiceLrRef.fromJson).toList(),
        customerId: _i(j['customerId']),
        billTo: LrParty.fromJson(j['billTo'] is Map ? Map<String, dynamic>.from(j['billTo']) : null),
        fromCity: _s(j['fromCity']),
        fromStateCode: _s(j['fromStateCode']),
        toCity: _s(j['toCity']),
        toStateCode: _s(j['toStateCode']),
        declaredValue: _d(j['declaredValue']),
        gstPayer: _s(j['gstPayer']),
        placeOfSupply: _s(j['placeOfSupply']),
        placeOfSupplyName: _s(j['placeOfSupplyName']),
        taxMode: _s(j['taxMode']),
        reverseCharge: j['reverseCharge'] == true,
        gstMode: _s(j['gstMode']),
        commonGstRate: _d(j['commonGstRate']),
        lines: _maps(j['lines']).map(InvoiceLine.fromJson).toList(),
        subtotal: _z(j['subtotal']),
        discountPercent: _d(j['discountPercent']),
        discountAmount: _z(j['discountAmount']),
        taxableTotal: _z(j['taxableTotal']),
        cgst: _z(j['cgst']),
        sgst: _z(j['sgst']),
        igst: _z(j['igst']),
        rcmTax: _z(j['rcmTax']),
        roundOff: _z(j['roundOff']),
        grandTotal: _z(j['grandTotal']),
        amountReceived: _z(j['amountReceived']),
        amountCredited: _z(j['amountCredited']),
        balanceDue: _z(j['balanceDue']),
        advanceAvailable: _z(j['advanceAvailable']),
        terms: _s(j['terms']),
        notes: _s(j['notes']),
        templateId: _i(j['templateId']),
        irn: _s(j['irn']),
        cancelReason: _s(j['cancelReason']),
        cancelNote: _s(j['cancelNote']),
        canCancel: j['canCancel'] == true,
        payments: _maps(j['payments']).map(InvoicePaymentRef.fromJson).toList(),
        warnings: (j['warnings'] as List? ?? const []).map((e) => e.toString()).toList(),
        proforma: j['proforma'] == true,
        proformaUuid: _s(j['proformaUuid']),
        proformaNo: _s(j['proformaNo']),
        convertedInvoiceUuid: _s(j['convertedInvoiceUuid']),
        convertedInvoiceNo: _s(j['convertedInvoiceNo']),
      )..customerLanguage = j['customerLanguage'] as String?;

  /// What the editor sends: the server works out totals, numbers and status itself.
  Map<String, dynamic> toJson() => {
        'uuid': uuid,
        'docKind': docKind,
        'invoiceDate': _day(invoiceDate),
        'sourceType': sourceType,
        'quotationUuid': quotationUuid,
        'quotationId': quotationId,
        'shiftingId': shiftingId,
        'lrUuids': lrUuids,
        'customerId': customerId,
        'billTo': billTo.toJson(),
        'fromCity': fromCity,
        'fromStateCode': fromStateCode,
        'toCity': toCity,
        'toStateCode': toStateCode,
        'declaredValue': declaredValue,
        'gstPayer': gstPayer,
        'gstMode': gstMode,
        'commonGstRate': commonGstRate,
        'lines': lines.map((l) => l.toJson()).toList(),
        'discountPercent': discountPercent,
        'discountAmount': discountPercent != null && discountPercent! > 0 ? null : discountAmount,
        'terms': terms,
        'notes': notes,
        'templateId': templateId,
        'proforma': proforma,
      };

  bool get isSaved => uuid != null && invoiceId != null;
  bool get isDraft => status == InvoiceStatus.draft;
  bool get isCancelled => status == InvoiceStatus.cancelled;
  bool get isConverted => status == InvoiceStatus.converted;

  /// An issued proforma that can still be turned into a tax invoice.
  bool get canConvert => proforma && status == InvoiceStatus.proforma;
  bool get isOpen => status == InvoiceStatus.issued || status == InvoiceStatus.partlyPaid;
  bool get isOverdue => (overdueDays ?? 0) > 0 && isOpen;
  bool get isBillOfSupply => docKind == 'BILL_OF_SUPPLY';

  String get route => [fromCity, toCity].where((e) => (e ?? '').isNotEmpty).join(' → ');
}

class InvoicePage {
  final List<InvoiceModel> items;
  final int totalPages;
  final int total;
  InvoicePage(this.items, this.totalPages, this.total);
}

/// Dashboard numbers from /invoice/summary.
class InvoiceSummary {
  final double outstanding;
  final int openCount;
  final double overdue;
  final int overdueCount;
  final double billedThisMonth;
  final double receivedThisMonth;

  const InvoiceSummary({
    this.outstanding = 0,
    this.openCount = 0,
    this.overdue = 0,
    this.overdueCount = 0,
    this.billedThisMonth = 0,
    this.receivedThisMonth = 0,
  });

  factory InvoiceSummary.fromJson(Map<String, dynamic> j) => InvoiceSummary(
        outstanding: _z(j['outstanding']),
        openCount: _i(j['openCount']) ?? 0,
        overdue: _z(j['overdue']),
        overdueCount: _i(j['overdueCount']) ?? 0,
        billedThisMonth: _z(j['billedThisMonth']),
        receivedThisMonth: _z(j['receivedThisMonth']),
      );
}

class PaymentAllocation {
  String invoiceUuid;
  String? invoiceNo;
  DateTime? invoiceDate;
  double amount;

  PaymentAllocation({required this.invoiceUuid, this.invoiceNo, this.invoiceDate, this.amount = 0});

  factory PaymentAllocation.fromJson(Map<String, dynamic> j) => PaymentAllocation(
        invoiceUuid: j['invoiceUuid']?.toString() ?? '',
        invoiceNo: _s(j['invoiceNo']),
        invoiceDate: _date(j['invoiceDate']),
        amount: _z(j['amount']),
      );

  Map<String, dynamic> toJson() => {'invoiceUuid': invoiceUuid, 'amount': amount};
}

/// A payment and its money receipt.
class PaymentModel {
  /// Language (EN / HI) for messages to the customer; null when not set. Filled on detail reads.
  String? customerLanguage;

  int? paymentId;
  String? uuid;
  String? receiptNo;
  DateTime? receiptDate;
  int? customerId;
  String? partyName;
  double amount;
  double tdsAmount;
  String? mode;
  String? modeLabel;
  String? referenceNo;
  DateTime? chequeDate;
  String? bankName;
  String status;
  String? statusLabel;
  int? shiftingId;
  int? quotationId;
  String? notes;
  bool autoAllocate;
  List<PaymentAllocation> allocations;
  double unallocated;

  PaymentModel({
    this.paymentId,
    this.uuid,
    this.receiptNo,
    this.receiptDate,
    this.customerId,
    this.partyName,
    this.amount = 0,
    this.tdsAmount = 0,
    this.mode,
    this.modeLabel,
    this.referenceNo,
    this.chequeDate,
    this.bankName,
    this.status = ReceiptStatus.received,
    this.statusLabel,
    this.shiftingId,
    this.quotationId,
    this.notes,
    this.autoAllocate = false,
    List<PaymentAllocation>? allocations,
    this.unallocated = 0,
  }) : allocations = allocations ?? [];

  factory PaymentModel.fromJson(Map<String, dynamic> j) => PaymentModel(
        paymentId: _i(j['paymentId']),
        uuid: _s(j['uuid']),
        receiptNo: _s(j['receiptNo']),
        receiptDate: _date(j['receiptDate']),
        customerId: _i(j['customerId']),
        partyName: _s(j['partyName']),
        amount: _z(j['amount']),
        tdsAmount: _z(j['tdsAmount']),
        mode: _s(j['mode']),
        modeLabel: _s(j['modeLabel']),
        referenceNo: _s(j['referenceNo']),
        chequeDate: _date(j['chequeDate']),
        bankName: _s(j['bankName']),
        status: _s(j['status']) ?? ReceiptStatus.received,
        statusLabel: _s(j['statusLabel']),
        shiftingId: _i(j['shiftingId']),
        quotationId: _i(j['quotationId']),
        notes: _s(j['notes']),
        allocations: _maps(j['allocations']).map(PaymentAllocation.fromJson).toList(),
        unallocated: _z(j['unallocated']),
      )..customerLanguage = j['customerLanguage'] as String?;

  Map<String, dynamic> toJson() => {
        'receiptDate': _day(receiptDate),
        'customerId': customerId,
        'amount': amount,
        'tdsAmount': tdsAmount,
        'mode': mode,
        'referenceNo': referenceNo,
        'chequeDate': _day(chequeDate),
        'bankName': bankName,
        'shiftingId': shiftingId,
        'quotationId': quotationId,
        'notes': notes,
        'autoAllocate': autoAllocate,
        if (!autoAllocate) 'allocations': allocations.where((a) => a.amount > 0).map((a) => a.toJson()).toList(),
      };

  bool get isReceived => status == ReceiptStatus.received;

  /// Amount received plus TDS: what the payment settles on the invoices.
  double get settles => amount + tdsAmount;
}

class PaymentPage {
  final List<PaymentModel> items;
  final int totalPages;
  final int total;
  PaymentPage(this.items, this.totalPages, this.total);
}
