import 'package:cargo_setu/l10n/translate_in.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';

import '../models/invoice_model.dart';
import '../services/invoice_api.dart';
import '../widgets/invoice_widgets.dart';
import 'package:get/get.dart' show Trans;

/// One money receipt: amount, mode, which invoices it settled, PDF, and cancel or cheque bounced.
class ReceiptDetailScreen extends StatefulWidget {
  final String uuid;
  /// For tests; defaults to the real API.
  final InvoiceApi? api;

  const ReceiptDetailScreen({super.key, this.api, required this.uuid});

  @override
  State<ReceiptDetailScreen> createState() => _ReceiptDetailScreenState();
}

class _ReceiptDetailScreenState extends State<ReceiptDetailScreen> {
  late final InvoiceApi _api = widget.api ?? InvoiceApi();
  PaymentModel? _p;
  String? _error;
  bool _busy = false;

  OptionController get _opt => OptionController.to;

  @override
  void initState() {
    super.initState();
    _opt.load(OptionLists.invoice).then((_) {
      if (mounted) setState(() {});
    });
    _load();
  }

  Future<void> _load() async {
    try {
      final p = await _api.payment(widget.uuid);
      if (mounted) setState(() => _p = p);
    } catch (e) {
      if (mounted) setState(() => _error = InvoiceApi.messageOf(e));
    }
  }

  Future<void> _run(Future<Object?> Function() action, {String? done}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (done != null) AppSnackbar.success(done);
      await _load();
    } catch (e) {
      AppSnackbar.error(InvoiceApi.messageOf(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String?> _askNote(String title, String message, {required bool required, String ok = 'OK'}) =>
      showDialog<String>(context: context, builder: (_) => _NoteDialog(title: title, message: message, required: required, ok: ok));

  Future<void> _cancel() async {
    final note = await _askNote('Cancel receipt'.tr,
        'The invoices it paid go back to unpaid. The receipt number stays used.'.tr, required: true, ok: 'Cancel receipt'.tr);
    if (note == null) return;
    await _run(() => _api.cancelPayment(widget.uuid, note: note), done: 'Receipt cancelled'.tr);
  }

  Future<void> _bounce() async {
    final note = await _askNote('Cheque bounced'.tr, 'The invoices it paid go back to unpaid.'.tr, required: false, ok: 'Mark bounced'.tr);
    if (note == null) return;
    await _run(() => _api.bounce(widget.uuid, note: note.isEmpty ? null : note), done: 'Marked as bounced'.tr);
  }

  Future<void> _share() async {
    final p = _p!;
    final picked = await showPdfSheet(context, title: 'Receipt PDF'.tr);
    if (picked == null) return;
    await _run(() async {
      final bytes = await _api.receiptPdf(widget.uuid);
      final name = 'Receipt_${safeFileName(p.receiptNo ?? 'receipt')}.pdf';
      switch (picked.$1) {
        case PdfAction.preview:
          await openPdfBytes(bytes, name);
        case PdfAction.download:
          await downloadPdfBytes(bytes, name);
        case PdfAction.whatsapp:
          await sharePdfOnWhatsApp(bytes, name,
              text: 'Receipt @receiptNo dated @formatDay: received @formatInr with thanks.'.trParamsIn(p.customerLanguage, {'receiptNo': '${p.receiptNo ?? ''}', 'formatDay': '${formatDay(p.receiptDate)}', 'formatInr': '${formatInr(p.amount)}'}));
      }
      return null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = _p;
    final canBounce = p != null && p.isReceived && (_opt.find(OptionLists.paymentMode, p.mode)?.metaBool('canBounce') ?? false);
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.primary),
        title: Text(p?.receiptNo ?? 'Receipt'.tr, style: const TextStyle(color: AppColors.primary, fontSize: 18, fontWeight: FontWeight.w700)),
      ),
      bottomNavigationBar: p == null
          ? null
          : actionBar(
              busy: _busy,
              buttons: [('Share receipt', Icons.share_outlined, _share, true)],
              more: [
                if (canBounce) PopupMenuItem(value: 'bounce', child: Text('Cheque bounced'.tr)),
                if (p.isReceived) PopupMenuItem(value: 'cancel', child: Text('Cancel receipt'.tr)),
              ],
              onMore: (v) => v == 'bounce' ? _bounce() : _cancel(),
            ),
      body: p == null
          ? Center(child: _error == null ? const CircularProgressIndicator() : Text(_error!))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
                Row(children: [
                  OptionStatusBadge(OptionLists.receiptStatus, p.status),
                  const SizedBox(width: 8),
                  Expanded(child: Text(formatDay(p.receiptDate), style: const TextStyle(fontWeight: FontWeight.w600))),
                ]),
                const SizedBox(height: 12),
                LrCard(title: 'Received'.tr, icon: Icons.payments_outlined, children: [
                  Text(p.partyName ?? '-', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  const SizedBox(height: 6),
                  TotalRow('Amount'.tr, formatInr(p.amount), bold: true),
                  if (p.tdsAmount > 0) TotalRow('TDS deducted'.tr, formatInr(p.tdsAmount)),
                  InfoLine('Mode'.tr, p.modeLabel ?? p.mode),
                  InfoLine(_opt.find(OptionLists.paymentMode, p.mode)?.metaString('referenceLabel') ?? 'Reference'.tr, p.referenceNo),
                  InfoLine('Cheque date'.tr, p.chequeDate == null ? null : formatDay(p.chequeDate)),
                  InfoLine('Bank'.tr, p.bankName),
                  InfoLine('Note'.tr, p.notes),
                ]),
                LrCard(title: 'Against invoices'.tr, icon: Icons.receipt_long_outlined, children: [
                  if (p.allocations.isEmpty) Text('Not against any invoice.'.tr),
                  for (final a in p.allocations)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(children: [
                        Expanded(child: Text('${a.invoiceNo ?? '-'} · ${formatDay(a.invoiceDate)}')),
                        Text(formatInr(a.amount), style: const TextStyle(fontWeight: FontWeight.w600)),
                      ]),
                    ),
                  if (p.unallocated > 0 && p.isReceived) ...[
                    const Divider(),
                    TotalRow('Kept as advance'.tr, formatInr(p.unallocated), bold: true),
                  ],
                ]),
              ]),
            ),
    );
  }
}

class _NoteDialog extends StatefulWidget {
  final String title;
  final String message;
  final bool required;
  final String ok;
  const _NoteDialog({required this.title, required this.message, required this.required, required this.ok});

  @override
  State<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<_NoteDialog> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ready = !widget.required || _c.text.trim().isNotEmpty;
    return AlertDialog(
      title: Text(widget.title),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(widget.message),
        TextField(
          controller: _c,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(labelText: widget.required ? 'Why? (required)'.tr : 'Note (optional)'.tr),
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text('Keep'.tr)),
        TextButton(onPressed: ready ? () => Navigator.of(context).pop(_c.text.trim()) : null, child: Text(widget.ok)),
      ],
    );
  }
}
