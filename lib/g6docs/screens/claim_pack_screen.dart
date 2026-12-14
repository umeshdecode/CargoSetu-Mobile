import 'package:cargo_setu/lr/widgets/lr_widgets.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../g6_api.dart';
import '../g6_models.dart';
import '../g6_widgets.dart';

/// Bill-for-claim pack: the move's papers merged into one PDF for the customer's employer, after a
/// cover page with the contents and billed / paid / balance. Untick a kind of paper to leave it out.
class ClaimPackScreen extends StatefulWidget {
  final int shiftingId;
  final String? customerPhone;
  const ClaimPackScreen({super.key, required this.shiftingId, this.customerPhone});

  @override
  State<ClaimPackScreen> createState() => _ClaimPackScreenState();
}

class _ClaimPackScreenState extends State<ClaimPackScreen> {
  final _api = G6Api();
  final _opt = OptionController.to;
  ClaimPack? _pack;
  final Set<String> _off = {};
  String? _error;

  @override
  void initState() {
    super.initState();
    _opt.load(OptionLists.g6).then((_) {
      if (mounted) setState(() {});
    });
    _load();
  }

  Future<void> _load() async {
    try {
      final p = await _api.claimPack(widget.shiftingId);
      if (mounted) setState(() => _pack = p);
    } catch (e) {
      if (mounted) setState(() => _error = G6Api.messageOf(e));
    }
  }

  List<String> get _types {
    final seen = <String>{};
    return [for (final p in _pack?.parts ?? const <ClaimPackPart>[]) if (seen.add(p.type)) p.type];
  }

  @override
  Widget build(BuildContext context) {
    final p = _pack;
    final keep = _types.where((t) => !_off.contains(t)).toSet();
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: g6AppBar('Bill-for-claim pack'.tr, subtitle: p?.customerName),
      bottomNavigationBar: p == null || p.parts.isEmpty
          ? null
          : bottomButton(
              label: 'Make PDF'.tr,
              icon: Icons.picture_as_pdf_outlined,
              busy: false,
              onPressed: keep.isEmpty
                  ? null
                  : () => pdfFlow(context,
                      title: 'Claim pack PDF'.tr,
                      fetch: () => _api.claimPackPdf(widget.shiftingId, types: keep.length == _types.length ? const {} : keep),
                      fileName: 'Claim_pack_${p.customerName ?? widget.shiftingId}',
                      phone: widget.customerPhone,
                      text: 'All bills and papers of your move in one PDF, for your company\'s claim.'.tr),
            ),
      body: p == null
          ? loadingOrError(_error, _load)
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
                LrCard(title: 'Move'.tr, icon: Icons.swap_horiz_outlined, children: [
                  InfoLine('Customer'.tr, p.customerName, bold: true),
                  InfoLine('Route'.tr, [p.fromCity, p.toCity].whereType<String>().join(' → ')),
                  InfoLine('Move date'.tr, formatDay(p.moveDate)),
                  InfoLine('Billed'.tr, formatInr(p.billed)),
                  InfoLine('Paid'.tr, formatInr(p.paid)),
                  InfoLine('Balance'.tr, formatInr(p.balance), bold: true),
                ]),
                LrCard(title: 'Papers in the pack'.tr, icon: Icons.folder_copy_outlined, children: [
                  if (p.parts.isEmpty)
                    Text('No papers yet. Make the quotation, LR and invoice for this move first.'.tr,
                        style: const TextStyle(color: AppColors.onSurfaceVariant)),
                  for (final type in _types) ...[
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      value: !_off.contains(type),
                      onChanged: (v) => setState(() => v == true ? _off.remove(type) : _off.add(type)),
                      title: Text(_opt.labelOf(OptionLists.claimPackPart, type), style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    for (final part in p.parts.where((x) => x.type == type))
                      Padding(
                        padding: const EdgeInsets.only(left: 16, bottom: 4),
                        child: Row(children: [
                          Expanded(
                            child: Text([part.number, formatDay(part.date)].whereType<String>().join(' · '),
                                style: const TextStyle(fontSize: 12.5, color: AppColors.onSurfaceVariant)),
                          ),
                          if (part.amount != null) Text(formatInr(part.amount), style: const TextStyle(fontSize: 12.5)),
                        ]),
                      ),
                  ],
                ]),
              ]),
            ),
    );
  }
}
