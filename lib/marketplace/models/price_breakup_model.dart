/// Every rupee of a freight amount, as worked out by the server
/// (GET /marketplace/price-breakup or a booking's priceBreakup).
class PriceBreakupModel {
  final double freight;
  final String? paymentTerms;
  final int advancePercent;
  final double advanceAmount;
  final int advanceDueHours;
  final double balanceAmount;
  final int balanceDueHours;
  final double platformFee;
  final String platformFeePayer;
  final double transporterReceives;
  final double shipperPays;
  final double? askingPrice;
  final bool instantBook;
  /// False when the poster fixed the price: no -/+ on the bid bar.
  final bool priceNegotiable;
  final int bidStep;
  final double? minBid;
  final double? maxBid;

  const PriceBreakupModel({
    required this.freight,
    this.paymentTerms,
    this.advancePercent = 0,
    this.advanceAmount = 0,
    this.advanceDueHours = 0,
    this.balanceAmount = 0,
    this.balanceDueHours = 0,
    this.platformFee = 0,
    this.platformFeePayer = 'TRANSPORTER',
    this.transporterReceives = 0,
    this.shipperPays = 0,
    this.askingPrice,
    this.instantBook = false,
    this.priceNegotiable = true,
    this.bidStep = 100,
    this.minBid,
    this.maxBid,
  });

  bool get transporterPaysFee => platformFeePayer != 'SHIPPER';

  static double _d(dynamic v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;
  static double? _dn(dynamic v) => v == null ? null : _d(v);

  factory PriceBreakupModel.fromJson(Map<String, dynamic> json) => PriceBreakupModel(
        freight: _d(json['freight']),
        paymentTerms: json['paymentTerms']?.toString(),
        advancePercent: (json['advancePercent'] as num?)?.toInt() ?? 0,
        advanceAmount: _d(json['advanceAmount']),
        advanceDueHours: (json['advanceDueHours'] as num?)?.toInt() ?? 0,
        balanceAmount: _d(json['balanceAmount']),
        balanceDueHours: (json['balanceDueHours'] as num?)?.toInt() ?? 0,
        platformFee: _d(json['platformFee']),
        platformFeePayer: json['platformFeePayer']?.toString() ?? 'TRANSPORTER',
        transporterReceives: _d(json['transporterReceives']),
        shipperPays: _d(json['shipperPays']),
        askingPrice: _dn(json['askingPrice']),
        instantBook: json['instantBook'] == true,
        priceNegotiable: json['priceNegotiable'] != false,
        bidStep: (json['bidStep'] as num?)?.toInt() ?? 100,
        minBid: _dn(json['minBid']),
        maxBid: _dn(json['maxBid']),
      );
}
