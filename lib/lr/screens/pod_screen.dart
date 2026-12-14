import 'dart:io';

import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/util/close_screen.dart';
import 'package:cargo_setu/widgets/app_dropdown.dart';
import 'package:cargo_setu/widgets/app_form.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

import '../models/delivery_receipt_model.dart';
import '../models/lr_model.dart';
import '../services/lr_api.dart';
import '../widgets/lr_widgets.dart' show statusColor;
import '../widgets/signature_pad.dart';

/// Proof of delivery: who received the goods, their condition, shortage / damage per item, a photo
/// and the receiver's signature. Saving records the POD and makes the numbered delivery receipt.
/// Returns the delivered LR.
class PodScreen extends StatefulWidget {
  final LrModel lr;
  const PodScreen({super.key, required this.lr});

  @override
  State<PodScreen> createState() => _PodScreenState();
}

class _PodScreenState extends State<PodScreen> {
  final _api = LrApi();
  final _receivedBy = TextEditingController();
  final _phone = TextEditingController();
  final _remarks = TextEditingController();
  final _signature = SignatureController();
  String? _condition;
  File? _photo;

  /// Shortage / damage lines (DAMAGE_TYPE). Empty when everything arrived fine.
  final List<DeliveryItem> _items = [];
  bool _saving = false;

  OptionController get _opt => OptionController.to;

  @override
  void initState() {
    super.initState();
    _receivedBy.text = widget.lr.consignee.name ?? '';
    _phone.text = widget.lr.consignee.phone ?? '';
    _opt.load([OptionLists.podCondition, OptionLists.damageType]).then((_) {
      if (mounted) setState(() => _condition ??= _opt.defaultCode(OptionLists.podCondition));
    });
  }

  @override
  void dispose() {
    _receivedBy.dispose();
    _phone.dispose();
    _remarks.dispose();
    _signature.dispose();
    super.dispose();
  }

  /// Damage lines explain the damage themselves, so remarks are only required without them.
  bool get _needsRemarks =>
      _items.isEmpty && (_opt.find(OptionLists.podCondition, _condition ?? '')?.metaBool('needsRemarks') ?? false);

  /// With damage lines, picks the most serious POD condition that matches an item's damage type
  /// (e.g. DAMAGED), else the first condition that needs remarks.
  void _conditionForItems() {
    if (_items.isEmpty) return;
    final needing = _opt.list(OptionLists.podCondition).where((o) => o.metaBool('needsRemarks')).toList();
    if (needing.isEmpty) return;
    final damage = _items.map((i) => i.damageType).whereType<String>().toSet();
    final match = needing.reversed.where((o) => damage.contains(o.code)).firstOrNull;
    _condition = (match ?? needing.first).code;
  }

  Future<void> _editItem([int? index]) async {
    final item = await showModalBottomSheet<DeliveryItem>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => _DamageItemSheet(item: index == null ? null : _items[index]),
    );
    if (item == null) return;
    setState(() {
      if (index == null) {
        _items.add(item);
      } else {
        _items[index] = item;
      }
      _conditionForItems();
    });
  }

  Future<void> _takePhoto(ImageSource source) async {
    try {
      final picked = await ImagePicker().pickImage(source: source, maxWidth: 1600, maxHeight: 1600, imageQuality: 80);
      if (picked != null) setState(() => _photo = File(picked.path));
    } catch (_) {
      AppSnackbar.error('Could not open the camera.'.tr);
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    final receivedBy = _receivedBy.text.trim();
    final remarks = _remarks.text.trim();
    if (receivedBy.isEmpty) {
      AppSnackbar.error('Enter who received the goods.'.tr);
      return;
    }
    if (_condition == null) {
      AppSnackbar.error('Pick the condition of the goods.'.tr);
      return;
    }
    if (_needsRemarks && remarks.isEmpty) {
      AppSnackbar.error('Describe the damage or shortage in the remarks, or add the damaged items.'.tr);
      return;
    }
    setState(() => _saving = true);
    try {
      final png = await _signature.toPng();
      final receipt = await _api.createDeliveryReceipt(
        widget.lr.uuid!,
        receivedBy: receivedBy,
        receiverPhone: _phone.text.trim().isEmpty ? null : _phone.text.trim(),
        condition: _condition!,
        remarks: remarks.isEmpty ? null : remarks,
        items: _items,
        photoPath: _photo?.path,
        signaturePng: png,
      );
      final lr = await _api.get(widget.lr.uuid!).catchError((_) => widget.lr);
      closeScreen(lr);
      AppSnackbar.success('Delivery receipt @no saved'.trParams({'no': receipt.displayNo}));
    } catch (e) {
      AppSnackbar.error(LrApi.messageOf(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final conditions = [
      for (final o in _opt.list(OptionLists.podCondition)) AppDropdownItem(value: o.code, label: o.label),
    ];
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.primary),
        title: Text('Deliver @displayNo'.trParams({'displayNo': '${widget.lr.displayNo}'}),
            style: const TextStyle(color: AppColors.primary, fontSize: 18, fontWeight: FontWeight.w700)),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary, minimumSize: const Size.fromHeight(50)),
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.task_alt),
            label: Text('Mark delivered'.tr),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          AppFormSection(
            icon: Icons.person_pin_circle_outlined,
            title: 'Received by'.tr,
            subtitle: '${widget.lr.consignee.name ?? 'Consignee'}, ${widget.lr.toCity ?? ''}',
            step: 1,
            children: [
              AppTextField(label: 'Receiver name'.tr, controller: _receivedBy, required: true, icon: Icons.badge_outlined),
              const SizedBox(height: 12),
              AppTextField(label: 'Receiver phone'.tr, controller: _phone, optional: true, keyboardType: TextInputType.phone),
            ],
          ),
          const SizedBox(height: 12),
          AppFormSection(
            icon: Icons.inventory_outlined,
            title: 'Condition'.tr,
            subtitle: '@v packages booked'.trParams({'v': '${widget.lr.totalPackages ?? 0}'}),
            step: 2,
            children: [
              AppDropdown<String>(
                label: 'Goods condition'.tr,
                items: conditions,
                value: _condition,
                required: true,
                onChanged: (v) => setState(() => _condition = v),
              ),
              const SizedBox(height: 12),
              AppTextField(
                label: _needsRemarks ? 'Remarks (what is damaged or short)'.tr : 'Remarks'.tr,
                controller: _remarks,
                required: _needsRemarks,
                optional: !_needsRemarks,
                maxLines: 3,
              ),
            ],
          ),
          const SizedBox(height: 12),
          AppFormSection(
            icon: Icons.report_gmailerrorred_outlined,
            title: 'Shortage / damage'.tr,
            subtitle: _items.isEmpty
                ? 'Leave empty when everything arrived fine'.tr
                : '@n item(s) noted'.trParams({'n': '${_items.length}'}),
            children: [
              for (var i = 0; i < _items.length; i++) _itemTile(i),
              OutlinedButton.icon(
                onPressed: () => _editItem(),
                icon: const Icon(Icons.add),
                label: Text('Add damaged or short item'.tr),
              ),
            ],
          ),
          const SizedBox(height: 12),
          AppFormSection(
            icon: Icons.photo_camera_outlined,
            title: 'Photo'.tr,
            subtitle: 'Signed LR copy or the delivered goods'.tr,
            step: 3,
            children: [
              if (_photo != null)
                Stack(children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.file(_photo!, height: 200, width: double.infinity, fit: BoxFit.cover),
                  ),
                  Positioned(
                    right: 6,
                    top: 6,
                    child: IconButton.filledTonal(
                      tooltip: 'Remove photo'.tr,
                      onPressed: () => setState(() => _photo = null),
                      icon: const Icon(Icons.close),
                    ),
                  ),
                ]),
              if (_photo != null) const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _takePhoto(ImageSource.camera),
                    icon: const Icon(Icons.photo_camera),
                    label: Text(_photo == null ? 'Take photo'.tr : 'Retake'.tr),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _takePhoto(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: Text('Gallery'.tr),
                  ),
                ),
              ]),
            ],
          ),
          const SizedBox(height: 12),
          AppFormSection(
            icon: Icons.draw_outlined,
            title: 'Signature'.tr,
            subtitle: 'Receiver signs with a finger'.tr,
            step: 4,
            trailing: TextButton(onPressed: _signature.clear, child: Text('Clear'.tr)),
            children: [SignaturePad(controller: _signature)],
          ),
        ],
      ),
    );
  }


  Widget _itemTile(int i) {
    final item = _items[i];
    final opt = _opt.find(OptionLists.damageType, item.damageType ?? '');
    final color = statusColor(opt?.metaString('color'));
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      color: color.withValues(alpha: 0.06),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: color.withValues(alpha: 0.3))),
      child: ListTile(
        dense: true,
        onTap: () => _editItem(i),
        title: Text(item.description, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text([
          opt?.label ?? item.damageType ?? '',
          if (item.quantity != null) 'Qty @n'.trParams({'n': '${item.quantity}'}),
          if ((item.remark ?? '').isNotEmpty) item.remark!,
        ].join(' · ')),
        trailing: IconButton(
          tooltip: 'Remove'.tr,
          icon: const Icon(Icons.delete_outline),
          onPressed: () => setState(() => _items.removeAt(i)),
        ),
      ),
    );
  }
}

/// Adds or edits one shortage / damage line: what, damage type (DAMAGE_TYPE), how many, remark.
class _DamageItemSheet extends StatefulWidget {
  final DeliveryItem? item;
  const _DamageItemSheet({this.item});

  @override
  State<_DamageItemSheet> createState() => _DamageItemSheetState();
}

class _DamageItemSheetState extends State<_DamageItemSheet> {
  late final _description = TextEditingController(text: widget.item?.description ?? '');
  late final _quantity = TextEditingController(text: widget.item?.quantity?.toString() ?? '');
  late final _remark = TextEditingController(text: widget.item?.remark ?? '');
  late String? _type = widget.item?.damageType ?? OptionController.to.defaultCode(OptionLists.damageType);

  @override
  void dispose() {
    _description.dispose();
    _quantity.dispose();
    _remark.dispose();
    super.dispose();
  }

  bool get _needsRemark => OptionController.to.find(OptionLists.damageType, _type ?? '')?.metaBool('needsRemark') ?? false;

  void _done() {
    if (_description.text.trim().isEmpty) {
      AppSnackbar.error('Enter the item.'.tr);
      return;
    }
    if (_type == null) {
      AppSnackbar.error('Pick what is wrong with it.'.tr);
      return;
    }
    if (_needsRemark && _remark.text.trim().isEmpty) {
      AppSnackbar.error('Describe the problem in the remark.'.tr);
      return;
    }
    Navigator.of(context).pop(DeliveryItem(
      description: _description.text.trim(),
      damageType: _type,
      quantity: int.tryParse(_quantity.text.trim()),
      remark: _remark.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final types = OptionController.to.list(OptionLists.damageType);
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.item == null ? 'Add damaged or short item'.tr : 'Edit item'.tr,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          AppTextField(label: 'Item'.tr, controller: _description, required: true, icon: Icons.inventory_2_outlined),
          const SizedBox(height: 12),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final t in types)
              ChoiceChip(
                label: Text(t.label),
                selected: _type == t.code,
                onSelected: (_) => setState(() => _type = t.code),
              ),
          ]),
          const SizedBox(height: 12),
          AppTextField(label: 'Quantity'.tr, controller: _quantity, optional: true, keyboardType: TextInputType.number),
          const SizedBox(height: 12),
          AppTextField(
            label: _needsRemark ? 'Remark (required)'.tr : 'Remark'.tr,
            controller: _remark,
            required: _needsRemark,
            optional: !_needsRemark,
            maxLines: 2,
          ),
          const SizedBox(height: 16),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary, minimumSize: const Size.fromHeight(48)),
            onPressed: _done,
            child: Text('Done'.tr),
          ),
        ]),
      ),
    );
  }
}
