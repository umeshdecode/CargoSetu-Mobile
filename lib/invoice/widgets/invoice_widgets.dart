import 'package:cargo_setu/lr/widgets/lr_widgets.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/invoice_model.dart';
import 'package:get/get.dart' show Trans;

export 'package:cargo_setu/lr/widgets/lr_widgets.dart'
    show
        OptionStatusBadge,
        LrCard,
        InfoLine,
        formatInr,
        formatDay,
        numText,
        statusColor,
        openPdfBytes,
        downloadPdfBytes,
        sharePdfOnWhatsApp,
        safeFileName;

/// One invoice in a list: number, status, party, dates, total and what is still due.
class InvoiceTile extends StatelessWidget {
  final InvoiceModel invoice;
  final VoidCallback? onTap;
  const InvoiceTile({super.key, required this.invoice, this.onTap});

  @override
  Widget build(BuildContext context) {
    final inv = invoice;
    final overdue = inv.isOverdue;
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Text(inv.displayNo,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppColors.primary)),
              ),
              if (overdue) ...[
                const OptionStatusBadge(OptionLists.paymentStatus, InvoiceStatus.overdue),
                const SizedBox(width: 6),
              ],
              OptionStatusBadge(OptionLists.invoiceStatus, inv.status),
            ]),
            const SizedBox(height: 6),
            Text(inv.billTo.name ?? '-',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text(
              [
                formatDay(inv.invoiceDate),
                if (inv.dueDate != null && inv.isOpen) 'due ${formatDay(inv.dueDate)}',
                if (inv.route.isNotEmpty) inv.route,
              ].join(' · '),
              style: TextStyle(color: overdue ? const Color(0xFFDC2626) : AppColors.onSurfaceVariant, fontSize: 12.5),
            ),
            const SizedBox(height: 6),
            Row(children: [
              Text(formatInr(inv.grandTotal), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              const Spacer(),
              if (inv.isOpen)
                Text('Due @formatInr'.trParams({'formatInr': '${formatInr(inv.balanceDue)}'}),
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: overdue ? const Color(0xFFDC2626) : AppColors.secondary)),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// One money receipt in a list.
class ReceiptTile extends StatelessWidget {
  final PaymentModel payment;
  final VoidCallback? onTap;
  const ReceiptTile({super.key, required this.payment, this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = payment;
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Text(p.receiptNo ?? '-',
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppColors.primary)),
              ),
              OptionStatusBadge(OptionLists.receiptStatus, p.status),
            ]),
            const SizedBox(height: 6),
            Text(p.partyName ?? '-', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Row(children: [
              Expanded(
                child: Text(
                  [formatDay(p.receiptDate), p.modeLabel ?? p.mode ?? '', if (p.referenceNo != null) p.referenceNo!]
                      .where((e) => e.isNotEmpty)
                      .join(' · '),
                  style: const TextStyle(color: AppColors.onSurfaceVariant, fontSize: 12.5),
                ),
              ),
              Text(formatInr(p.amount), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// Small label / value row for totals.
class TotalRow extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;
  final Color? color;
  const TotalRow(this.label, this.value, {super.key, this.bold = false, this.color});

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: bold ? 15 : 13,
      fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
      color: color ?? (bold ? AppColors.primary : AppColors.onSurfaceVariant),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(children: [Expanded(child: Text(label, style: style)), Text(value, style: style)]),
    );
  }
}

/// The totals block of an invoice (editor and detail).
List<Widget> invoiceTotals(InvoiceModel inv, {bool showPaid = true}) => [
      TotalRow('Subtotal'.tr, formatInr(inv.subtotal)),
      if (inv.discountAmount > 0) TotalRow('Discount'.tr, '- ${formatInr(inv.discountAmount)}'),
      if (inv.discountAmount > 0) TotalRow('Taxable value'.tr, formatInr(inv.taxableTotal)),
      if (inv.cgst > 0) TotalRow('CGST', formatInr(inv.cgst)),
      if (inv.sgst > 0) TotalRow('SGST', formatInr(inv.sgst)),
      if (inv.igst > 0) TotalRow('IGST', formatInr(inv.igst)),
      if (inv.rcmTax > 0) TotalRow('GST under reverse charge (paid by customer)'.tr, formatInr(inv.rcmTax)),
      if (inv.roundOff != 0) TotalRow('Round off'.tr, formatInr(inv.roundOff)),
      const Divider(),
      TotalRow('Total'.tr, formatInr(inv.grandTotal), bold: true),
      if (showPaid && (inv.amountReceived > 0 || inv.amountCredited > 0)) ...[
        TotalRow('Received'.tr, '- ${formatInr(inv.amountReceived + inv.amountCredited)}', color: const Color(0xFF16A34A)),
        TotalRow('Balance due'.tr, formatInr(inv.balanceDue), bold: true, color: const Color(0xFFDC2626)),
      ],
    ];

/// A yes / no dialog. Returns true for [okLabel].
Future<bool> confirmDialog(BuildContext context, String title, String message, {String okLabel = 'OK'}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text('Cancel'.tr)),
        TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(okLabel)),
      ],
    ),
  );
  return ok == true;
}

/// A bottom row of action buttons; the first [primary] one is filled.
Widget actionBar({required List<(String, IconData, VoidCallback, bool)> buttons, List<PopupMenuEntry<String>> more = const [],
    ValueChanged<String>? onMore, bool busy = false}) {
  return SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: Row(children: [
        for (final (label, icon, onTap, primary) in buttons)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: primary
                  ? FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: AppColors.primary, minimumSize: const Size.fromHeight(46)),
                      onPressed: busy ? null : onTap,
                      icon: Icon(icon, size: 18),
                      label: Text(label.tr, overflow: TextOverflow.ellipsis),
                    )
                  : OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
                      onPressed: busy ? null : onTap,
                      icon: Icon(icon, size: 18),
                      label: Text(label.tr, overflow: TextOverflow.ellipsis),
                    ),
            ),
          ),
        if (more.isNotEmpty)
          PopupMenuButton<String>(icon: const Icon(Icons.more_vert), itemBuilder: (_) => more, onSelected: onMore),
      ]),
    ),
  );
}

enum PdfAction { preview, download, whatsapp }

/// The PDF sheet: optional copies to pick ([copies] from an option list), then Preview,
/// Download or WhatsApp. Returns null when closed.
Future<(PdfAction, Set<String>)?> showPdfSheet(BuildContext context, {required String title, List<OptionItem> copies = const []}) {
  final selected = {for (final c in copies) if (c.isDefault) c.code};
  if (copies.isNotEmpty && selected.isEmpty) selected.add(copies.first.code);
  return showModalBottomSheet<(PdfAction, Set<String>)>(
    context: context,
    backgroundColor: Colors.white,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (ctx) => StatefulBuilder(builder: (ctx, setLocal) {
      Widget action(PdfAction a, String label, IconData icon, {bool primary = false}) {
        final onPressed = copies.isNotEmpty && selected.isEmpty ? null : () => Navigator.of(ctx).pop((a, selected));
        final style = ButtonStyle(minimumSize: WidgetStateProperty.all(const Size.fromHeight(46)));
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: primary
                ? FilledButton.icon(
                    style: style.copyWith(
                        backgroundColor: WidgetStateProperty.resolveWith(
                            (s) => s.contains(WidgetState.disabled) ? null : const Color(0xFF16A34A))),
                    onPressed: onPressed,
                    icon: Icon(icon, size: 18),
                    label: Text(label),
                  )
                : OutlinedButton.icon(style: style, onPressed: onPressed, icon: Icon(icon, size: 18), label: Text(label)),
          ),
        );
      }

      return SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          ),
          if (copies.isNotEmpty) ...[
            Text('Copies to include'.tr, style: TextStyle(color: AppColors.onSurfaceVariant)),
            for (final c in copies)
              CheckboxListTile(
                value: selected.contains(c.code),
                title: Text(c.label),
                onChanged: (v) => setLocal(() => v == true ? selected.add(c.code) : selected.remove(c.code)),
              ),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
            child: Row(children: [
              action(PdfAction.preview, 'Preview'.tr, Icons.visibility_outlined),
              action(PdfAction.download, 'Download'.tr, Icons.download_outlined),
              action(PdfAction.whatsapp, 'WhatsApp'.tr, Icons.send_outlined, primary: true),
            ]),
          ),
        ]),
      );
    }),
  );
}

/// A small text field that owns its controller and starts from [initial], so rebuilds of the
/// screen don't move the cursor. Number fields show an empty box (grey 0) instead of 0.
class BoundField extends StatefulWidget {
  final String label;
  final String initial;
  final ValueChanged<String> onChanged;
  final int maxLines;
  final bool number;
  final bool upperCase;
  final int? maxLength;
  final TextInputType? keyboardType;
  final String? hint;

  const BoundField({
    super.key,
    required this.label,
    required this.initial,
    required this.onChanged,
    this.maxLines = 1,
    this.number = false,
    this.upperCase = false,
    this.maxLength,
    this.keyboardType,
    this.hint,
  });

  @override
  State<BoundField> createState() => _BoundFieldState();
}

class _BoundFieldState extends State<BoundField> {
  bool get _zero => widget.number && (double.tryParse(widget.initial.trim()) ?? -1) == 0;
  late final TextEditingController _c = TextEditingController(text: _zero ? '' : widget.initial);
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocus);
  }

  void _onFocus() {
    if (!widget.number || !_focus.hasFocus) return;
    final t = _c.text.trim();
    if (t.isNotEmpty) _c.selection = TextSelection(baseOffset: 0, extentOffset: _c.text.length);
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocus);
    _focus.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(widget.label,
          style: const TextStyle(color: AppColors.onSurfaceVariant, fontSize: 12, fontWeight: FontWeight.w500),
          maxLines: 1,
          overflow: TextOverflow.ellipsis),
      const SizedBox(height: 4),
      TextField(
        controller: _c,
        focusNode: _focus,
        maxLines: widget.maxLines,
        onChanged: widget.onChanged,
        textCapitalization: widget.upperCase ? TextCapitalization.characters : TextCapitalization.sentences,
        keyboardType: widget.number ? const TextInputType.numberWithOptions(decimal: true) : widget.keyboardType,
        inputFormatters: [
          if (widget.number) FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
          if (widget.maxLength != null) LengthLimitingTextInputFormatter(widget.maxLength),
          if (widget.upperCase) _Upper(),
        ],
        style: const TextStyle(fontSize: 14),
        decoration: InputDecoration(
          isDense: true,
          hintText: widget.hint ?? (widget.number ? '0' : null),
          hintStyle: const TextStyle(color: AppColors.onSurfaceVariant),
          filled: true,
          fillColor: AppColors.surfaceContainerLow,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: AppColors.surfaceContainerHigh),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
          ),
        ),
      ),
    ]);
  }
}

class _Upper extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) =>
      newValue.copyWith(text: newValue.text.toUpperCase());
}

/// A tappable date box with a label.
class DateBox extends StatelessWidget {
  final String label;
  final DateTime? value;
  final ValueChanged<DateTime> onPicked;
  final DateTime? first;
  final DateTime? last;
  const DateBox({super.key, required this.label, required this.value, required this.onPicked, this.first, this.last});

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(color: AppColors.onSurfaceVariant, fontSize: 12, fontWeight: FontWeight.w500)),
      const SizedBox(height: 4),
      InkWell(
        onTap: () async {
          final now = DateTime.now();
          final picked = await showDatePicker(
            context: context,
            initialDate: value ?? now,
            firstDate: first ?? DateTime(now.year - 1),
            lastDate: last ?? DateTime(now.year + 1),
          );
          if (picked != null) onPicked(picked);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
          decoration: BoxDecoration(
            color: AppColors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.surfaceContainerHigh),
          ),
          child: Row(children: [
            const Icon(Icons.event, size: 16, color: AppColors.secondary),
            const SizedBox(width: 8),
            Text(formatDay(value), style: const TextStyle(fontSize: 14)),
          ]),
        ),
      ),
    ]);
  }
}
