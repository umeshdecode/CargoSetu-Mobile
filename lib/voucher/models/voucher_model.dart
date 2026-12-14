/// A payment voucher (G4): money paid out for a trip or job: driver advance, diesel, toll, hamali,
/// broker payment. Number and labels come from the server.
library;

String? _s(dynamic v) {
  final t = v?.toString();
  return t == null || t.trim().isEmpty ? null : t;
}

int? _i(dynamic v) => v == null ? null : (v is num ? v.toInt() : int.tryParse(v.toString()));
double _z(dynamic v) => v == null ? 0 : (v is num ? v.toDouble() : double.tryParse(v.toString()) ?? 0);
DateTime? _date(dynamic v) => v == null ? null : DateTime.tryParse(v.toString());
String? _day(DateTime? d) => d == null
    ? null
    : '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class VoucherModel {
  static const active = 'ACTIVE';
  static const cancelled = 'CANCELLED';

  String? uuid;
  String? voucherNo;
  DateTime? voucherDate;

  /// VOUCHER_TYPE option code.
  String? voucherType;
  String? voucherTypeLabel;
  String paidTo;
  String? paidToPhone;
  double amount;

  /// PAYMENT_MODE option code.
  String? paymentMode;
  String? paymentModeLabel;
  String? referenceNo;
  String? lrUuid;
  String? lrNo;
  String? challanUuid;
  String? challanNo;
  int? tripId;
  int? shiftingId;
  String? vehicleNo;
  String? narration;
  String? status;
  String? cancelNote;

  VoucherModel({
    this.uuid,
    this.voucherNo,
    this.voucherDate,
    this.voucherType,
    this.voucherTypeLabel,
    this.paidTo = '',
    this.paidToPhone,
    this.amount = 0,
    this.paymentMode,
    this.paymentModeLabel,
    this.referenceNo,
    this.lrUuid,
    this.lrNo,
    this.challanUuid,
    this.challanNo,
    this.tripId,
    this.shiftingId,
    this.vehicleNo,
    this.narration,
    this.status,
    this.cancelNote,
  });

  factory VoucherModel.fromJson(Map<String, dynamic> j) => VoucherModel(
        uuid: _s(j['uuid']),
        voucherNo: _s(j['voucherNo']),
        voucherDate: _date(j['voucherDate']),
        voucherType: _s(j['voucherType']),
        voucherTypeLabel: _s(j['voucherTypeLabel']),
        paidTo: j['paidTo']?.toString() ?? '',
        paidToPhone: _s(j['paidToPhone']),
        amount: _z(j['amount']),
        paymentMode: _s(j['paymentMode']),
        paymentModeLabel: _s(j['paymentModeLabel']),
        referenceNo: _s(j['referenceNo']),
        lrUuid: _s(j['lrUuid']),
        lrNo: _s(j['lrNo']),
        challanUuid: _s(j['challanUuid']),
        challanNo: _s(j['challanNo']),
        tripId: _i(j['tripId']),
        shiftingId: _i(j['shiftingId']),
        vehicleNo: _s(j['vehicleNo']),
        narration: _s(j['narration']),
        status: _s(j['status']),
        cancelNote: _s(j['cancelNote']),
      );

  Map<String, dynamic> toJson() => {
        'voucherDate': _day(voucherDate),
        'voucherType': voucherType,
        'paidTo': paidTo.trim(),
        'paidToPhone': paidToPhone,
        'amount': amount,
        'paymentMode': paymentMode,
        'referenceNo': referenceNo,
        'lrUuid': lrUuid,
        'challanUuid': challanUuid,
        'tripId': tripId,
        'shiftingId': shiftingId,
        'vehicleNo': vehicleNo,
        'narration': narration,
      };

  bool get isCancelled => status == cancelled;
  String get displayNo => voucherNo ?? '-';
}

class VoucherPage {
  final List<VoucherModel> items;
  final int totalPages;
  final int total;
  VoucherPage(this.items, this.totalPages, this.total);
}
