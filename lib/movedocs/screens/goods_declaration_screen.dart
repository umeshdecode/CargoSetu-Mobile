import 'package:cargo_setu/documents/linked_documents.dart';
import 'package:cargo_setu/invoice/widgets/invoice_widgets.dart' show PdfAction, showPdfSheet;
import 'package:cargo_setu/lr/widgets/lr_widgets.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../move_docs_api.dart';
import '../move_docs_model.dart';

/// One saved goods declaration: customer, risk, items with value, signature state, PDF, cancel.
class GoodsDeclarationScreen extends StatefulWidget {
  final String uuid;
  const GoodsDeclarationScreen({super.key, required this.uuid});

  @override
  State<GoodsDeclarationScreen> createState() => _GoodsDeclarationScreenState();
}

class _GoodsDeclarationScreenState extends State<GoodsDeclarationScreen> {
  final _api = MoveDocsApi();
  GoodsDeclaration? _d;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await _api.declaration(widget.uuid);
      if (mounted) setState(() => _d = d);
    } catch (e) {
      if (mounted) setState(() => _error = MoveDocsApi.messageOf(e));
    }
  }

  Future<void> _pdf() async {
    final d = _d;
    if (d == null || _busy) return;
    final picked = await showPdfSheet(context, title: 'Goods declaration PDF'.tr);
    if (picked == null) return;
    setState(() => _busy = true);
    try {
      final bytes = await _api.declarationPdf(widget.uuid);
      final name = 'Goods_declaration_${safeFileName(d.displayNo)}.pdf';
      switch (picked.$1) {
        case PdfAction.preview:
          await openPdfBytes(bytes, name);
        case PdfAction.download:
          await downloadPdfBytes(bytes, name);
        case PdfAction.whatsapp:
          await sharePdfOnWhatsApp(bytes, name,
              phone: d.customerPhone,
              text: 'Goods declaration @no, declared value @amount'.trParams({'no': d.displayNo, 'amount': formatInr(d.totalValue)}));
      }
    } catch (e) {
      AppSnackbar.error(MoveDocsApi.messageOf(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancel() async {
    final note = await askCancelNote(context, 'Cancel declaration'.tr);
    if (note == null) return;
    try {
      final d = await _api.cancelDeclaration(widget.uuid, note);
      if (mounted) setState(() => _d = d);
      AppSnackbar.success('Declaration cancelled'.tr);
    } catch (e) {
      AppSnackbar.error(MoveDocsApi.messageOf(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.primary),
        title: Text(d?.displayNo ?? 'Goods declaration'.tr,
            style: const TextStyle(color: AppColors.primary, fontSize: 18, fontWeight: FontWeight.w700)),
        actions: [
          if (d != null) IconButton(tooltip: 'PDF'.tr, onPressed: _busy ? null : _pdf, icon: const Icon(Icons.picture_as_pdf_outlined)),
          if (d != null && !d.isCancelled)
            IconButton(tooltip: 'Cancel declaration'.tr, onPressed: _cancel, icon: const Icon(Icons.block)),
        ],
      ),
      body: d == null
          ? Center(child: _error == null ? const CircularProgressIndicator() : Text(_error!, textAlign: TextAlign.center))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
                if (d.isCancelled)
                  LrCard(title: 'Cancelled'.tr, icon: Icons.block, children: [if (d.cancelNote != null) Text(d.cancelNote!)]),
                LrCard(title: 'Customer'.tr, icon: Icons.person_outline, children: [
                  InfoLine('Name'.tr, d.customerName, bold: true),
                  InfoLine('Phone'.tr, d.customerPhone),
                  InfoLine('Route'.tr, [d.fromCity, d.toCity].whereType<String>().join(' → ')),
                  InfoLine('Date'.tr, formatDay(d.declarationDate)),
                  InfoLine('Risk'.tr, d.riskTypeLabel),
                  InfoLine('Signed'.tr, d.signed ? [formatDay(d.signedAt), d.signedPlace].whereType<String>().join(' · ') : 'Not signed in the app'.tr),
                ]),
                LrCard(
                  title: 'Goods'.tr,
                  icon: Icons.inventory_2_outlined,
                  trailing: Text(formatInr(d.totalValue), style: const TextStyle(fontWeight: FontWeight.w800)),
                  children: [
                    for (final i in d.items)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(children: [
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(i.itemName, style: const TextStyle(fontWeight: FontWeight.w600)),
                              Text([i.roomName, '× ${i.quantity}', i.conditionLabel].whereType<String>().join(' · '),
                                  style: const TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant)),
                            ]),
                          ),
                          Text(formatInr(i.amount)),
                        ]),
                      ),
                  ],
                ),
                if ((d.remarks ?? '').isNotEmpty) LrCard(title: 'Remarks'.tr, icon: Icons.notes_outlined, children: [Text(d.remarks!)]),
                if (d.uuid != null) LinkedDocumentsCard(type: DocType.goodsDeclaration, uuid: d.uuid!, refreshKey: d),
              ]),
            ),
    );
  }
}

/// Asks for an optional cancel note. Null when the user backs out.
Future<String?> askCancelNote(BuildContext context, String title) async {
  final c = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(controller: c, decoration: InputDecoration(hintText: 'Reason (optional)'.tr), maxLines: 2),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text('Back'.tr)),
        TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text('Cancel it'.tr)),
      ],
    ),
  );
  final text = c.text.trim();
  Future<void>.delayed(const Duration(milliseconds: 800), c.dispose);
  return ok == true ? text : null;
}
