/// A delivery receipt (G4): the consignee's signed acknowledgement of an LR, with any shortage or
/// damage per item. Number, labels and LR fields come from the server.
library;

String? _s(dynamic v) {
  final t = v?.toString();
  return t == null || t.trim().isEmpty ? null : t;
}

int? _i(dynamic v) => v == null ? null : (v is num ? v.toInt() : int.tryParse(v.toString()));
DateTime? _date(dynamic v) => v == null ? null : DateTime.tryParse(v.toString());

/// One shortage / damage line. [damageType] is a DAMAGE_TYPE option code.
class DeliveryItem {
  String description;
  String? damageType;
  String? damageTypeLabel;
  int? quantity;
  String? remark;

  DeliveryItem({this.description = '', this.damageType, this.damageTypeLabel, this.quantity, this.remark});

  factory DeliveryItem.fromJson(Map<String, dynamic> j) => DeliveryItem(
        description: j['description']?.toString() ?? '',
        damageType: _s(j['damageType']),
        damageTypeLabel: _s(j['damageTypeLabel']),
        quantity: _i(j['quantity']),
        remark: _s(j['remark']),
      );

  Map<String, dynamic> toJson() => {
        'description': description.trim(),
        'damageType': damageType,
        'quantity': quantity,
        'remark': (remark ?? '').trim().isEmpty ? null : remark!.trim(),
      };
}

class DeliveryReceiptModel {
  /// Language (EN / HI) for messages to the customer; null when not set. Filled on detail reads.
  String? customerLanguage;

  static const active = 'ACTIVE';
  static const cancelled = 'CANCELLED';

  final String? uuid;
  final String? receiptNo;
  final String? lrUuid;
  final String? lrNo;
  final DateTime? deliveredAt;
  final String? receivedBy;
  final String? receiverPhone;
  final String? condition;
  final String? conditionLabel;
  final String? remarks;
  final String? status;
  final List<DeliveryItem> items;

  DeliveryReceiptModel({
    this.uuid,
    this.receiptNo,
    this.lrUuid,
    this.lrNo,
    this.deliveredAt,
    this.receivedBy,
    this.receiverPhone,
    this.condition,
    this.conditionLabel,
    this.remarks,
    this.status,
    List<DeliveryItem>? items,
  }) : items = items ?? [];

  factory DeliveryReceiptModel.fromJson(Map<String, dynamic> j) => DeliveryReceiptModel(
        uuid: _s(j['uuid']),
        receiptNo: _s(j['receiptNo']),
        lrUuid: _s(j['lrUuid']),
        lrNo: _s(j['lrNo']),
        deliveredAt: _date(j['deliveredAt']),
        receivedBy: _s(j['receivedBy']),
        receiverPhone: _s(j['receiverPhone']),
        condition: _s(j['condition']),
        conditionLabel: _s(j['conditionLabel']),
        remarks: _s(j['remarks']),
        status: _s(j['status']),
        items: (j['items'] as List? ?? const [])
            .whereType<Map>()
            .map((e) => DeliveryItem.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      )..customerLanguage = j['customerLanguage'] as String?;

  bool get isCancelled => status == cancelled;
  String get displayNo => receiptNo ?? '-';
}
