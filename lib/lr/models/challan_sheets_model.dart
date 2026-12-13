/// G4b: the broker / lorry hire slip and the trip sheet of a challan, as the server sends them.
library;

double _z(dynamic v) => v == null ? 0 : (v is num ? v.toDouble() : double.tryParse(v.toString()) ?? 0);
double? _d(dynamic v) => v == null ? null : (v is num ? v.toDouble() : double.tryParse(v.toString()));
int? _i(dynamic v) => v == null ? null : (v is num ? v.toInt() : int.tryParse(v.toString()));
String? _s(dynamic v) {
  final t = v?.toString();
  return t == null || t.trim().isEmpty ? null : t;
}

DateTime? _date(dynamic v) => v == null ? null : DateTime.tryParse(v.toString());
List<Map<String, dynamic>> _maps(dynamic v) =>
    (v as List? ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();

/// A deduction from the hire. [type] is a HIRE_DEDUCTION option code.
class HireDeduction {
  String type;
  String? typeLabel;
  double amount;
  String? note;
  HireDeduction({required this.type, this.typeLabel, this.amount = 0, this.note});

  factory HireDeduction.fromJson(Map<String, dynamic> j) =>
      HireDeduction(type: j['type']?.toString() ?? '', typeLabel: _s(j['typeLabel']), amount: _z(j['amount']), note: _s(j['note']));

  Map<String, dynamic> toJson() => {'type': type, 'amount': amount, 'note': (note ?? '').trim().isEmpty ? null : note!.trim()};
}

class HirePayment {
  final String? voucherUuid;
  final String? voucherNo;
  final DateTime? date;
  final double amount;
  final String? modeLabel;
  final String? referenceNo;
  HirePayment({this.voucherUuid, this.voucherNo, this.date, this.amount = 0, this.modeLabel, this.referenceNo});

  factory HirePayment.fromJson(Map<String, dynamic> j) => HirePayment(
        voucherUuid: _s(j['voucherUuid']),
        voucherNo: _s(j['voucherNo']),
        date: _date(j['date']),
        amount: _z(j['amount']),
        modeLabel: _s(j['modeLabel']),
        referenceNo: _s(j['referenceNo']),
      );
}

class HireSlip {
  final String? challanNo;
  final String? vehicleNo;
  final String? ownerName;
  final String? ownerPhone;
  final String? brokerName;
  final String? brokerPhone;
  final int lrCount;
  final double hireAmount;
  final double advanceAmount;
  final List<HireDeduction> deductions;
  final double totalDeductions;
  final List<HirePayment> payments;
  final double totalPaid;
  final double balancePayable;
  final bool settled;
  final DateTime? settledAt;
  final String? settlementNote;

  HireSlip({
    this.challanNo,
    this.vehicleNo,
    this.ownerName,
    this.ownerPhone,
    this.brokerName,
    this.brokerPhone,
    this.lrCount = 0,
    this.hireAmount = 0,
    this.advanceAmount = 0,
    this.deductions = const [],
    this.totalDeductions = 0,
    this.payments = const [],
    this.totalPaid = 0,
    this.balancePayable = 0,
    this.settled = false,
    this.settledAt,
    this.settlementNote,
  });

  factory HireSlip.fromJson(Map<String, dynamic> j) => HireSlip(
        challanNo: _s(j['challanNo']),
        vehicleNo: _s(j['vehicleNo']),
        ownerName: _s(j['ownerName']),
        ownerPhone: _s(j['ownerPhone']),
        brokerName: _s(j['brokerName']),
        brokerPhone: _s(j['brokerPhone']),
        lrCount: _i(j['lrCount']) ?? 0,
        hireAmount: _z(j['hireAmount']),
        advanceAmount: _z(j['advanceAmount']),
        deductions: _maps(j['deductions']).map(HireDeduction.fromJson).toList(),
        totalDeductions: _z(j['totalDeductions']),
        payments: _maps(j['payments']).map(HirePayment.fromJson).toList(),
        totalPaid: _z(j['totalPaid']),
        balancePayable: _z(j['balancePayable']),
        settled: j['settled'] == true,
        settledAt: _date(j['settledAt']),
        settlementNote: _s(j['settlementNote']),
      );

  /// Who gets paid: the broker when there is one, else the owner.
  String? get payeePhone => brokerPhone ?? ownerPhone;
}

class TripSheetLr {
  final String? uuid;
  final String? lrNo;
  final String? consignee;
  final String? toCity;
  final int? packages;
  final double freight;
  TripSheetLr({this.uuid, this.lrNo, this.consignee, this.toCity, this.packages, this.freight = 0});

  factory TripSheetLr.fromJson(Map<String, dynamic> j) => TripSheetLr(
        uuid: _s(j['uuid']),
        lrNo: _s(j['lrNo']),
        consignee: _s(j['consignee']),
        toCity: _s(j['toCity']),
        packages: _i(j['packages']),
        freight: _z(j['freight']),
      );
}

class TripExpense {
  final String? type;
  final String? typeLabel;
  final int count;
  final double amount;
  TripExpense({this.type, this.typeLabel, this.count = 0, this.amount = 0});

  factory TripExpense.fromJson(Map<String, dynamic> j) =>
      TripExpense(type: _s(j['type']), typeLabel: _s(j['typeLabel']), count: _i(j['count']) ?? 0, amount: _z(j['amount']));
}

class TripSheet {
  final String? challanNo;
  final String? vehicleNo;
  final bool hired;
  final int? startKm;
  final int? endKm;
  final int? kms;
  final double? dieselLitres;
  final double? mileage;
  final List<TripSheetLr> lrs;
  final double income;
  final double hireCost;
  final List<TripExpense> expenses;
  final double totalExpenses;
  final double profit;

  TripSheet({
    this.challanNo,
    this.vehicleNo,
    this.hired = false,
    this.startKm,
    this.endKm,
    this.kms,
    this.dieselLitres,
    this.mileage,
    this.lrs = const [],
    this.income = 0,
    this.hireCost = 0,
    this.expenses = const [],
    this.totalExpenses = 0,
    this.profit = 0,
  });

  factory TripSheet.fromJson(Map<String, dynamic> j) => TripSheet(
        challanNo: _s(j['challanNo']),
        vehicleNo: _s(j['vehicleNo']),
        hired: j['hired'] == true,
        startKm: _i(j['startKm']),
        endKm: _i(j['endKm']),
        kms: _i(j['kms']),
        dieselLitres: _d(j['dieselLitres']),
        mileage: _d(j['mileage']),
        lrs: _maps(j['lrs']).map(TripSheetLr.fromJson).toList(),
        income: _z(j['income']),
        hireCost: _z(j['hireCost']),
        expenses: _maps(j['expenses']).map(TripExpense.fromJson).toList(),
        totalExpenses: _z(j['totalExpenses']),
        profit: _z(j['profit']),
      );
}
