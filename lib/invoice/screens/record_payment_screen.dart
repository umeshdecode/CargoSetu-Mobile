import 'package:cargo_setu/customer/widgets/customer_form_fields.dart' show OptionDropdown;
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/quotation/widgets/customer_picker_sheet.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/util/close_screen.dart';
import 'package:cargo_setu/widgets/app_form.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../models/invoice_model.dart';
import '../services/invoice_api.dart';
import '../widgets/invoice_widgets.dart';
import 'receipt_detail_screen.dart';

/// Records money received from a customer and gives a money receipt. The money settles the
/// customer's open invoices (oldest first, or as the user splits it); what is left stays as an
/// advance for the next invoice. Returns the saved [PaymentModel].
class RecordPaymentScreen extends StatefulWidget {
  final int? customerId;

  /// The invoice the user came from: it gets the money first.
  final InvoiceModel? invoice;
  /// For tests; defaults to the real API.
  final InvoiceApi? api;

  const RecordPaymentScreen({super.key, this.api, this.customerId, this.invoice});

  @override
  State<RecordPaymentScreen> createState() => _RecordPaymentScreenState();
}

class _RecordPaymentScreenState extends State<RecordPaymentScreen> {
  late final InvoiceApi _api = widget.api ?? InvoiceApi();
  late final PaymentModel _p = PaymentModel(
    customerId: widget.customerId ?? widget.invoice?.customerId,
    receiptDate: DateTime.now(),
    amount: widget.invoice?.balanceDue ?? 0,
    autoAllocate: widget.invoice == null,
  );
  String? _partyName;
  List<InvoiceModel> _open = [];
  final Map<String, double> _split = {};
  bool _loading = false;
  bool _saving = false;

  OptionController get _opt => OptionController.to;

  @override
  void initState() {
    super.initState();
    _partyName = widget.invoice?.billTo.name;
    _opt.load(OptionLists.invoice).then((_) {
      if (!mounted) return;
      setState(() => _p.mode ??= _opt.defaultCode(OptionLists.paymentMode));
    });
    if (widget.invoice?.uuid != null) _split[widget.invoice!.uuid!] = widget.invoice!.balanceDue;
    _loadOpen();
  }

  Future<void> _loadOpen() async {
    if (_p.customerId == null) {
      if (widget.invoice != null) setState(() => _open = [widget.invoice!]);
      return;
    }
    setState(() => _loading = true);
    try {
      final page = await _api.list(status: '${InvoiceStatus.issued},${InvoiceStatus.partlyPaid}', customerId: _p.customerId, size: 100);
      if (!mounted) return;
      // Oldest first, like the server's automatic split.
      final rows = page.items.reversed.toList()
        ..sort((a, b) => (a.invoiceDate ?? DateTime(2000)).compareTo(b.invoiceDate ?? DateTime(2000)));
      setState(() {
        _open = rows;
        if (rows.isNotEmpty) _partyName ??= rows.first.billTo.name;
      });
    } catch (e) {
      AppSnackbar.error(InvoiceApi.messageOf(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickCustomer() async {
    final c = await CustomerPickerSheet.show(context);
    if (c == null || c.customerId == null) return;
    setState(() {
      _p.customerId = c.customerId;
      _partyName = c.fullName;
      _split.clear();
    });
    _loadOpen();
  }

  OptionItem? get _mode => _opt.find(OptionLists.paymentMode, _p.mode);
  double get _settles => _p.amount + _p.tdsAmount;
  double get _allocated => _p.autoAllocate
      ? _open.fold<double>(0, (s, i) => s + i.balanceDue).clamp(0, _settles).toDouble()
      : _split.values.fold<double>(0, (s, v) => s + v);
  double get _left => (_settles - _allocated).clamp(0, double.infinity).toDouble();

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    final mode = _mode;
    if (_p.customerId == null && widget.invoice == null) {
      AppSnackbar.error('Pick the customer who paid.'.tr);
      return;
    }
    if (_p.amount <= 0 && _p.tdsAmount <= 0) {
      AppSnackbar.error('Enter the amount received.'.tr);
      return;
    }
    if (mode?.metaBool('needsReference') == true && (_p.referenceNo ?? '').trim().isEmpty) {
      AppSnackbar.error('Enter the @metaString.'.trParams({'metaString': '${mode?.metaString('referenceLabel') ?? 'reference number'}'}));
      return;
    }
    if (mode?.metaBool('needsChequeDate') == true && _p.chequeDate == null) {
      AppSnackbar.error('Enter the cheque date.'.tr);
      return;
    }
    if (!_p.autoAllocate && _allocated > _settles + 0.001) {
      AppSnackbar.error('The split adds up to more than was received.'.tr);
      return;
    }
    _p.allocations = [
      for (final e in _split.entries)
        if (e.value > 0) PaymentAllocation(invoiceUuid: e.key, amount: e.value),
    ];
    setState(() => _saving = true);
    try {
      final saved = await _api.record(_p);
      AppSnackbar.success('Receipt @receiptNo saved'.trParams({'receiptNo': '${saved.receiptNo ?? ''}'}));
      closeScreen(saved);
      if (saved.uuid != null) Get.to(() => ReceiptDetailScreen(uuid: saved.uuid!));
    } catch (e) {
      AppSnackbar.error(InvoiceApi.messageOf(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mode = _mode;
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.primary),
        title: Text('Record payment'.tr, style: TextStyle(color: AppColors.primary, fontSize: 18, fontWeight: FontWeight.w700)),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary, minimumSize: const Size.fromHeight(48)),
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.check),
            label: Text('Save receipt · @formatInr'.trParams({'formatInr': '${formatInr(_p.amount)}'})),
          ),
        ),
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
        AppFormSection(
          icon: Icons.person_outline,
          title: 'Received from'.tr,
          subtitle: _partyName ?? 'Pick the customer'.tr,
          trailing: widget.invoice == null ? TextButton(onPressed: _pickCustomer, child: Text(_p.customerId == null ? 'Pick'.tr : 'Change'.tr)) : null,
          children: [
            Row(children: [
              Expanded(
                child: DateBox(
                  label: 'Date received'.tr,
                  value: _p.receiptDate,
                  last: DateTime.now(),
                  onPicked: (d) => setState(() => _p.receiptDate = d),
                ),
              ),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: BoundField(
                  label: 'Amount received (₹)'.tr,
                  initial: numText(_p.amount),
                  number: true,
                  onChanged: (s) => setState(() => _p.amount = double.tryParse(s) ?? 0),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 120,
                child: BoundField(
                  label: 'TDS deducted (₹)'.tr,
                  initial: numText(_p.tdsAmount),
                  number: true,
                  onChanged: (s) => setState(() => _p.tdsAmount = double.tryParse(s) ?? 0),
                ),
              ),
            ]),
            const SizedBox(height: 10),
            OptionDropdown(
              label: 'Mode'.tr,
              options: _opt.list(OptionLists.paymentMode),
              value: _p.mode,
              clearable: false,
              onChanged: (v) => setState(() => _p.mode = v),
            ),
            if (mode?.metaString('referenceLabel') != null || mode?.metaBool('needsReference') == true) ...[
              const SizedBox(height: 10),
              BoundField(
                key: ValueKey('ref-${_p.mode}'),
                label: mode?.metaString('referenceLabel') ?? 'Reference'.tr,
                initial: _p.referenceNo ?? '',
                onChanged: (s) => _p.referenceNo = s.trim().isEmpty ? null : s.trim(),
              ),
            ],
            if (mode?.metaBool('needsChequeDate') == true) ...[
              const SizedBox(height: 10),
              DateBox(label: 'Cheque date'.tr, value: _p.chequeDate, onPicked: (d) => setState(() => _p.chequeDate = d)),
            ],
            if (mode?.metaBool('needsBank') == true) ...[
              const SizedBox(height: 10),
              BoundField(label: 'Bank'.tr, initial: _p.bankName ?? '', onChanged: (s) => _p.bankName = s.trim().isEmpty ? null : s.trim()),
            ],
            const SizedBox(height: 10),
            BoundField(label: 'Note (optional)'.tr, initial: _p.notes ?? '', onChanged: (s) => _p.notes = s.trim().isEmpty ? null : s),
          ],
        ),
        const SizedBox(height: 12),
        _allocationCard(),
      ]),
    );
  }

  Widget _allocationCard() {
    return AppFormSection(
      icon: Icons.call_split,
      title: 'Against invoices'.tr,
      subtitle: _open.isEmpty ? 'No open invoices: the whole amount is kept as an advance'.tr : '@length open invoice(s)'.trParams({'length': '${_open.length}'}),
      children: [
        if (_loading) const LinearProgressIndicator(),
        if (_open.isNotEmpty)
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Settle the oldest invoices first'.tr, style: TextStyle(fontWeight: FontWeight.w600)),
                Text('Turn off to split the amount yourself'.tr,
                    style: TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant)),
              ]),
            ),
            Switch(value: _p.autoAllocate, onChanged: (v) => setState(() => _p.autoAllocate = v)),
          ]),
        for (final inv in _open)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(inv.displayNo, style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text('@formatDay · due @formatInr'.trParams({'formatDay': '${formatDay(inv.invoiceDate)}', 'formatInr': '${formatInr(inv.balanceDue)}'}),
                      style: TextStyle(fontSize: 12, color: inv.isOverdue ? const Color(0xFFDC2626) : AppColors.onSurfaceVariant)),
                ]),
              ),
              if (!_p.autoAllocate)
                SizedBox(
                  width: 120,
                  child: BoundField(
                    key: ValueKey('split-${inv.uuid}'),
                    label: 'Amount'.tr,
                    initial: numText(_split[inv.uuid] ?? 0),
                    number: true,
                    onChanged: (s) => setState(() => _split[inv.uuid!] = double.tryParse(s) ?? 0),
                  ),
                ),
            ]),
          ),
        const Divider(),
        TotalRow('Settles (amount + TDS)'.tr, formatInr(_settles)),
        TotalRow('Against invoices'.tr, formatInr(_allocated)),
        TotalRow('Kept as advance'.tr, formatInr(_left), bold: _left > 0),
      ],
    );
  }
}
