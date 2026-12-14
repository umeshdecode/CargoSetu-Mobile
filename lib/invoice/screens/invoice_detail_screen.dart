import 'package:cargo_setu/documents/linked_documents.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/util/close_screen.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../models/invoice_model.dart';
import '../services/invoice_api.dart';
import '../widgets/invoice_widgets.dart';
import 'invoice_editor_screen.dart';
import 'receipt_detail_screen.dart';
import 'record_payment_screen.dart';

/// One invoice: party, charges, totals, payments, and the actions its status allows
/// (edit and issue a draft, record a payment, PDF, cancel).
class InvoiceDetailScreen extends StatefulWidget {
  final String uuid;
  /// For tests; defaults to the real API.
  final InvoiceApi? api;

  const InvoiceDetailScreen({super.key, this.api, required this.uuid});

  @override
  State<InvoiceDetailScreen> createState() => _InvoiceDetailScreenState();
}

class _InvoiceDetailScreenState extends State<InvoiceDetailScreen> {
  late final InvoiceApi _api = widget.api ?? InvoiceApi();
  InvoiceModel? _inv;
  String? _error;
  bool _loading = true;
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
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final inv = await _api.get(widget.uuid);
      if (mounted) setState(() => _inv = inv);
    } catch (e) {
      if (mounted) setState(() => _error = InvoiceApi.messageOf(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<T?> _run<T>(Future<T> Function() action, {String? done, bool reload = true}) async {
    if (_busy) return null;
    setState(() => _busy = true);
    try {
      final r = await action();
      if (done != null) AppSnackbar.success(done);
      if (reload) await _load();
      return r;
    } catch (e) {
      AppSnackbar.error(InvoiceApi.messageOf(e));
      return null;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit() async {
    final saved = await Get.to<InvoiceModel>(() => InvoiceEditorScreen(uuid: widget.uuid));
    if (saved != null) _load();
  }

  Future<void> _issue() async {
    final proforma = _inv?.proforma ?? false;
    final ok = await confirmDialog(
        context,
        proforma ? 'Issue proforma'.tr : 'Issue invoice',
        proforma
            ? 'The proforma gets its number now and can no longer be edited. It is not a tax invoice: convert it when you bill.'.tr
            : 'The invoice gets its number now and can no longer be edited. Any advance from the customer is adjusted.',
        okLabel: 'Issue');
    if (!ok) return;
    final first = await _run(() => _api.issue(widget.uuid), reload: false);
    if (first == null) return;
    if (first.isDraft && first.warnings.isNotEmpty && mounted) {
      final go = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Before you issue'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final w in first.warnings)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Icon(Icons.warning_amber_rounded, color: Color(0xFFEA580C), size: 20),
                  const SizedBox(width: 8),
                  Expanded(child: Text(w)),
                ]),
              ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Not now')),
            TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Issue anyway')),
          ],
        ),
      );
      if (go != true) {
        await _load();
        return;
      }
      await _run(() => _api.issue(widget.uuid, confirm: true), done: 'Invoice issued');
      return;
    }
    AppSnackbar.success('Invoice ${first.displayNo} issued');
    await _load();
  }

  /// Turns the issued proforma into a draft tax invoice and opens that draft.
  Future<void> _convert() async {
    final ok = await confirmDialog(context, 'Convert to tax invoice'.tr,
        'A draft tax invoice is made with the same party and charges. Check it and issue it. This proforma is marked converted.'.tr,
        okLabel: 'Convert'.tr);
    if (!ok) return;
    final draft = await _run(() => _api.convert(widget.uuid), reload: false);
    if (draft?.uuid == null) return;
    AppSnackbar.success('Draft tax invoice made'.tr);
    await Get.off(() => InvoiceDetailScreen(uuid: draft!.uuid!), preventDuplicates: false);
  }

  Future<void> _openInvoice(String uuid) async {
    await Get.to(() => InvoiceDetailScreen(uuid: uuid), preventDuplicates: false);
    _load();
  }

  Future<void> _delete() async {
    if (!await confirmDialog(context, 'Delete draft', 'This draft invoice will be deleted.', okLabel: 'Delete')) return;
    final ok = await _run(() async {
      await _api.delete(widget.uuid);
      return true;
    }, done: 'Draft deleted', reload: false);
    if (ok == true) closeScreen();
  }

  Future<void> _cancel() async {
    final reasons = _opt.list(OptionLists.invoiceCancelReason);
    final r = await showDialog<(String, String?)>(context: context, builder: (_) => _CancelDialog(reasons: reasons));
    if (r == null) return;
    await _run(() => _api.cancel(widget.uuid, reason: r.$1, note: r.$2), done: 'Invoice cancelled');
  }

  Future<void> _recordPayment() async {
    final inv = _inv!;
    final saved = await Get.to<PaymentModel>(() => RecordPaymentScreen(customerId: inv.customerId, invoice: inv));
    if (saved != null) _load();
  }

  Future<void> _share() async {
    final inv = _inv!;
    final picked = await showPdfSheet(context, title: 'Invoice PDF', copies: _opt.list(OptionLists.invoiceCopy));
    if (picked == null) return;
    final (what, copies) = picked;
    await _run(() async {
      final bytes = await _api.pdf(widget.uuid, copies: copies.toList());
      final name = 'Invoice_${safeFileName(inv.displayNo)}.pdf';
      switch (what) {
        case PdfAction.preview:
          await openPdfBytes(bytes, name);
        case PdfAction.download:
          await downloadPdfBytes(bytes, name);
        case PdfAction.whatsapp:
          await sharePdfOnWhatsApp(bytes, name, phone: inv.billTo.phone, text: _shareText(inv));
      }
      return true;
    }, reload: false);
  }

  /// Freight bill: the same invoice laid out LR by LR, for transport customers who check each LR.
  Future<void> _freightBill() async {
    final inv = _inv!;
    final picked = await showPdfSheet(context, title: 'Freight bill PDF'.tr);
    if (picked == null) return;
    await _run(() async {
      final bytes = await _api.freightBillPdf(widget.uuid);
      final name = 'Freight_bill_${safeFileName(inv.displayNo)}.pdf';
      switch (picked.$1) {
        case PdfAction.preview:
          await openPdfBytes(bytes, name);
        case PdfAction.download:
          await downloadPdfBytes(bytes, name);
        case PdfAction.whatsapp:
          await sharePdfOnWhatsApp(bytes, name,
              phone: inv.billTo.phone,
              text: 'Freight bill @no for @n LRs, @amount'.trParams(
                  {'no': inv.displayNo, 'n': '${inv.lrs.length}', 'amount': formatInr(inv.grandTotal)}));
      }
      return true;
    }, reload: false);
  }

  String _shareText(InvoiceModel inv) {
    final b = StringBuffer('Invoice ${inv.displayNo} dated ${formatDay(inv.invoiceDate)} for ${formatInr(inv.grandTotal)}.');
    if (inv.isOpen) {
      b.write(' Balance due ${formatInr(inv.balanceDue)}');
      if (inv.dueDate != null) b.write(' by ${formatDay(inv.dueDate)}');
      b.write('.');
    }
    return b.toString();
  }

  @override
  Widget build(BuildContext context) {
    final inv = _inv;
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.primary),
        title: Text(inv?.displayNo ?? 'Invoice',
            style: const TextStyle(color: AppColors.primary, fontSize: 18, fontWeight: FontWeight.w700)),
        actions: [
          if (inv != null) IconButton(tooltip: 'PDF', icon: const Icon(Icons.picture_as_pdf_outlined), onPressed: _busy ? null : _share),
        ],
      ),
      bottomNavigationBar: inv == null ? null : _actions(inv),
      body: _loading && inv == null
          ? const Center(child: CircularProgressIndicator())
          : _error != null && inv == null
              ? Center(child: Text(_error!))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: _body(inv!)),
                ),
    );
  }

  List<Widget> _body(InvoiceModel inv) {
    String state(String? code) => code == null ? '' : _opt.labelOf(OptionLists.indianState, code);
    final p = inv.billTo;
    return [
      Row(children: [
        OptionStatusBadge(OptionLists.invoiceStatus, inv.status),
        if (inv.isOverdue) ...[
          const SizedBox(width: 6),
          const OptionStatusBadge(OptionLists.paymentStatus, InvoiceStatus.overdue),
        ],
        const SizedBox(width: 8),
        Expanded(
          child: Text(inv.docKindLabel ?? (inv.isBillOfSupply ? 'Bill of supply' : 'Tax invoice'),
              style: const TextStyle(fontWeight: FontWeight.w600)),
        ),
      ]),
      const SizedBox(height: 12),
      if (inv.isOpen || inv.status == InvoiceStatus.paid) _balanceCard(inv),
      if (inv.isCancelled)
        LrCard(title: 'Cancelled', icon: Icons.block, children: [
          InfoLine('Reason', _opt.labelOf(OptionLists.invoiceCancelReason, inv.cancelReason)),
          InfoLine('Note', inv.cancelNote),
        ]),
      if (inv.isDraft)
        const Padding(
          padding: EdgeInsets.only(bottom: 12),
          child: Text('Draft: no number yet. Check it, then tap Issue.', style: TextStyle(color: AppColors.onSurfaceVariant)),
        ),
      if (inv.proforma) _proformaNote(inv),
      if (!inv.proforma && inv.proformaUuid != null)
        LrCard(title: 'Made from proforma'.tr, icon: Icons.description_outlined, children: [
          InkWell(
            onTap: () => _openInvoice(inv.proformaUuid!),
            child: Row(children: [
              Expanded(child: Text(inv.proformaNo ?? '-', style: const TextStyle(fontWeight: FontWeight.w700))),
              const Icon(Icons.chevron_right, size: 18),
            ]),
          ),
        ]),
      LrCard(title: 'Bill to', icon: Icons.person_outline, children: [
        Text(p.name ?? '-', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        if ((p.address ?? '').isNotEmpty) Text(p.address!),
        Text([p.city, state(p.stateCode), p.pincode].where((e) => (e ?? '').isNotEmpty).join(', ')),
        InfoLine('GSTIN', p.gstin),
        InfoLine('Phone', p.phone),
      ]),
      LrCard(title: 'Invoice', icon: Icons.event_note_outlined, children: [
        InfoLine('Date', formatDay(inv.invoiceDate)),
        if (!inv.isDraft) InfoLine('Due', inv.dueDate == null ? null : formatDay(inv.dueDate)),
        InfoLine('Place of supply', inv.placeOfSupplyName),
        InfoLine('Route', inv.route),
        InfoLine('Reverse charge', inv.reverseCharge ? 'Yes' : null),
        InfoLine('Quotation', inv.quotationNo),
      ]),
      if (inv.lrs.isNotEmpty)
        LrCard(
          title: 'LRs billed',
          icon: Icons.description_outlined,
          trailing: inv.proforma
              ? null
              : TextButton.icon(
                  onPressed: _busy ? null : _freightBill,
                  icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                  label: Text('Freight bill'.tr),
                ),
          children: [
          for (final lr in inv.lrs)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(children: [
                Expanded(child: Text('${lr.lrNo ?? '-'} · ${formatDay(lr.lrDate)} · ${[lr.fromCity, lr.toCity].whereType<String>().join(' → ')}')),
                Text(formatInr(lr.freightTotal)),
              ]),
            ),
        ]),
      LrCard(title: 'Charges', icon: Icons.receipt_long_outlined, children: [
        for (final l in inv.lines)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(l.description, style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text(
                    [
                      if ((l.sacCode ?? '').isNotEmpty) 'SAC ${l.sacCode}',
                      if (l.gstApplicable && !inv.isBillOfSupply) 'GST ${numText(l.gstRate)}%',
                      if (l.reverseCharge) 'RCM',
                    ].join(' · '),
                    style: const TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant),
                  ),
                ]),
              ),
              Text(formatInr(l.amount)),
            ]),
          ),
        const SizedBox(height: 6),
        ...invoiceTotals(inv),
      ]),
      if (inv.payments.isNotEmpty)
        LrCard(title: 'Payments', icon: Icons.payments_outlined, children: [
          for (final pay in inv.payments)
            InkWell(
              onTap: pay.uuid == null
                  ? null
                  : () async {
                      await Get.to(() => ReceiptDetailScreen(uuid: pay.uuid!));
                      _load();
                    },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(children: [
                  Expanded(
                    child: Text('${pay.receiptNo ?? '-'} · ${formatDay(pay.receiptDate)} · ${pay.modeLabel ?? pay.mode ?? ''}'),
                  ),
                  if (pay.status != null && pay.status != ReceiptStatus.received) ...[
                    OptionStatusBadge(OptionLists.receiptStatus, pay.status!),
                    const SizedBox(width: 6),
                  ],
                  Text(formatInr(pay.amount), style: const TextStyle(fontWeight: FontWeight.w700)),
                  const Icon(Icons.chevron_right, size: 18),
                ]),
              ),
            ),
        ]),
      if ((inv.terms ?? '').isNotEmpty) LrCard(title: 'Terms', icon: Icons.gavel_outlined, children: [Text(inv.terms!)]),
      if ((inv.notes ?? '').isNotEmpty) LrCard(title: 'Note', icon: Icons.notes_outlined, children: [Text(inv.notes!)]),
      if (inv.uuid != null)
        LinkedDocumentsCard(type: inv.proforma ? DocType.proforma : DocType.invoice, uuid: inv.uuid!, refreshKey: inv),
    ];
  }

  /// "Not a tax invoice" note on a proforma, with the tax invoice it was turned into.
  Widget _proformaNote(InvoiceModel inv) {
    const color = Color(0xFF7C3AED);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Proforma invoice: not a tax invoice. Convert it to a tax invoice when you bill.'.tr,
            style: const TextStyle(color: color, fontWeight: FontWeight.w600)),
        if (inv.convertedInvoiceUuid != null) ...[
          const SizedBox(height: 8),
          InkWell(
            onTap: () => _openInvoice(inv.convertedInvoiceUuid!),
            child: Row(children: [
              Expanded(
                child: Text('Tax invoice: @no'.trParams({'no': inv.convertedInvoiceNo ?? 'Draft'.tr}),
                    style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
              const Icon(Icons.chevron_right, size: 18),
            ]),
          ),
        ],
      ]),
    );
  }

  Widget _balanceCard(InvoiceModel inv) {
    final paid = inv.status == InvoiceStatus.paid;
    final color = paid ? const Color(0xFF16A34A) : (inv.isOverdue ? const Color(0xFFDC2626) : AppColors.primary);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(paid ? 'Fully paid' : 'Balance due', style: TextStyle(color: color, fontWeight: FontWeight.w600)),
            Text(formatInr(paid ? inv.grandTotal : inv.balanceDue),
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: color)),
          ]),
        ),
        if (!paid)
          Text(
            inv.isOverdue ? '${inv.overdueDays} days overdue' : 'Due ${formatDay(inv.dueDate)}',
            style: TextStyle(color: color, fontWeight: FontWeight.w600),
          ),
      ]),
    );
  }

  Widget _actions(InvoiceModel inv) {
    if (inv.isDraft) {
      return actionBar(
        busy: _busy,
        buttons: [
          ('Edit', Icons.edit_outlined, _edit, false),
          ('Issue', Icons.check_circle_outline, _issue, true),
        ],
        more: const [PopupMenuItem(value: 'delete', child: Text('Delete draft'))],
        onMore: (_) => _delete(),
      );
    }
    if (inv.canConvert) {
      return actionBar(
        busy: _busy,
        buttons: [
          ('Share', Icons.share_outlined, _share, false),
          ('Convert'.tr, Icons.transform, _convert, true),
        ],
        more: [if (inv.canCancel) PopupMenuItem(value: 'cancel', child: Text('Cancel proforma'.tr))],
        onMore: (_) => _cancel(),
      );
    }
    if (inv.isOpen) {
      return actionBar(
        busy: _busy,
        buttons: [
          ('Share', Icons.share_outlined, _share, false),
          ('Record payment', Icons.payments_outlined, _recordPayment, true),
        ],
        more: [if (inv.canCancel) const PopupMenuItem(value: 'cancel', child: Text('Cancel invoice'))],
        onMore: (_) => _cancel(),
      );
    }
    return actionBar(busy: _busy, buttons: [('Share', Icons.share_outlined, _share, true)]);
  }
}

/// Asks why the invoice is cancelled; OTHER (meta needsNote) needs a note.
class _CancelDialog extends StatefulWidget {
  final List<OptionItem> reasons;
  const _CancelDialog({required this.reasons});

  @override
  State<_CancelDialog> createState() => _CancelDialogState();
}

class _CancelDialogState extends State<_CancelDialog> {
  final _note = TextEditingController();
  String? _reason;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  bool get _needsNote => widget.reasons.any((r) => r.code == _reason && r.metaBool('needsNote'));

  @override
  Widget build(BuildContext context) {
    final ready = _reason != null && (!_needsNote || _note.text.trim().isNotEmpty);
    return AlertDialog(
      title: const Text('Cancel invoice'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('The number stays used and the PDF shows CANCELLED. Use this only for a mistake on the same day.'),
          const SizedBox(height: 8),
          for (final r in widget.reasons)
            RadioListTile<String>(
              dense: true,
              contentPadding: EdgeInsets.zero,
              value: r.code,
              groupValue: _reason,
              title: Text(r.label),
              onChanged: (v) => setState(() => _reason = v),
            ),
          TextField(
            controller: _note,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(labelText: _needsNote ? 'Note (required)' : 'Note (optional)'),
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Keep')),
        TextButton(
          onPressed: ready
              ? () => Navigator.of(context).pop((_reason!, _note.text.trim().isEmpty ? null : _note.text.trim()))
              : null,
          child: const Text('Cancel invoice'),
        ),
      ],
    );
  }
}
