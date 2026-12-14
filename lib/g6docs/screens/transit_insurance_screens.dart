import 'package:cargo_setu/documents/linked_documents.dart';
import 'package:cargo_setu/invoice/widgets/invoice_widgets.dart' show DateBox;
import 'package:cargo_setu/lr/widgets/lr_widgets.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/util/dispose_later.dart';
import 'package:cargo_setu/widgets/app_form.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../g6_api.dart';
import '../g6_models.dart';
import '../g6_widgets.dart';

/// New transit insurance certificate for a move. Value from the goods declaration, premium from
/// the cover type's rate (TRANSIT_COVER_TYPE meta rate / minPremium / gst).
class TransitInsuranceFormScreen extends StatefulWidget {
  final int shiftingId;
  const TransitInsuranceFormScreen({super.key, required this.shiftingId});

  @override
  State<TransitInsuranceFormScreen> createState() => _TransitInsuranceFormScreenState();
}

class _TransitInsuranceFormScreenState extends State<TransitInsuranceFormScreen> {
  final _api = G6Api();
  final _opt = OptionController.to;
  final _insurer = TextEditingController();
  final _policy = TextEditingController();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _vehicle = TextEditingController();
  final _goods = TextEditingController();
  final _value = TextEditingController();
  final _rate = TextEditingController();
  final _remarks = TextEditingController();
  TransitInsurance? _t;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _opt.load(OptionLists.g6).then((_) {
      if (mounted) setState(() {});
    });
    _load();
  }

  @override
  void dispose() {
    disposeLater(() {
      for (final c in [_insurer, _policy, _name, _phone, _vehicle, _goods, _value, _rate, _remarks]) {
        c.dispose();
      }
    });
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final t = await _api.insuranceDraft(widget.shiftingId);
      if (!mounted) return;
      _insurer.text = t.insurerName ?? '';
      _policy.text = t.policyNo ?? '';
      _name.text = t.insuredName ?? '';
      _phone.text = t.insuredPhone ?? '';
      _vehicle.text = t.vehicleNo ?? '';
      _goods.text = t.goodsDescription ?? '';
      _value.text = t.declaredValue > 0 ? numText(t.declaredValue) : '';
      _rate.text = t.premiumRate == null ? '' : numText(t.premiumRate);
      setState(() => _t = t);
    } catch (e) {
      if (mounted) setState(() => _error = G6Api.messageOf(e));
    }
  }

  OptionItem? get _cover => _opt.find(OptionLists.transitCoverType, _t?.coverType);

  double _meta(String key) => double.tryParse(_cover?.metaString(key) ?? '') ?? 0;

  /// Same sum as the server: value × rate / 100, at least the minimum, plus GST.
  (double, double, double) get _premium {
    final value = double.tryParse(_value.text.trim()) ?? 0;
    final rate = double.tryParse(_rate.text.trim()) ?? _meta('rate');
    var p = value * rate / 100;
    if (p < _meta('minPremium')) p = _meta('minPremium');
    final gst = p * _meta('gst') / 100;
    return (p, gst, p + gst);
  }

  Future<void> _save() async {
    final t = _t;
    if (t == null || _saving) return;
    if (_insurer.text.trim().isEmpty) return AppSnackbar.error('Enter the insurance company.'.tr);
    if (_policy.text.trim().isEmpty) return AppSnackbar.error('Enter the policy number.'.tr);
    if ((double.tryParse(_value.text.trim()) ?? 0) <= 0) return AppSnackbar.error('Enter the declared value.'.tr);
    if (t.validTill == null) return AppSnackbar.error('Enter the valid till date.'.tr);
    t.insurerName = _insurer.text.trim();
    t.policyNo = _policy.text.trim();
    t.insuredName = _name.text.trim();
    t.insuredPhone = _phone.text.trim();
    t.vehicleNo = _vehicle.text.trim();
    t.goodsDescription = _goods.text.trim();
    t.declaredValue = double.tryParse(_value.text.trim()) ?? 0;
    t.premiumRate = double.tryParse(_rate.text.trim());
    t.remarks = _remarks.text.trim();
    setState(() => _saving = true);
    try {
      final saved = await _api.createInsurance(widget.shiftingId, t);
      AppSnackbar.success('Certificate saved'.tr);
      Get.off(() => TransitInsuranceScreen(uuid: saved.uuid!));
    } catch (e) {
      AppSnackbar.error(G6Api.messageOf(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = _t;
    final (premium, gst, total) = _premium;
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: g6AppBar('Transit insurance'.tr, subtitle: t == null ? null : [t.fromCity, t.toCity].whereType<String>().join(' → ')),
      bottomNavigationBar: t == null ? null : bottomButton(label: 'Save certificate'.tr, icon: Icons.check, busy: _saving, onPressed: _save),
      body: t == null
          ? loadingOrError(_error, _load)
          : ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
              AppFormSection(icon: Icons.verified_user_outlined, title: 'Policy'.tr, step: 1, children: [
                AppTextField(label: 'Insurance company'.tr, controller: _insurer, required: true),
                const SizedBox(height: 12),
                AppTextField(label: 'Policy number'.tr, controller: _policy, required: true),
                const SizedBox(height: 12),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final o in _opt.list(OptionLists.transitCoverType))
                    ChoiceChip(
                      label: Text(o.label),
                      selected: t.coverType == o.code,
                      onSelected: (_) => setState(() {
                        t.coverType = o.code;
                        _rate.text = o.metaString('rate') ?? '';
                      }),
                    ),
                ]),
                if (_cover?.description != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(_cover!.description!, style: const TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant)),
                  ),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                      child: DateBox(
                          label: 'Transit from'.tr, value: t.transitStart, onPicked: (d) => setState(() => t.transitStart = d))),
                  const SizedBox(width: 10),
                  Expanded(
                      child: DateBox(
                          label: 'Valid till'.tr,
                          value: t.validTill,
                          last: DateTime(DateTime.now().year + 2),
                          onPicked: (d) => setState(() => t.validTill = d))),
                ]),
              ]),
              const SizedBox(height: 12),
              AppFormSection(icon: Icons.person_outline, title: 'Insured'.tr, step: 2, children: [
                AppTextField(label: 'Name'.tr, controller: _name, optional: true),
                const SizedBox(height: 12),
                AppTextField(label: 'Phone'.tr, controller: _phone, optional: true, keyboardType: TextInputType.phone),
                const SizedBox(height: 12),
                AppTextField(label: 'Vehicle number'.tr, controller: _vehicle, optional: true, upperCase: true),
                const SizedBox(height: 12),
                AppTextField(label: 'Goods'.tr, controller: _goods, optional: true, maxLines: 2),
              ]),
              const SizedBox(height: 12),
              AppFormSection(
                icon: Icons.currency_rupee,
                title: 'Value and premium'.tr,
                subtitle: t.valueSource == null ? null : '${'Value from'.tr}: ${_opt.labelOf(OptionLists.claimPackPart, t.valueSource)}',
                step: 3,
                children: [
                  Row(children: [
                    Expanded(
                        child: AppTextField(
                            label: 'Declared value (₹)'.tr, controller: _value, decimal: true, required: true, onChanged: (_) => setState(() {}))),
                    const SizedBox(width: 10),
                    Expanded(
                        child: AppTextField(label: 'Premium rate (%)'.tr, controller: _rate, decimal: true, optional: true, onChanged: (_) => setState(() {}))),
                  ]),
                  const SizedBox(height: 10),
                  InfoLine('Premium'.tr, formatInr(premium)),
                  InfoLine('GST'.tr, formatInr(gst)),
                  InfoLine('Total premium'.tr, formatInr(total), bold: true),
                  const SizedBox(height: 10),
                  AppTextField(label: 'Remarks'.tr, controller: _remarks, optional: true, maxLines: 2),
                ],
              ),
            ]),
    );
  }
}

/// One transit insurance certificate: details, PDF, cancel.
class TransitInsuranceScreen extends StatefulWidget {
  final String uuid;
  const TransitInsuranceScreen({super.key, required this.uuid});

  @override
  State<TransitInsuranceScreen> createState() => _TransitInsuranceScreenState();
}

class _TransitInsuranceScreenState extends State<TransitInsuranceScreen> {
  final _api = G6Api();
  TransitInsurance? _t;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final t = await _api.insurance(widget.uuid);
      if (mounted) setState(() => _t = t);
    } catch (e) {
      if (mounted) setState(() => _error = G6Api.messageOf(e));
    }
  }

  Future<void> _cancel() async {
    final note = await askNote(context, title: 'Cancel certificate'.tr, okLabel: 'Cancel it'.tr);
    if (note == null) return;
    try {
      final t = await _api.cancelInsurance(widget.uuid, note);
      if (mounted) setState(() => _t = t);
    } catch (e) {
      AppSnackbar.error(G6Api.messageOf(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = _t;
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: g6AppBar(t?.displayNo ?? 'Transit insurance'.tr, subtitle: t?.insuredName, actions: [
        if (t != null)
          IconButton(
            tooltip: 'PDF'.tr,
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: () => pdfFlow(context,
                title: 'Insurance certificate PDF'.tr,
                fetch: () => _api.insurancePdf(widget.uuid),
                fileName: 'Insurance_${t.displayNo}',
                phone: t.insuredPhone,
                text: 'Transit insurance certificate @no, goods insured for @amount'
                    .trParams({'no': t.displayNo, 'amount': formatInr(t.declaredValue)})),
          ),
        if (t != null && !t.isCancelled) IconButton(tooltip: 'Cancel certificate'.tr, onPressed: _cancel, icon: const Icon(Icons.block)),
      ]),
      body: t == null
          ? loadingOrError(_error, _load)
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
                if (t.isCancelled) LrCard(title: 'Cancelled'.tr, icon: Icons.block, children: [if (t.cancelNote != null) Text(t.cancelNote!)]),
                LrCard(title: 'Policy'.tr, icon: Icons.verified_user_outlined, children: [
                  InfoLine('Insurance company'.tr, t.insurerName, bold: true),
                  InfoLine('Policy number'.tr, t.policyNo),
                  InfoLine('Cover'.tr, t.coverTypeLabel),
                  InfoLine('Period'.tr, '${formatDay(t.transitStart)} → ${formatDay(t.validTill)}'),
                ]),
                LrCard(title: 'Insured'.tr, icon: Icons.person_outline, children: [
                  InfoLine('Name'.tr, t.insuredName, bold: true),
                  InfoLine('Phone'.tr, t.insuredPhone),
                  InfoLine('Route'.tr, [t.fromCity, t.toCity].whereType<String>().join(' → ')),
                  InfoLine('Vehicle'.tr, t.vehicleNo),
                  InfoLine('Goods'.tr, t.goodsDescription),
                ]),
                LrCard(title: 'Value and premium'.tr, icon: Icons.currency_rupee, children: [
                  InfoLine('Declared value'.tr, formatInr(t.declaredValue), bold: true),
                  InfoLine('Premium'.tr, formatInr(t.premium)),
                  InfoLine('GST'.tr, formatInr(t.gstAmount)),
                  InfoLine('Total premium'.tr, formatInr(t.totalPremium), bold: true),
                ]),
                LinkedDocumentsCard(type: DocType.transitInsurance, uuid: widget.uuid, refreshKey: t),
              ]),
            ),
    );
  }
}
