import 'package:cargo_setu/invoice/screens/invoice_detail_screen.dart';
import 'package:cargo_setu/lr/screens/challan_detail_screen.dart';
import 'package:cargo_setu/lr/screens/delivery_receipt_screen.dart';
import 'package:cargo_setu/lr/screens/lr_detail_screen.dart';
import 'package:cargo_setu/lr/widgets/lr_widgets.dart';
import 'package:cargo_setu/network/api_request.dart';
import 'package:cargo_setu/quotation/screens/quotation_detail_screen.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/util/url_const.dart';
import 'package:cargo_setu/voucher/screens/voucher_detail_screen.dart';
import 'package:cargo_setu/movedocs/screens/goods_declaration_screen.dart';
import 'package:cargo_setu/movedocs/screens/vehicle_report_screen.dart';
import 'package:cargo_setu/g6docs/screens/agreement_screens.dart';
import 'package:cargo_setu/g6docs/screens/damage_claim_screens.dart';
import 'package:cargo_setu/g6docs/screens/run_sheet_screens.dart';
import 'package:cargo_setu/g6docs/screens/transit_insurance_screens.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Document types as the server names them in /document-links.
class DocType {
  static const quotation = 'QUOTATION';
  static const proforma = 'PROFORMA';
  static const invoice = 'INVOICE';
  static const receipt = 'RECEIPT';
  static const lr = 'LR';
  static const challan = 'CHALLAN';
  static const deliveryReceipt = 'DELIVERY_RECEIPT';
  static const voucher = 'VOUCHER';
  static const goodsDeclaration = 'GOODS_DECLARATION';
  static const vehicleCondition = 'VEHICLE_CONDITION';
  static const runSheet = 'RUN_SHEET';
  static const damageClaim = 'DAMAGE_CLAIM';
  static const transitInsurance = 'TRANSIT_INSURANCE';
  static const serviceAgreement = 'SERVICE_AGREEMENT';
}

/// A short view of a linked document: enough to show it and open it.
class DocRef {
  final String type;
  final String? typeLabel;
  final String? uuid;
  final String? number;
  final DateTime? date;
  final String? statusLabel;
  final double? amount;

  DocRef({required this.type, this.typeLabel, this.uuid, this.number, this.date, this.statusLabel, this.amount});

  factory DocRef.fromJson(Map<String, dynamic> j) => DocRef(
        type: j['type']?.toString() ?? '',
        typeLabel: j['typeLabel']?.toString(),
        uuid: j['uuid']?.toString(),
        number: j['number']?.toString(),
        date: j['date'] == null ? null : DateTime.tryParse(j['date'].toString()),
        statusLabel: j['statusLabel']?.toString(),
        amount: j['amount'] is num ? (j['amount'] as num).toDouble() : double.tryParse('${j['amount'] ?? ''}'),
      );
}

/// Documents a document was made from ([parents]) and the ones made from it ([children]).
class LinkedDocs {
  final List<DocRef> parents;
  final List<DocRef> children;
  const LinkedDocs(this.parents, this.children);
  bool get isEmpty => parents.isEmpty && children.isEmpty;

  static Future<LinkedDocs> load(String type, String uuid) async {
    final r = await ApiRequest().get(url: Urls.documentLinks, queryParams: {'type': type, 'uuid': uuid});
    final body = r.data is Map ? Map<String, dynamic>.from(r.data) : const <String, dynamic>{};
    final data = body['data'] is Map ? Map<String, dynamic>.from(body['data']) : const <String, dynamic>{};
    List<DocRef> refs(dynamic v) =>
        (v as List? ?? const []).whereType<Map>().map((e) => DocRef.fromJson(Map<String, dynamic>.from(e))).toList();
    return LinkedDocs(refs(data['parents']), refs(data['children']));
  }
}

/// Opens the screen of a linked document. Returns false for a type the app has no screen for.
Future<bool> openLinkedDocument(DocRef d) async {
  final uuid = d.uuid;
  if (uuid == null) return false;
  switch (d.type) {
    case DocType.quotation:
      await Get.to(() => QuotationDetailScreen(uuid: uuid), preventDuplicates: false);
    case DocType.invoice:
    case DocType.proforma:
      await Get.to(() => InvoiceDetailScreen(uuid: uuid), preventDuplicates: false);
    case DocType.lr:
      await Get.to(() => LrDetailScreen(uuid: uuid), preventDuplicates: false);
    case DocType.challan:
      await Get.to(() => ChallanDetailScreen(uuid: uuid), preventDuplicates: false);
    case DocType.deliveryReceipt:
      await Get.to(() => DeliveryReceiptScreen(uuid: uuid), preventDuplicates: false);
    case DocType.voucher:
      await Get.to(() => VoucherDetailScreen(uuid: uuid), preventDuplicates: false);
    case DocType.goodsDeclaration:
      await Get.to(() => GoodsDeclarationScreen(uuid: uuid), preventDuplicates: false);
    case DocType.vehicleCondition:
      await Get.to(() => VehicleReportScreen(uuid: uuid), preventDuplicates: false);
    case DocType.runSheet:
      await Get.to(() => RunSheetScreen(uuid: uuid), preventDuplicates: false);
    case DocType.damageClaim:
      await Get.to(() => DamageClaimScreen(uuid: uuid), preventDuplicates: false);
    case DocType.transitInsurance:
      await Get.to(() => TransitInsuranceScreen(uuid: uuid), preventDuplicates: false);
    case DocType.serviceAgreement:
      await Get.to(() => ServiceAgreementScreen(uuid: uuid), preventDuplicates: false);
    default:
      return false;
  }
  return true;
}

/// "Linked documents" card: where this document came from and what was made from it.
/// Hidden while loading, on error and when there is nothing linked.
class LinkedDocumentsCard extends StatefulWidget {
  final String type;
  final String uuid;

  /// Changing this (for example after an action on the screen) reloads the links.
  final Object? refreshKey;
  const LinkedDocumentsCard({super.key, required this.type, required this.uuid, this.refreshKey});

  @override
  State<LinkedDocumentsCard> createState() => _LinkedDocumentsCardState();
}

class _LinkedDocumentsCardState extends State<LinkedDocumentsCard> {
  LinkedDocs? _docs;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(LinkedDocumentsCard old) {
    super.didUpdateWidget(old);
    if (old.uuid != widget.uuid || old.refreshKey != widget.refreshKey) _load();
  }

  Future<void> _load() async {
    try {
      final d = await LinkedDocs.load(widget.type, widget.uuid);
      if (mounted) setState(() => _docs = d);
    } catch (_) {
      // Links are extra information; the screen works without them.
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _docs;
    if (d == null || d.isEmpty) return const SizedBox.shrink();
    return LrCard(title: 'Linked documents'.tr, icon: Icons.account_tree_outlined, children: [
      if (d.parents.isNotEmpty) _heading('Made from'.tr),
      for (final r in d.parents) _tile(r),
      if (d.children.isNotEmpty) _heading('Made from this'.tr),
      for (final r in d.children) _tile(r),
    ]);
  }

  Widget _heading(String text) => Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 2),
        child: Text(text, style: const TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant, fontWeight: FontWeight.w600)),
      );

  Widget _tile(DocRef r) => InkWell(
        onTap: () async {
          if (await openLinkedDocument(r)) _load();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${r.typeLabel ?? r.type} · ${r.number ?? 'Draft'.tr}', style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(
                  [if (r.date != null) formatDay(r.date), if ((r.statusLabel ?? '').isNotEmpty) r.statusLabel!].join(' · '),
                  style: const TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant),
                ),
              ]),
            ),
            if (r.amount != null) Text(formatInr(r.amount!), style: const TextStyle(fontWeight: FontWeight.w700)),
            const Icon(Icons.chevron_right, size: 18),
          ]),
        ),
      );
}
