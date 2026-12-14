import 'package:cargo_setu/customer/widgets/customer_form_fields.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';

import '../models/quotation_model.dart';
import '../services/quotation_api.dart';
import '../widgets/quotation_widgets.dart';
import 'package:get/get.dart' show Trans;

/// The company's charge heads: the name, SAC, GST rate and default rate each new
/// quotation line starts with. The list of heads comes from CHARGE_HEAD.
class ChargeHeadsScreen extends StatefulWidget {
  const ChargeHeadsScreen({super.key});

  @override
  State<ChargeHeadsScreen> createState() => _ChargeHeadsScreenState();
}

class _ChargeHeadsScreenState extends State<ChargeHeadsScreen> {
  final _api = QuotationApi();
  List<ChargeHead> _heads = [];
  final Map<String, Map<String, TextEditingController>> _fields = {};
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final m in _fields.values) {
      for (final c in m.values) {
        c.dispose();
      }
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await OptionController.to.load(OptionLists.quotation);
      final heads = await _api.chargeHeads();
      _bind(heads);
    } catch (e) {
      _error = QuotationApi.messageOf(e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _bind(List<ChargeHead> heads) {
    _heads = heads;
    for (final h in heads) {
      final m = _fields.putIfAbsent(h.code, () => {
            'label': TextEditingController(),
            'sac': TextEditingController(),
            'rate': TextEditingController(),
          });
      m['label']!.text = h.label;
      m['sac']!.text = h.sacCode ?? '';
      m['rate']!.text = numText(h.defaultRate);
    }
  }

  Future<void> _save() async {
    for (final h in _heads) {
      final m = _fields[h.code]!;
      final sac = m['sac']!.text.trim();
      if (sac.isNotEmpty && !RegExp(r'^\d{4,8}$').hasMatch(sac)) {
        AppSnackbar.warning('SAC for @label must be 4 to 8 digits.'.trParams({'label': '${h.label}'}));
        return;
      }
      h.label = m['label']!.text.trim().isEmpty ? h.label : m['label']!.text.trim();
      h.sacCode = sac.isEmpty ? null : sac;
      h.defaultRate = double.tryParse(m['rate']!.text.trim());
    }
    setState(() => _saving = true);
    try {
      final saved = await _api.updateChargeHeads(_heads);
      setState(() => _bind(saved));
      AppSnackbar.success('Charge heads saved'.tr);
    } catch (e) {
      AppSnackbar.error(QuotationApi.messageOf(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final options = OptionController.to;
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.primary),
        title: Text('Charge heads and GST'.tr,
            style: TextStyle(color: AppColors.primary, fontSize: 18, fontWeight: FontWeight.w700)),
        actions: [
          TextButton(
            onPressed: _saving || _loading ? null : _save,
            child: _saving
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : Text('Save'.tr),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Padding(padding: const EdgeInsets.all(16), child: Text(_error!, textAlign: TextAlign.center)),
                    TextButton(onPressed: _load, child: Text('Try again'.tr)),
                  ]),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                  children: [
                    Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: Text(
                        'New quotation lines start with these values. Changing them does not change quotations already made.'.tr,
                        style: TextStyle(fontSize: 12.5, color: AppColors.onSurfaceVariant),
                      ),
                    ),
                    for (final h in _heads) ...[
                      _headCard(h, options),
                      const SizedBox(height: 10),
                    ],
                  ],
                ),
    );
  }

  Widget _headCard(ChargeHead h, OptionController options) {
    final m = _fields[h.code]!;
    final types = h.types.map((t) => options.labelOf(OptionLists.quoteType, t)).join(', ');
    return CustomerFormCard(
      icon: h.gta ? Icons.local_shipping_outlined : Icons.receipt_outlined,
      title: h.label,
      trailing: Switch(
        value: h.isActive,
        onChanged: (v) => setState(() => h.isActive = v),
      ),
      children: [
        if (types.isNotEmpty || h.gta)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              [if (types.isNotEmpty) types, if (h.gta) 'Transport (GTA)'].join(' · '),
              style: const TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant),
            ),
          ),
        CustomerInput(label: 'Name on quotation'.tr, controller: m['label']!),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: CustomerInput(label: 'SAC', controller: m['sac']!, digitsOnly: true, maxLength: 8)),
          const SizedBox(width: 10),
          SizedBox(
            width: 100,
            child: OptionDropdown(
              label: 'GST',
              options: options.list(OptionLists.gstRate),
              value: numText(h.gstRate),
              onChanged: (v) => setState(() => h.gstRate = double.tryParse(v ?? '') ?? h.gstRate),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: OptionDropdown(
              label: 'Rate basis'.tr,
              options: options.list(OptionLists.rateBasis),
              value: h.rateBasis,
              onChanged: (v) => setState(() => h.rateBasis = v),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: CustomerInput(
              label: h.percentOfDeclared ? 'Default %'.tr : 'Default rate (₹)'.tr,
              controller: m['rate']!,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
            ),
          ),
        ]),
      ],
    );
  }
}
