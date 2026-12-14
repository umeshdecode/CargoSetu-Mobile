import 'dart:async';

import 'package:cargo_setu/customer/widgets/customer_form_fields.dart' show OptionDropdown;
import 'package:cargo_setu/lr/models/lr_model.dart' show LrParty;
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/quotation/models/quotation_model.dart' show ChargeHead;
import 'package:cargo_setu/quotation/services/quotation_api.dart';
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

/// Creates or edits a draft invoice. A new invoice starts from the server's prefill (LRs, an
/// accepted quotation, a shifting or a customer); totals and GST are always worked out by the
/// server, a moment after each change. Save returns the saved [InvoiceModel].
class InvoiceEditorScreen extends StatefulWidget {
  final String? uuid;
  final String? quotationUuid;
  final List<String>? lrUuids;
  final int? shiftingId;
  final int? customerId;

  /// Makes a new proforma invoice instead of a tax invoice.
  final bool proforma;

  /// For tests; defaults to the real API.
  final InvoiceApi? api;

  const InvoiceEditorScreen({super.key, this.api, this.uuid, this.quotationUuid, this.lrUuids, this.shiftingId, this.customerId, this.proforma = false});

  @override
  State<InvoiceEditorScreen> createState() => _InvoiceEditorScreenState();
}

class _InvoiceEditorScreenState extends State<InvoiceEditorScreen> {
  late final InvoiceApi _api = widget.api ?? InvoiceApi();
  InvoiceModel? _inv;
  List<ChargeHead> _heads = [];
  String? _error;
  bool _loading = true;
  bool _saving = false;
  bool _calculating = false;
  Timer? _calcTimer;
  int _calcSeq = 0;

  /// Bumped when the bill-to party is replaced, so its fields restart from the new values.
  int _partyVersion = 0;

  OptionController get _opt => OptionController.to;

  @override
  void initState() {
    super.initState();
    _opt.load(OptionLists.invoice).then((_) {
      if (mounted) setState(() {});
    });
    QuotationApi().chargeHeads().then((h) {
      if (mounted) setState(() => _heads = h.where((x) => x.isActive).toList());
    }).catchError((_) {});
    _load();
  }

  @override
  void dispose() {
    _calcTimer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final inv = widget.uuid != null
          ? await _api.get(widget.uuid!)
          : await _api.prefill(
              quotationUuid: widget.quotationUuid,
              lrUuids: widget.lrUuids,
              shiftingId: widget.shiftingId,
              customerId: widget.customerId,
            );
      if (!mounted) return;
      if (!inv.isDraft) {
        setState(() => _error = 'Only draft invoices can be edited.'.tr);
        return;
      }
      // A blank invoice comes with one empty line; drop it so the user picks a charge.
      if (!inv.isSaved && inv.lrUuids.isEmpty && inv.quotationUuid == null) {
        inv.lines.removeWhere((l) => l.rate == 0 && l.amount == 0);
      }
      if (!inv.isSaved && widget.proforma) inv.proforma = true;
      setState(() => _inv = inv);
    } catch (e) {
      if (mounted) setState(() => _error = InvoiceApi.messageOf(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Applies [change] and asks the server for new totals shortly after the last change.
  void _edit(void Function(InvoiceModel inv) change, {bool recalc = true}) {
    final inv = _inv;
    if (inv == null) return;
    setState(() => change(inv));
    if (!recalc) return;
    _calcTimer?.cancel();
    _calcTimer = Timer(const Duration(milliseconds: 600), _recalc);
  }

  Future<void> _recalc() async {
    final inv = _inv;
    if (inv == null) return;
    final seq = ++_calcSeq;
    setState(() => _calculating = true);
    try {
      final r = await _api.calculate(inv);
      if (!mounted || seq != _calcSeq || _inv != inv) return;
      setState(() => _copyTotals(r, inv));
    } catch (_) {
      // Totals stay as they were; Save shows the server's message if something is wrong.
    } finally {
      if (mounted && seq == _calcSeq) setState(() => _calculating = false);
    }
  }

  /// Takes the server's totals without replacing what the user is typing.
  void _copyTotals(InvoiceModel r, InvoiceModel inv) {
    inv
      ..docKind = r.docKind
      ..taxMode = r.taxMode
      ..placeOfSupply = r.placeOfSupply
      ..placeOfSupplyName = r.placeOfSupplyName
      ..reverseCharge = r.reverseCharge
      ..subtotal = r.subtotal
      ..discountAmount = inv.discountPercent != null && inv.discountPercent! > 0 ? r.discountAmount : inv.discountAmount
      ..taxableTotal = r.taxableTotal
      ..cgst = r.cgst
      ..sgst = r.sgst
      ..igst = r.igst
      ..rcmTax = r.rcmTax
      ..roundOff = r.roundOff
      ..grandTotal = r.grandTotal;
    for (var i = 0; i < inv.lines.length && i < r.lines.length; i++) {
      final l = inv.lines[i], s = r.lines[i];
      l
        ..amount = s.amount
        ..taxableValue = s.taxableValue
        ..cgst = s.cgst
        ..sgst = s.sgst
        ..igst = s.igst
        ..reverseCharge = s.reverseCharge
        ..sacCode = l.sacCode ?? s.sacCode;
    }
  }

  Future<void> _save() async {
    final inv = _inv;
    if (inv == null || _saving) return;
    FocusScope.of(context).unfocus();
    if ((inv.billTo.name ?? '').trim().isEmpty) {
      AppSnackbar.error('Enter who the invoice is billed to.'.tr);
      return;
    }
    if (inv.lines.isEmpty) {
      AppSnackbar.error('Add at least one charge.'.tr);
      return;
    }
    setState(() => _saving = true);
    try {
      final saved = await _api.save(inv);
      AppSnackbar.success(inv.isSaved ? 'Invoice updated'.tr : 'Draft invoice saved'.tr);
      closeScreen(saved);
    } catch (e) {
      AppSnackbar.error(InvoiceApi.messageOf(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _changeCustomer() async {
    final c = await CustomerPickerSheet.show(context);
    if (c == null || c.customerId == null) return;
    try {
      final fresh = await _api.prefill(customerId: c.customerId);
      _edit((inv) {
        inv.customerId = fresh.customerId;
        inv.billTo = fresh.billTo;
        _partyVersion++;
      });
    } catch (e) {
      AppSnackbar.error(InvoiceApi.messageOf(e));
    }
  }

  void _addHead(ChargeHead h) => _edit((inv) => inv.lines.add(InvoiceLine(
        chargeCode: h.code,
        description: h.label,
        sacCode: h.sacCode,
        rateBasis: h.rateBasis,
        quantity: 1,
        rate: h.defaultRate ?? 0,
        gstRate: h.gstRate,
      )));

  Future<void> _addCustom() async {
    final name = await showDialog<String>(context: context, builder: (_) => const _NameDialog());
    if (name == null || name.isEmpty) return;
    _edit((inv) => inv.lines.add(InvoiceLine(
          description: name,
          rateBasis: _opt.defaultCode(OptionLists.rateBasis),
          gstRate: double.tryParse(_opt.defaultCode(OptionLists.gstRate) ?? '') ?? 0,
        )));
  }

  void _removeLine(int i) {
    final inv = _inv!;
    final removed = inv.lines[i];
    _edit((inv) => inv.lines.removeAt(i));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('Removed @description'.trParams({'description': '${removed.description.isEmpty ? 'charge' : removed.description}'})),
        action: SnackBarAction(
          label: 'Undo'.tr,
          onPressed: () => _edit((inv) => inv.lines.insert(i.clamp(0, inv.lines.length), removed)),
        ),
      ));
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
        title: Text(
            (_inv?.proforma ?? widget.proforma)
                ? (widget.uuid == null ? 'New proforma invoice'.tr : 'Edit proforma invoice'.tr)
                : (widget.uuid == null ? 'New invoice'.tr : 'Edit invoice'.tr),
            style: const TextStyle(color: AppColors.primary, fontSize: 18, fontWeight: FontWeight.w700)),
      ),
      bottomNavigationBar: inv == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Row(children: [
                  Expanded(
                    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(_calculating ? 'Working out…'.tr : 'Total'.tr,
                          style: const TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant)),
                      Text(formatInr(inv.grandTotal),
                          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: AppColors.primary)),
                    ]),
                  ),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: AppColors.primary, minimumSize: const Size(150, 48)),
                    onPressed: _saving ? null : _save,
                    icon: _saving
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.save_outlined),
                    label: Text('Save draft'.tr),
                  ),
                ]),
              ),
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : inv == null
              ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_error ?? 'Invoice not found'.tr)))
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                  children: [
                    _billToCard(inv),
                    const SizedBox(height: 12),
                    _supplyCard(inv),
                    const SizedBox(height: 12),
                    if (inv.lrs.isNotEmpty || inv.lrUuids.isNotEmpty) ...[
                      _lrsCard(inv),
                      const SizedBox(height: 12),
                    ],
                    _chargesCard(inv),
                    const SizedBox(height: 12),
                    _totalsCard(inv),
                    const SizedBox(height: 12),
                    _termsCard(inv),
                  ],
                ),
    );
  }

  Widget _billToCard(InvoiceModel inv) {
    final p = inv.billTo;
    final v = _partyVersion;
    final states = _opt.list(OptionLists.indianState);
    void party(void Function(LrParty p) f) => _edit((inv) => f(inv.billTo));
    return AppFormSection(
      icon: Icons.person_outline,
      title: 'Bill to'.tr,
      subtitle: inv.customerId != null ? 'From the customer record; edit for this invoice only'.tr : 'Type the party'.tr,
      trailing: inv.lrUuids.isEmpty && inv.quotationUuid == null
          ? TextButton(onPressed: _changeCustomer, child: Text(inv.customerId == null ? 'Pick customer'.tr : 'Change'.tr))
          : null,
      children: [
        BoundField(key: ValueKey('name$v'), label: 'Name'.tr, initial: p.name ?? '', onChanged: (s) => party((p) => p.name = s)),
        const SizedBox(height: 10),
        BoundField(
          key: ValueKey('gstin$v'),
          label: 'GSTIN (blank if unregistered)'.tr,
          initial: p.gstin ?? '',
          upperCase: true,
          maxLength: 15,
          onChanged: (s) => party((p) => p.gstin = s.trim().isEmpty ? null : s.trim()),
        ),
        const SizedBox(height: 10),
        BoundField(
          key: ValueKey('addr$v'),
          label: 'Address'.tr,
          initial: p.address ?? '',
          maxLines: 2,
          onChanged: (s) => party((p) => p.address = s),
        ),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: BoundField(key: ValueKey('city$v'), label: 'City'.tr, initial: p.city ?? '', onChanged: (s) => party((p) => p.city = s)),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 110,
            child: BoundField(
              key: ValueKey('pin$v'),
              label: 'PIN',
              initial: p.pincode ?? '',
              maxLength: 6,
              keyboardType: TextInputType.number,
              onChanged: (s) => party((p) => p.pincode = s),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        OptionDropdown(
          label: 'State (decides CGST + SGST or IGST)'.tr,
          options: states,
          value: p.stateCode,
          onChanged: (s) => party((p) => p.stateCode = s),
        ),
        const SizedBox(height: 10),
        BoundField(
          key: ValueKey('phone$v'),
          label: 'Phone (for WhatsApp)'.tr,
          initial: p.phone ?? '',
          keyboardType: TextInputType.phone,
          onChanged: (s) => party((p) => p.phone = s),
        ),
      ],
    );
  }

  Widget _supplyCard(InvoiceModel inv) {
    final states = _opt.list(OptionLists.indianState);
    return AppFormSection(
      icon: Icons.local_shipping_outlined,
      title: 'Invoice and supply'.tr,
      subtitle: inv.placeOfSupplyName == null ? null : 'Place of supply: ${inv.placeOfSupplyName}',
      children: [
        DateBox(
          label: 'Invoice date'.tr,
          value: inv.invoiceDate,
          last: DateTime.now(),
          onPicked: (d) => _edit((inv) => inv.invoiceDate = d, recalc: false),
        ),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: BoundField(label: 'From city'.tr, initial: inv.fromCity ?? '', onChanged: (s) => _edit((i) => i.fromCity = s, recalc: false))),
          const SizedBox(width: 10),
          Expanded(child: BoundField(label: 'To city'.tr, initial: inv.toCity ?? '', onChanged: (s) => _edit((i) => i.toCity = s, recalc: false))),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: OptionDropdown(
              label: 'From state'.tr,
              options: states,
              value: inv.fromStateCode,
              onChanged: (s) => _edit((i) => i.fromStateCode = s),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OptionDropdown(
              label: 'To state'.tr,
              options: states,
              value: inv.toStateCode,
              onChanged: (s) => _edit((i) => i.toStateCode = s, recalc: false),
            ),
          ),
        ]),
        if (inv.lrUuids.isNotEmpty && _opt.list(OptionLists.gstPayer).isNotEmpty) ...[
          const SizedBox(height: 10),
          OptionDropdown(
            label: 'GST paid by'.tr,
            options: _opt.list(OptionLists.gstPayer),
            value: inv.gstPayer,
            clearable: false,
            onChanged: (s) => _edit((i) => i.gstPayer = s),
          ),
        ],
        if (inv.reverseCharge)
          Padding(
            padding: EdgeInsets.only(top: 10),
            child: AppInfoNote('Reverse charge: the customer pays the GST on freight to the government, so it is not added to the total.'.tr),
          ),
      ],
    );
  }

  Widget _lrsCard(InvoiceModel inv) => AppFormSection(
        icon: Icons.description_outlined,
        title: 'LRs on this invoice'.tr,
        subtitle: '@length LR(s)'.trParams({'length': '${inv.lrs.isNotEmpty ? inv.lrs.length : inv.lrUuids.length}'}),
        children: [
          for (final lr in inv.lrs)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(children: [
                Expanded(
                  child: Text('${lr.lrNo ?? '-'} · ${formatDay(lr.lrDate)} · ${[lr.fromCity, lr.toCity].whereType<String>().join(' → ')}',
                      style: const TextStyle(fontSize: 13)),
                ),
                Text(formatInr(lr.freightTotal), style: const TextStyle(fontWeight: FontWeight.w600)),
              ]),
            ),
        ],
      );

  Widget _chargesCard(InvoiceModel inv) {
    final noGst = inv.isBillOfSupply || inv.taxMode == 'NONE';
    final used = inv.lines.map((l) => l.chargeCode).whereType<String>().toSet();
    final addable = _heads.where((h) => !used.contains(h.code)).toList();
    return AppFormSection(
      icon: Icons.receipt_long_outlined,
      title: 'Charges'.tr,
      subtitle: inv.lines.isEmpty ? 'Add what you are billing'.tr : '@length charge(s) · @formatInr'.trParams({'length': '${inv.lines.length}', 'formatInr': '${formatInr(inv.subtotal)}'}),
      children: [
        for (var i = 0; i < inv.lines.length; i++)
          _LineCard(
            key: ObjectKey(inv.lines[i]),
            index: i + 1,
            line: inv.lines[i],
            noGst: noGst,
            onChanged: (f) => _edit((_) => f(inv.lines[i])),
            onRemove: () => _removeLine(i),
          ),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppFormStyle.fill,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppFormStyle.border),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Add a charge'.tr, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final h in addable)
                ActionChip(
                  avatar: const Icon(Icons.add, size: 16, color: AppColors.primaryBlue),
                  label: Text(h.label),
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: AppFormStyle.border),
                  onPressed: () => _addHead(h),
                ),
              ActionChip(
                avatar: const Icon(Icons.edit_note, size: 18, color: Colors.white),
                label: Text('Other charge'.tr, style: TextStyle(color: Colors.white)),
                backgroundColor: AppColors.primaryBlue,
                side: BorderSide.none,
                onPressed: _addCustom,
              ),
            ]),
          ]),
        ),
      ],
    );
  }

  Widget _totalsCard(InvoiceModel inv) => AppFormSection(
        icon: Icons.calculate_outlined,
        title: 'Totals'.tr,
        subtitle: inv.isBillOfSupply ? 'Bill of supply: no GST'.tr : null,
        children: [
          BoundField(
            label: 'Discount (₹)'.tr,
            initial: numText(inv.discountAmount),
            number: true,
            onChanged: (s) => _edit((i) {
              i.discountPercent = null;
              i.discountAmount = double.tryParse(s) ?? 0;
            }),
          ),
          const SizedBox(height: 10),
          ...invoiceTotals(inv, showPaid: false),
          if (inv.advanceAvailable > 0)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: AppInfoNote(
                  '@formatInr advance from this customer will be adjusted when you issue the invoice.'.trParams({'formatInr': '${formatInr(inv.advanceAvailable)}'})),
            ),
        ],
      );

  Widget _termsCard(InvoiceModel inv) => AppFormSection(
        icon: Icons.notes_outlined,
        title: 'Terms and notes'.tr,
        children: [
          BoundField(label: 'Terms'.tr, initial: inv.terms ?? '', maxLines: 4, onChanged: (s) => _edit((i) => i.terms = s, recalc: false)),
          const SizedBox(height: 10),
          BoundField(
            label: 'Note on the invoice (optional)'.tr,
            initial: inv.notes ?? '',
            maxLines: 2,
            onChanged: (s) => _edit((i) => i.notes = s.trim().isEmpty ? null : s, recalc: false),
          ),
        ],
      );
}

/// One charge: description, Qty × Rate = Amount, basis and GST.
class _LineCard extends StatelessWidget {
  final int index;
  final InvoiceLine line;
  final bool noGst;
  final void Function(void Function(InvoiceLine l)) onChanged;
  final VoidCallback onRemove;

  const _LineCard({super.key, required this.index, required this.line, required this.noGst, required this.onChanged, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    final opt = OptionController.to;
    final percent = opt.find(OptionLists.rateBasis, line.rateBasis)?.metaBool('percentOfDeclared') ?? false;
    final amount = line.amount != 0 || percent ? line.amount : line.quantity * line.rate;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(12, 10, 4, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppFormStyle.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Container(
            width: 26,
            height: 26,
            margin: const EdgeInsets.only(right: 10, bottom: 9),
            alignment: Alignment.center,
            decoration: const BoxDecoration(color: AppColors.primaryBlueLight, shape: BoxShape.circle),
            child: Text('$index', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.primaryBlue)),
          ),
          Expanded(
            child: BoundField(label: 'Charge'.tr, initial: line.description, onChanged: (v) => onChanged((l) => l.description = v)),
          ),
          IconButton(
            tooltip: 'Remove'.tr,
            icon: const Icon(Icons.delete_outline, color: Color(0xFFDC2626), size: 22),
            onPressed: onRemove,
          ),
        ]),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            if (!percent) ...[
              SizedBox(
                width: 64,
                child: BoundField(
                  label: 'Qty'.tr,
                  initial: numText(line.quantity),
                  number: true,
                  onChanged: (v) => onChanged((l) => l.quantity = double.tryParse(v) ?? 0),
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(6, 0, 6, 12),
                child: Text('×', style: TextStyle(fontSize: 16, color: AppColors.textSecondary)),
              ),
            ],
            Expanded(
              child: BoundField(
                label: percent ? 'Rate (% of declared)'.tr : 'Rate (₹)'.tr,
                initial: numText(line.rate),
                number: true,
                onChanged: (v) => onChanged((l) => l.rate = double.tryParse(v) ?? 0),
              ),
            ),
            const SizedBox(width: 10),
            Container(
              constraints: const BoxConstraints(minWidth: 96),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              decoration: BoxDecoration(color: AppColors.primaryBlueLight, borderRadius: BorderRadius.circular(8)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text('Amount'.tr, style: TextStyle(fontSize: 10.5, color: AppColors.textSecondary)),
                Text(formatInr(amount), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(
              child: OptionDropdown(
                label: 'Basis'.tr,
                options: opt.list(OptionLists.rateBasis),
                value: line.rateBasis,
                clearable: false,
                onChanged: (v) => onChanged((l) => l.rateBasis = v),
              ),
            ),
            if (!noGst && line.gstApplicable) ...[
              const SizedBox(width: 8),
              SizedBox(
                width: 96,
                child: OptionDropdown(
                  label: 'GST',
                  options: opt.list(OptionLists.gstRate),
                  value: numText(line.gstRate),
                  clearable: false,
                  onChanged: (v) => onChanged((l) => l.gstRate = double.tryParse(v ?? '') ?? 0),
                ),
              ),
            ],
          ]),
        ),
        if (!noGst)
          Row(children: [
            Transform.scale(
              scale: 0.8,
              child: Switch(
                value: line.gstApplicable,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                onChanged: (v) => onChanged((l) => l.gstApplicable = v),
              ),
            ),
            Expanded(
              child: Text(
                [
                  line.gstApplicable ? 'Add GST'.tr : 'No GST on this charge'.tr,
                  if ((line.sacCode ?? '').isNotEmpty) 'SAC ${line.sacCode}',
                  if (line.reverseCharge) 'reverse charge',
                ].join(' · '),
                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
            ),
          ]),
      ]),
    );
  }
}

class _NameDialog extends StatefulWidget {
  const _NameDialog();

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text('Other charge'.tr),
        content: TextField(
          controller: _c,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(labelText: 'What is this charge for?'.tr),
          onSubmitted: (v) => Navigator.of(context).pop(v.trim()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: Text('Cancel'.tr)),
          TextButton(onPressed: () => Navigator.of(context).pop(_c.text.trim()), child: Text('Add'.tr)),
        ],
      );
}
