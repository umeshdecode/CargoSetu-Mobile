import 'package:cargo_setu/lr/widgets/lr_widgets.dart';
import 'package:cargo_setu/lr/widgets/signature_pad.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/util/dispose_later.dart';
import 'package:cargo_setu/widgets/app_form.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../move_docs_api.dart';
import '../move_docs_model.dart';
import 'goods_declaration_screen.dart';

/// New household goods declaration: items and values from the packing list (editable), owner's or
/// carrier's risk, and the customer's signature.
class GoodsDeclarationFormScreen extends StatefulWidget {
  final int shiftingId;
  const GoodsDeclarationFormScreen({super.key, required this.shiftingId});

  @override
  State<GoodsDeclarationFormScreen> createState() => _GoodsDeclarationFormScreenState();
}

class _GoodsDeclarationFormScreenState extends State<GoodsDeclarationFormScreen> {
  final _api = MoveDocsApi();
  final _opt = OptionController.to;
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _place = TextEditingController();
  final _remarks = TextEditingController();
  final _signature = SignatureController();
  GoodsDeclaration? _d;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _opt.load(OptionLists.moveDocs).then((_) {
      if (mounted) setState(() {});
    });
    _load();
  }

  @override
  void dispose() {
    _signature.dispose();
    disposeLater(() {
      _name.dispose();
      _phone.dispose();
      _place.dispose();
      _remarks.dispose();
    });
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final d = await _api.declarationDraft(widget.shiftingId);
      if (!mounted) return;
      _name.text = d.customerName ?? '';
      _phone.text = d.customerPhone ?? '';
      _place.text = d.signedPlace ?? '';
      setState(() => _d = d);
    } catch (e) {
      if (mounted) setState(() => _error = MoveDocsApi.messageOf(e));
    }
  }

  Future<void> _editItem(int? index) async {
    final d = _d!;
    final item = index == null ? DeclarationItem(itemName: '') : d.items[index];
    final saved = await showModalBottomSheet<DeclarationItem>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (_) => _ItemSheet(item: item),
    );
    if (saved == null) return;
    setState(() {
      if (index == null) {
        d.items.add(saved);
      } else {
        d.items[index] = saved;
      }
    });
  }

  Future<void> _save() async {
    final d = _d;
    if (d == null || _saving) return;
    if (_name.text.trim().isEmpty) return AppSnackbar.error('Enter the customer\'s name.'.tr);
    if (d.items.isEmpty) return AppSnackbar.error('List at least one item.'.tr);
    d.customerName = _name.text.trim();
    d.customerPhone = _phone.text.trim();
    d.signedPlace = _place.text.trim();
    d.remarks = _remarks.text.trim();
    setState(() => _saving = true);
    try {
      final png = await _signature.toPng();
      final saved = await _api.createDeclaration(widget.shiftingId, d, signaturePng: png);
      AppSnackbar.success('Declaration saved'.tr);
      Get.off(() => GoodsDeclarationScreen(uuid: saved.uuid!));
    } catch (e) {
      AppSnackbar.error(MoveDocsApi.messageOf(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.primary),
        title: Text('Goods declaration'.tr,
            style: const TextStyle(color: AppColors.primary, fontSize: 18, fontWeight: FontWeight.w700)),
      ),
      bottomNavigationBar: d == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: AppColors.primary, minimumSize: const Size.fromHeight(50)),
                  onPressed: _saving ? null : _save,
                  icon: _saving
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.check),
                  label: Text('Save declaration'.tr),
                ),
              ),
            ),
      body: d == null
          ? Center(
              child: _error == null
                  ? const CircularProgressIndicator()
                  : Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(_error!, textAlign: TextAlign.center),
                      TextButton(onPressed: _load, child: Text('Try again'.tr)),
                    ]),
            )
          : ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
              AppFormSection(
                icon: Icons.person_outline,
                title: 'Customer'.tr,
                subtitle: [d.fromCity, d.toCity].whereType<String>().join(' → '),
                step: 1,
                children: [
                  AppTextField(label: 'Customer name'.tr, controller: _name, required: true),
                  const SizedBox(height: 12),
                  AppTextField(label: 'Phone'.tr, controller: _phone, optional: true, keyboardType: TextInputType.phone),
                ],
              ),
              const SizedBox(height: 12),
              AppFormSection(
                icon: Icons.inventory_2_outlined,
                title: 'Goods and value'.tr,
                subtitle: '@n pieces · @amount'.trParams({'n': '${d.totalPieces}', 'amount': formatInr(d.totalValue)}),
                step: 2,
                trailing: TextButton.icon(
                  onPressed: () => _editItem(null),
                  icon: const Icon(Icons.add, size: 18),
                  label: Text('Add'.tr),
                ),
                children: [
                  if (d.items.isEmpty)
                    Text('The packing list is empty. Add the items here.'.tr,
                        style: const TextStyle(color: AppColors.onSurfaceVariant, fontSize: 12.5)),
                  if (d.items.any((i) => i.declaredValue <= 0))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text('Tap an item to enter its value.'.tr,
                          style: const TextStyle(color: Color(0xFFB45309), fontSize: 12.5)),
                    ),
                  for (var i = 0; i < d.items.length; i++) _itemRow(d, i),
                ],
              ),
              const SizedBox(height: 12),
              AppFormSection(
                icon: Icons.shield_outlined,
                title: 'Risk'.tr,
                step: 3,
                children: [
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final r in _opt.list(OptionLists.riskType))
                      ChoiceChip(label: Text(r.label), selected: d.riskType == r.code, onSelected: (_) => setState(() => d.riskType = r.code)),
                  ]),
                  const SizedBox(height: 12),
                  AppTextField(label: 'Remarks'.tr, controller: _remarks, optional: true, maxLines: 2),
                ],
              ),
              const SizedBox(height: 12),
              AppFormSection(
                icon: Icons.draw_outlined,
                title: 'Customer\'s signature'.tr,
                subtitle: 'The customer signs with a finger'.tr,
                step: 4,
                trailing: TextButton(onPressed: _signature.clear, child: Text('Clear'.tr)),
                children: [
                  SignaturePad(controller: _signature),
                  const SizedBox(height: 12),
                  AppTextField(label: 'Place'.tr, controller: _place, optional: true),
                ],
              ),
            ]),
    );
  }

  Widget _itemRow(GoodsDeclaration d, int i) {
    final item = d.items[i];
    return Dismissible(
      key: ObjectKey(item),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 16),
        color: const Color(0xFFFEE2E2),
        child: const Icon(Icons.delete_outline, color: Color(0xFFB91C1C)),
      ),
      onDismissed: (_) => setState(() => d.items.removeAt(i)),
      child: InkWell(
        onTap: () => _editItem(i),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(item.itemName, style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(
                  [item.roomName, '× ${item.quantity}', if (item.declaredValue > 0) '${formatInr(item.declaredValue)} ${'each'.tr}']
                      .whereType<String>()
                      .join(' · '),
                  style: const TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant),
                ),
              ]),
            ),
            Text(item.declaredValue > 0 ? formatInr(item.amount) : '—',
                style: TextStyle(fontWeight: FontWeight.w700, color: item.declaredValue > 0 ? null : const Color(0xFFB45309))),
          ]),
        ),
      ),
    );
  }
}

/// Edit one item: name, room, quantity, value of one piece.
class _ItemSheet extends StatefulWidget {
  final DeclarationItem item;
  const _ItemSheet({required this.item});

  @override
  State<_ItemSheet> createState() => _ItemSheetState();
}

class _ItemSheetState extends State<_ItemSheet> {
  late final _name = TextEditingController(text: widget.item.itemName);
  late final _room = TextEditingController(text: widget.item.roomName ?? '');
  late final _qty = TextEditingController(text: '${widget.item.quantity}');
  late final _value = TextEditingController(text: widget.item.declaredValue > 0 ? numText(widget.item.declaredValue) : '');

  @override
  void dispose() {
    disposeLater(() {
      _name.dispose();
      _room.dispose();
      _qty.dispose();
      _value.dispose();
    });
    super.dispose();
  }

  void _done() {
    final name = _name.text.trim();
    final qty = int.tryParse(_qty.text.trim()) ?? 0;
    if (name.isEmpty) return AppSnackbar.error('Enter the item name'.tr);
    if (qty < 1) return AppSnackbar.error('Enter the quantity'.tr);
    Navigator.of(context).pop(DeclarationItem(
      roomName: _room.text.trim().isEmpty ? null : _room.text.trim(),
      itemName: name,
      quantity: qty,
      declaredValue: double.tryParse(_value.text.trim()) ?? 0,
      condition: widget.item.condition,
      conditionLabel: widget.item.conditionLabel,
      remarks: widget.item.remarks,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 16),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        AppTextField(label: 'Item'.tr, controller: _name, required: true),
        const SizedBox(height: 12),
        AppTextField(label: 'Room'.tr, controller: _room, optional: true),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: AppTextField(label: 'Quantity'.tr, controller: _qty, required: true, digitsOnly: true)),
          const SizedBox(width: 10),
          Expanded(child: AppTextField(label: 'Value of one piece (₹)'.tr, controller: _value, optional: true, decimal: true)),
        ]),
        const SizedBox(height: 16),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.primary, minimumSize: const Size.fromHeight(48)),
          onPressed: _done,
          child: Text('Done'.tr),
        ),
      ]),
    );
  }
}
