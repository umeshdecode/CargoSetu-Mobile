import 'package:cargo_setu/l10n/translate_in.dart';
import 'package:cargo_setu/documents/linked_documents.dart';
import 'package:cargo_setu/invoice/widgets/invoice_widgets.dart' show PdfAction, showPdfSheet;
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../models/delivery_receipt_model.dart';
import '../services/lr_api.dart';
import '../widgets/lr_widgets.dart';

/// One delivery receipt: who received the goods, condition, shortage / damage lines, PDF.
class DeliveryReceiptScreen extends StatefulWidget {
  final String uuid;
  const DeliveryReceiptScreen({super.key, required this.uuid});

  @override
  State<DeliveryReceiptScreen> createState() => _DeliveryReceiptScreenState();
}

class _DeliveryReceiptScreenState extends State<DeliveryReceiptScreen> {
  final _api = LrApi();
  DeliveryReceiptModel? _r;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    OptionController.to.load([OptionLists.damageType, OptionLists.podCondition]).then((_) {
      if (mounted) setState(() {});
    });
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await _api.deliveryReceipt(widget.uuid);
      if (mounted) setState(() => _r = r);
    } catch (e) {
      if (mounted) setState(() => _error = LrApi.messageOf(e));
    }
  }

  Future<void> _pdf() async {
    final r = _r;
    if (r == null || _busy) return;
    final picked = await showPdfSheet(context, title: 'Delivery receipt PDF'.tr);
    if (picked == null) return;
    setState(() => _busy = true);
    try {
      final bytes = await _api.deliveryReceiptPdf(widget.uuid);
      final name = 'Delivery_receipt_${safeFileName(r.displayNo)}.pdf';
      switch (picked.$1) {
        case PdfAction.preview:
          await openPdfBytes(bytes, name);
        case PdfAction.download:
          await downloadPdfBytes(bytes, name);
        case PdfAction.whatsapp:
          await sharePdfOnWhatsApp(bytes, name,
              phone: r.receiverPhone,
              text: 'Delivery receipt @no for LR @lr'.trParamsIn(r.customerLanguage, {'no': r.displayNo, 'lr': r.lrNo ?? '-'}));
      }
    } catch (e) {
      AppSnackbar.error(LrApi.messageOf(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = _r;
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.primary),
        title: Text(r?.displayNo ?? 'Delivery receipt'.tr,
            style: const TextStyle(color: AppColors.primary, fontSize: 18, fontWeight: FontWeight.w700)),
        actions: [
          if (r != null)
            IconButton(tooltip: 'PDF', icon: const Icon(Icons.picture_as_pdf_outlined), onPressed: _busy ? null : _pdf),
        ],
      ),
      body: r == null
          ? Center(child: _error != null ? Text(_error!) : const CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
                LrCard(title: 'Delivery'.tr, icon: Icons.task_alt, children: [
                  InfoLine('LR no.'.tr, r.lrNo, bold: true),
                  InfoLine('Delivered on'.tr,
                      r.deliveredAt == null ? null : '${formatDay(r.deliveredAt)} ${TimeOfDay.fromDateTime(r.deliveredAt!).format(context)}'),
                  InfoLine('Received by'.tr, r.receivedBy),
                  InfoLine('Phone'.tr, r.receiverPhone),
                  InfoLine('Condition'.tr, r.conditionLabel ?? OptionController.to.labelOf(OptionLists.podCondition, r.condition)),
                  InfoLine('Remarks'.tr, r.remarks),
                  if (r.isCancelled) InfoLine('Status'.tr, 'Cancelled'.tr, bold: true),
                ]),
                LrCard(
                  title: 'Shortage / damage'.tr,
                  icon: Icons.report_gmailerrorred_outlined,
                  children: [
                    if (r.items.isEmpty) Text('All goods received in good condition.'.tr),
                    for (final i in r.items)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(i.description, style: const TextStyle(fontWeight: FontWeight.w600)),
                              if ((i.remark ?? '').isNotEmpty)
                                Text(i.remark!, style: const TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant)),
                            ]),
                          ),
                          if (i.quantity != null) Text('× ${i.quantity}  '),
                          if (i.damageType != null) OptionStatusBadge(OptionLists.damageType, i.damageType!),
                        ]),
                      ),
                  ],
                ),
                LinkedDocumentsCard(type: DocType.deliveryReceipt, uuid: widget.uuid),
              ]),
            ),
    );
  }
}
