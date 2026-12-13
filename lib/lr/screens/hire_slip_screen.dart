import 'package:cargo_setu/invoice/widgets/invoice_widgets.dart' show PdfAction, showPdfSheet;
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/util/dispose_later.dart';
import 'package:cargo_setu/widgets/app_dropdown.dart';
import 'package:cargo_setu/widgets/app_form.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../models/challan_sheets_model.dart';
import '../services/lr_api.dart';
import '../widgets/lr_widgets.dart';

/// Broker / lorry hire slip of a hired-truck challan: hire, advance, deductions (TDS, commission,
/// shortage...), payments made and the balance. Paying the balance settles the hire.
class HireSlipScreen extends StatefulWidget {
  final String challanUuid;
  const HireSlipScreen({super.key, required this.challanUuid});

  @override
  State<HireSlipScreen> createState() => _HireSlipScreenState();
}

class _HireSlipScreenState extends State<HireSlipScreen> {
  final _api = LrApi();
  final _opt = OptionController.to;
  HireSlip? _s;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _opt.load([OptionLists.hireDeduction, OptionLists.paymentMode]).then((_) {
      if (mounted) setState(() {});
    });
    _load();
  }

  Future<void> _load() async {
    try {
      final s = await _api.hireSlip(widget.challanUuid);
      if (mounted) setState(() => _s = s);
    } catch (e) {
      if (mounted) setState(() => _error = LrApi.messageOf(e));
    }
  }

  Future<void> _run(Future<HireSlip> Function() action, {String? done}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final s = await action();
      if (mounted) setState(() => _s = s);
      if (done != null) AppSnackbar.success(done);
    } catch (e) {
      AppSnackbar.error(LrApi.messageOf(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveDeductions(List<HireDeduction> list) =>
      _run(() => _api.saveDeductions(widget.challanUuid, list), done: 'Deductions saved'.tr);

  Future<void> _addDeduction() async {
    final d = await showModalBottomSheet<HireDeduction>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (_) => const _DeductionSheet(),
    );
    if (d == null) return;
    await _saveDeductions([..._s!.deductions, d]);
  }

  Future<void> _removeDeduction(int index) async {
    final list = [..._s!.deductions]..removeAt(index);
    await _saveDeductions(list);
  }

  Future<void> _pay() async {
    final s = _s!;
    final r = await showModalBottomSheet<_PayResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (_) => _PaySheet(balance: s.balancePayable),
    );
    if (r == null) return;
    await _run(
      () => _api.settleHire(widget.challanUuid,
          amount: r.amount, paymentMode: r.mode, referenceNo: r.reference, note: r.note),
      done: 'Payment recorded'.tr,
    );
  }

  Future<void> _pdf() async {
    final s = _s;
    if (s == null || _busy) return;
    final picked = await showPdfSheet(context, title: 'Hire slip PDF'.tr);
    if (picked == null) return;
    setState(() => _busy = true);
    try {
      final bytes = await _api.hireSlipPdf(widget.challanUuid);
      final name = 'Hire_slip_${safeFileName(s.challanNo ?? 'challan')}.pdf';
      switch (picked.$1) {
        case PdfAction.preview:
          await openPdfBytes(bytes, name);
        case PdfAction.download:
          await downloadPdfBytes(bytes, name);
        case PdfAction.whatsapp:
          await sharePdfOnWhatsApp(bytes, name,
              phone: s.payeePhone,
              text: 'Hire slip for challan @no (@vehicle). Balance payable @amount'.trParams({
                'no': s.challanNo ?? '-',
                'vehicle': s.vehicleNo ?? '-',
                'amount': formatInr(s.balancePayable),
              }));
      }
    } catch (e) {
      AppSnackbar.error(LrApi.messageOf(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    final canPay = s != null && !s.settled && s.balancePayable > 0;
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.primary),
        title: Text('Hire slip'.tr, style: const TextStyle(color: AppColors.primary, fontSize: 18, fontWeight: FontWeight.w700)),
        actions: [
          if (s != null)
            IconButton(tooltip: 'PDF'.tr, onPressed: _busy ? null : _pdf, icon: const Icon(Icons.picture_as_pdf_outlined)),
        ],
      ),
      bottomNavigationBar: !canPay
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: AppColors.primary, minimumSize: const Size.fromHeight(50)),
                  onPressed: _busy ? null : _pay,
                  icon: const Icon(Icons.currency_rupee),
                  label: Text('Pay @amount'.trParams({'amount': formatInr(s.balancePayable)})),
                ),
              ),
            ),
      body: s == null
          ? Center(
              child: _error == null
                  ? const CircularProgressIndicator()
                  : Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(_error!, textAlign: TextAlign.center),
                      TextButton(onPressed: _load, child: Text('Try again'.tr)),
                    ]),
            )
          : RefreshIndicator(onRefresh: _load, child: _body(s)),
    );
  }

  Widget _body(HireSlip s) {
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
      LrCard(
        title: '${'Challan'.tr} ${s.challanNo ?? ''}',
        icon: Icons.local_shipping_outlined,
        trailing: s.settled ? _badge('Settled'.tr, const Color(0xFF16A34A)) : null,
        children: [
          InfoLine('Vehicle'.tr, s.vehicleNo, bold: true),
          InfoLine('Owner'.tr, [s.ownerName, s.ownerPhone].whereType<String>().join(' · ')),
          InfoLine('Broker'.tr, [s.brokerName, s.brokerPhone].whereType<String>().join(' · ')),
          InfoLine('LRs'.tr, '${s.lrCount}'),
          if (s.settledAt != null) InfoLine('Settled on'.tr, formatDay(s.settledAt)),
        ],
      ),
      LrCard(title: 'Hire account'.tr, icon: Icons.account_balance_wallet_outlined, children: [
        _amountLine('Lorry hire'.tr, s.hireAmount),
        _amountLine('Less advance'.tr, -s.advanceAmount),
        _amountLine('Less deductions'.tr, -s.totalDeductions),
        _amountLine('Less paid'.tr, -s.totalPaid),
        const Divider(height: 16),
        _amountLine('Balance payable'.tr, s.balancePayable, bold: true),
      ]),
      LrCard(
        title: 'Deductions'.tr,
        icon: Icons.remove_circle_outline,
        trailing: s.settled
            ? null
            : TextButton.icon(
                onPressed: _busy ? null : _addDeduction,
                icon: const Icon(Icons.add, size: 18),
                label: Text('Add'.tr),
              ),
        children: [
          if (s.deductions.isEmpty)
            Text('No deductions. Add TDS, commission, shortage or damage here.'.tr,
                style: const TextStyle(color: AppColors.onSurfaceVariant, fontSize: 12.5)),
          for (var i = 0; i < s.deductions.length; i++) _deductionRow(s, i),
        ],
      ),
      LrCard(title: 'Payments'.tr, icon: Icons.payments_outlined, children: [
        if (s.payments.isEmpty)
          Text('No payments yet.'.tr, style: const TextStyle(color: AppColors.onSurfaceVariant, fontSize: 12.5)),
        for (final p in s.payments)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p.voucherNo ?? '-', style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(
                    [if (p.date != null) formatDay(p.date), p.modeLabel, p.referenceNo].whereType<String>().join(' · '),
                    style: const TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant),
                  ),
                ]),
              ),
              Text(formatInr(p.amount), style: const TextStyle(fontWeight: FontWeight.w700)),
            ]),
          ),
      ]),
      if ((s.settlementNote ?? '').isNotEmpty)
        LrCard(title: 'Note'.tr, icon: Icons.notes_outlined, children: [Text(s.settlementNote!)]),
    ]);
  }

  Widget _deductionRow(HireSlip s, int i) {
    final d = s.deductions[i];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(d.typeLabel ?? _opt.labelOf(OptionLists.hireDeduction, d.type), style: const TextStyle(fontWeight: FontWeight.w600)),
            if ((d.note ?? '').isNotEmpty)
              Text(d.note!, style: const TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant)),
          ]),
        ),
        Text(formatInr(d.amount), style: const TextStyle(fontWeight: FontWeight.w700)),
        if (!s.settled)
          IconButton(
            tooltip: 'Remove'.tr,
            visualDensity: VisualDensity.compact,
            onPressed: _busy ? null : () => _removeDeduction(i),
            icon: const Icon(Icons.close, size: 18),
          ),
      ]),
    );
  }

  Widget _amountLine(String label, double amount, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(child: Text(label, style: TextStyle(fontSize: 13, fontWeight: bold ? FontWeight.w800 : FontWeight.w500))),
          Text(
            amount < 0 ? '− ${formatInr(-amount)}' : formatInr(amount),
            style: TextStyle(fontSize: bold ? 15 : 13, fontWeight: bold ? FontWeight.w800 : FontWeight.w600),
          ),
        ]),
      );

  Widget _badge(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
        child: Text(text, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700)),
      );
}

/// Pick a HIRE_DEDUCTION head, the amount and (when the head asks for it) a note.
class _DeductionSheet extends StatefulWidget {
  const _DeductionSheet();

  @override
  State<_DeductionSheet> createState() => _DeductionSheetState();
}

class _DeductionSheetState extends State<_DeductionSheet> {
  final _opt = OptionController.to;
  final _amount = TextEditingController();
  final _note = TextEditingController();
  String? _type;

  @override
  void initState() {
    super.initState();
    _type = _opt.defaultCode(OptionLists.hireDeduction);
  }

  @override
  void dispose() {
    disposeLater(() {
      _amount.dispose();
      _note.dispose();
    });
    super.dispose();
  }

  bool get _needsNote => _opt.find(OptionLists.hireDeduction, _type ?? '')?.metaBool('needsNote') ?? false;

  void _done() {
    final amount = double.tryParse(_amount.text.trim()) ?? 0;
    if (_type == null) return AppSnackbar.error('Pick a deduction'.tr);
    if (amount <= 0) return AppSnackbar.error('Enter the amount'.tr);
    if (_needsNote && _note.text.trim().isEmpty) return AppSnackbar.error('Add a note for this deduction'.tr);
    Navigator.of(context).pop(HireDeduction(
      type: _type!,
      typeLabel: _opt.labelOf(OptionLists.hireDeduction, _type),
      amount: amount,
      note: _note.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final types = _opt.list(OptionLists.hireDeduction);
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 16),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Add deduction'.tr, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.primary)),
        const SizedBox(height: 12),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final t in types)
            ChoiceChip(label: Text(t.label), selected: _type == t.code, onSelected: (_) => setState(() => _type = t.code)),
        ]),
        const SizedBox(height: 12),
        AppTextField(label: 'Amount (₹)'.tr, controller: _amount, required: true, decimal: true),
        const SizedBox(height: 12),
        AppTextField(
          label: _needsNote ? 'Note (required)'.tr : 'Note'.tr,
          controller: _note,
          required: _needsNote,
          optional: !_needsNote,
        ),
        const SizedBox(height: 16),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.primary, minimumSize: const Size.fromHeight(48)),
          onPressed: _done,
          child: Text('Add'.tr),
        ),
      ]),
    );
  }
}

class _PayResult {
  final double amount;
  final String mode;
  final String? reference;
  final String? note;
  _PayResult(this.amount, this.mode, this.reference, this.note);
}

/// Pay the owner / broker: amount (defaults to the whole balance), mode, reference.
class _PaySheet extends StatefulWidget {
  final double balance;
  const _PaySheet({required this.balance});

  @override
  State<_PaySheet> createState() => _PaySheetState();
}

class _PaySheetState extends State<_PaySheet> {
  final _opt = OptionController.to;
  late final _amount = TextEditingController(text: widget.balance.toStringAsFixed(2));
  final _reference = TextEditingController();
  final _note = TextEditingController();
  String? _mode;

  @override
  void initState() {
    super.initState();
    _mode = _opt.defaultCode(OptionLists.paymentMode);
  }

  @override
  void dispose() {
    disposeLater(() {
      _amount.dispose();
      _reference.dispose();
      _note.dispose();
    });
    super.dispose();
  }

  bool get _needsReference => _opt.find(OptionLists.paymentMode, _mode ?? '')?.metaBool('needsReference') ?? false;

  void _done() {
    final amount = double.tryParse(_amount.text.trim()) ?? 0;
    if (amount <= 0) return AppSnackbar.error('Enter the amount'.tr);
    if (amount > widget.balance + 0.001) {
      return AppSnackbar.error('Amount is more than the balance @amount'.trParams({'amount': formatInr(widget.balance)}));
    }
    if (_mode == null) return AppSnackbar.error('Pick the payment mode'.tr);
    if (_needsReference && _reference.text.trim().isEmpty) return AppSnackbar.error('Enter the reference / UTR no.'.tr);
    Navigator.of(context).pop(_PayResult(amount, _mode!, _reference.text.trim().isEmpty ? null : _reference.text.trim(),
        _note.text.trim().isEmpty ? null : _note.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    final modes = [for (final o in _opt.list(OptionLists.paymentMode)) AppDropdownItem(value: o.code, label: o.label)];
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 16),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Pay hire'.tr, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.primary)),
        const SizedBox(height: 4),
        Text('Paying the whole balance settles the hire.'.tr,
            style: const TextStyle(fontSize: 12.5, color: AppColors.onSurfaceVariant)),
        const SizedBox(height: 12),
        AppTextField(label: 'Amount (₹)'.tr, controller: _amount, required: true, decimal: true),
        const SizedBox(height: 12),
        AppDropdown<String>(
          label: 'Payment mode'.tr,
          items: modes,
          value: _mode,
          required: true,
          onChanged: (v) => setState(() => _mode = v),
        ),
        if (_needsReference) ...[
          const SizedBox(height: 12),
          AppTextField(label: 'Reference / UTR no.'.tr, controller: _reference, required: true),
        ],
        const SizedBox(height: 12),
        AppTextField(label: 'Note'.tr, controller: _note, optional: true),
        const SizedBox(height: 16),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.primary, minimumSize: const Size.fromHeight(48)),
          onPressed: _done,
          child: Text('Record payment'.tr),
        ),
      ]),
    );
  }
}
