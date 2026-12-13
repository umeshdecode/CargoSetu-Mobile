import 'package:cargo_setu/documents/linked_documents.dart';
import 'package:cargo_setu/invoice/widgets/invoice_widgets.dart' show PdfAction, showPdfSheet, actionBar;
import 'package:cargo_setu/lr/widgets/lr_widgets.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../models/voucher_model.dart';
import '../services/voucher_api.dart';

/// One payment voucher: amount, head, who was paid, links, PDF / WhatsApp, and cancel with a note.
class VoucherDetailScreen extends StatefulWidget {
  final String uuid;
  const VoucherDetailScreen({super.key, required this.uuid});

  @override
  State<VoucherDetailScreen> createState() => _VoucherDetailScreenState();
}

class _VoucherDetailScreenState extends State<VoucherDetailScreen> {
  final _api = VoucherApi();
  VoucherModel? _v;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    OptionController.to.load(OptionLists.voucher).then((_) {
      if (mounted) setState(() {});
    });
    _load();
  }

  Future<void> _load() async {
    try {
      final v = await _api.get(widget.uuid);
      if (mounted) setState(() => _v = v);
    } catch (e) {
      if (mounted) setState(() => _error = VoucherApi.messageOf(e));
    }
  }

  Future<void> _pdf() async {
    final v = _v;
    if (v == null || _busy) return;
    final picked = await showPdfSheet(context, title: 'Voucher PDF'.tr);
    if (picked == null) return;
    setState(() => _busy = true);
    try {
      final bytes = await _api.pdf(widget.uuid);
      final name = 'Voucher_${safeFileName(v.displayNo)}.pdf';
      switch (picked.$1) {
        case PdfAction.preview:
          await openPdfBytes(bytes, name);
        case PdfAction.download:
          await downloadPdfBytes(bytes, name);
        case PdfAction.whatsapp:
          await sharePdfOnWhatsApp(bytes, name,
              phone: v.paidToPhone,
              text: 'Payment voucher @no for @amount'.trParams({'no': v.displayNo, 'amount': formatInr(v.amount)}));
      }
    } catch (e) {
      AppSnackbar.error(VoucherApi.messageOf(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancel() async {
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Cancel voucher'.tr),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('The number stays used and the PDF shows CANCELLED.'.tr),
          const SizedBox(height: 8),
          TextField(controller: note, decoration: InputDecoration(labelText: 'Why? (required)'.tr)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text('Keep'.tr)),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text('Cancel voucher'.tr)),
        ],
      ),
    );
    final text = note.text.trim();
    note.dispose();
    if (ok != true) return;
    if (text.isEmpty) {
      AppSnackbar.error('Enter why the voucher is cancelled.'.tr);
      return;
    }
    setState(() => _busy = true);
    try {
      final v = await _api.cancel(widget.uuid, note: text);
      if (mounted) setState(() => _v = v);
      AppSnackbar.success('Voucher cancelled'.tr);
    } catch (e) {
      AppSnackbar.error(VoucherApi.messageOf(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = _v;
    final opt = OptionController.to;
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.primary),
        title: Text(v?.displayNo ?? 'Voucher'.tr,
            style: const TextStyle(color: AppColors.primary, fontSize: 18, fontWeight: FontWeight.w700)),
      ),
      bottomNavigationBar: v == null
          ? null
          : actionBar(
              busy: _busy,
              buttons: [('Share'.tr, Icons.share_outlined, _pdf, true)],
              more: [if (!v.isCancelled) PopupMenuItem(value: 'cancel', child: Text('Cancel voucher'.tr))],
              onMore: (_) => _cancel(),
            ),
      body: v == null
          ? Center(child: _error != null ? Text(_error!) : const CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
                  ),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(v.voucherTypeLabel ?? opt.labelOf(OptionLists.voucherType, v.voucherType),
                            style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.primary)),
                        Text(formatInr(v.amount),
                            style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primary,
                                decoration: v.isCancelled ? TextDecoration.lineThrough : null)),
                      ]),
                    ),
                    Text(formatDay(v.voucherDate), style: const TextStyle(fontWeight: FontWeight.w600)),
                  ]),
                ),
                if (v.isCancelled)
                  LrCard(title: 'Cancelled'.tr, icon: Icons.block, children: [InfoLine('Note'.tr, v.cancelNote)]),
                LrCard(title: 'Paid to'.tr, icon: Icons.person_outline, children: [
                  Text(v.paidTo, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  InfoLine('Phone'.tr, v.paidToPhone),
                  InfoLine('Payment mode'.tr, v.paymentModeLabel ?? opt.labelOf(OptionLists.paymentMode, v.paymentMode)),
                  InfoLine('Reference no.'.tr, v.referenceNo),
                ]),
                LrCard(title: 'Details'.tr, icon: Icons.notes_outlined, children: [
                  InfoLine('LR no.'.tr, v.lrNo),
                  InfoLine('Challan'.tr, v.challanNo),
                  InfoLine('Vehicle no.'.tr, v.vehicleNo),
                  InfoLine('Narration'.tr, v.narration),
                ]),
                LinkedDocumentsCard(type: DocType.voucher, uuid: widget.uuid),
              ]),
            ),
    );
  }
}
