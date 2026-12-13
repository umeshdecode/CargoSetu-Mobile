import 'package:cargo_setu/invoice/widgets/invoice_widgets.dart' show DateBox;
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/util/close_screen.dart';
import 'package:cargo_setu/widgets/app_dropdown.dart';
import 'package:cargo_setu/widgets/app_form.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../models/voucher_model.dart';
import '../services/voucher_api.dart';

/// New payment voucher: head (VOUCHER_TYPE), who was paid, amount, mode, and the LR / challan /
/// vehicle it was spent on. Returns the saved [VoucherModel].
class VoucherFormScreen extends StatefulWidget {
  final String? lrUuid;
  final String? lrNo;
  final String? challanUuid;
  final String? challanNo;
  final String? vehicleNo;
  final String? paidTo;
  final String? paidToPhone;
  final String? voucherType;

  const VoucherFormScreen({
    super.key,
    this.lrUuid,
    this.lrNo,
    this.challanUuid,
    this.challanNo,
    this.vehicleNo,
    this.paidTo,
    this.paidToPhone,
    this.voucherType,
  });

  @override
  State<VoucherFormScreen> createState() => _VoucherFormScreenState();
}

class _VoucherFormScreenState extends State<VoucherFormScreen> {
  final _api = VoucherApi();
  late final _paidTo = TextEditingController(text: widget.paidTo ?? '');
  late final _phone = TextEditingController(text: widget.paidToPhone ?? '');
  final _amount = TextEditingController();
  final _reference = TextEditingController();
  late final _vehicle = TextEditingController(text: widget.vehicleNo ?? '');
  final _narration = TextEditingController();
  DateTime _date = DateTime.now();
  String? _type;
  String? _mode;
  bool _saving = false;

  OptionController get _opt => OptionController.to;

  @override
  void initState() {
    super.initState();
    _type = widget.voucherType;
    _opt.load(OptionLists.voucher).then((_) {
      if (!mounted) return;
      setState(() {
        _type ??= _opt.defaultCode(OptionLists.voucherType);
        _mode ??= _opt.list(OptionLists.paymentMode).where((o) => o.code == 'CASH').firstOrNull?.code ??
            _opt.defaultCode(OptionLists.paymentMode);
      });
    });
  }

  @override
  void dispose() {
    for (final c in [_paidTo, _phone, _amount, _reference, _vehicle, _narration]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _needsNarration => _opt.find(OptionLists.voucherType, _type ?? '')?.metaBool('needsNarration') ?? false;
  bool get _needsReference => _opt.find(OptionLists.paymentMode, _mode ?? '')?.metaBool('needsReference') ?? false;

  String? _text(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _save() async {
    if (_saving) return;
    final amount = double.tryParse(_amount.text.trim().replaceAll(',', '')) ?? 0;
    String? problem;
    if (_type == null) {
      problem = 'Pick what the payment is for.'.tr;
    } else if (_paidTo.text.trim().isEmpty) {
      problem = 'Enter who was paid.'.tr;
    } else if (amount <= 0) {
      problem = 'Enter the amount.'.tr;
    } else if (_mode == null) {
      problem = 'Pick how it was paid.'.tr;
    } else if (_needsReference && _reference.text.trim().isEmpty) {
      problem = 'Enter the reference / UTR number.'.tr;
    } else if (_needsNarration && _narration.text.trim().isEmpty) {
      problem = 'Describe what the payment was for.'.tr;
    }
    if (problem != null) {
      AppSnackbar.error(problem);
      return;
    }
    setState(() => _saving = true);
    try {
      final saved = await _api.create(VoucherModel(
        voucherDate: _date,
        voucherType: _type,
        paidTo: _paidTo.text.trim(),
        paidToPhone: _text(_phone),
        amount: amount,
        paymentMode: _mode,
        referenceNo: _text(_reference),
        lrUuid: widget.lrUuid,
        challanUuid: widget.challanUuid,
        vehicleNo: _text(_vehicle),
        narration: _text(_narration),
      ));
      closeScreen(saved);
      AppSnackbar.success('Voucher @no saved'.trParams({'no': saved.displayNo}));
    } catch (e) {
      AppSnackbar.error(VoucherApi.messageOf(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final types = _opt.list(OptionLists.voucherType);
    final modes = [for (final o in _opt.list(OptionLists.paymentMode)) AppDropdownItem(value: o.code, label: o.label)];
    final linkedTo = [
      if (widget.lrNo != null) 'LR ${widget.lrNo}',
      if (widget.challanNo != null) '${'Challan'.tr} ${widget.challanNo}',
    ].join(' · ');
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.primary),
        title: Text('New voucher'.tr, style: const TextStyle(color: AppColors.primary, fontSize: 18, fontWeight: FontWeight.w700)),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary, minimumSize: const Size.fromHeight(50)),
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.check),
            label: Text('Save voucher'.tr),
          ),
        ),
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
        AppFormSection(
          icon: Icons.category_outlined,
          title: 'Paid for'.tr,
          subtitle: linkedTo.isEmpty ? null : linkedTo,
          step: 1,
          children: [
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final t in types)
                ChoiceChip(label: Text(t.label), selected: _type == t.code, onSelected: (_) => setState(() => _type = t.code)),
            ]),
            const SizedBox(height: 12),
            DateBox(
              label: 'Date'.tr,
              value: _date,
              last: DateTime.now(),
              onPicked: (d) => setState(() => _date = d),
            ),
          ],
        ),
        const SizedBox(height: 12),
        AppFormSection(
          icon: Icons.person_outline,
          title: 'Paid to'.tr,
          step: 2,
          children: [
            AppTextField(label: 'Name'.tr, controller: _paidTo, required: true, icon: Icons.badge_outlined),
            const SizedBox(height: 12),
            AppTextField(label: 'Phone'.tr, controller: _phone, optional: true, keyboardType: TextInputType.phone),
          ],
        ),
        const SizedBox(height: 12),
        AppFormSection(
          icon: Icons.currency_rupee,
          title: 'Payment'.tr,
          step: 3,
          children: [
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
          ],
        ),
        const SizedBox(height: 12),
        AppFormSection(
          icon: Icons.notes_outlined,
          title: 'Details'.tr,
          step: 4,
          children: [
            AppTextField(label: 'Vehicle no.'.tr, controller: _vehicle, optional: true, upperCase: true),
            const SizedBox(height: 12),
            AppTextField(
              label: _needsNarration ? 'Narration (required)'.tr : 'Narration'.tr,
              controller: _narration,
              required: _needsNarration,
              optional: !_needsNarration,
              maxLines: 3,
            ),
          ],
        ),
      ]),
    );
  }
}
