import 'dart:io';

import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/util/close_screen.dart';
import 'package:cargo_setu/widgets/app_dropdown.dart';
import 'package:cargo_setu/widgets/app_form.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/lr_model.dart';
import '../services/lr_api.dart';
import '../widgets/signature_pad.dart';

/// Proof of delivery: who received the goods, their condition, a photo and the receiver's signature.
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
  bool _saving = false;

  OptionController get _opt => OptionController.to;

  @override
  void initState() {
    super.initState();
    _receivedBy.text = widget.lr.consignee.name ?? '';
    _phone.text = widget.lr.consignee.phone ?? '';
    _opt.load([OptionLists.podCondition]).then((_) {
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

  bool get _needsRemarks => _opt.find(OptionLists.podCondition, _condition ?? '')?.metaBool('needsRemarks') ?? false;

  Future<void> _takePhoto(ImageSource source) async {
    try {
      final picked = await ImagePicker().pickImage(source: source, maxWidth: 1600, maxHeight: 1600, imageQuality: 80);
      if (picked != null) setState(() => _photo = File(picked.path));
    } catch (_) {
      AppSnackbar.error('Could not open the camera.');
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    final receivedBy = _receivedBy.text.trim();
    final remarks = _remarks.text.trim();
    if (receivedBy.isEmpty) {
      AppSnackbar.error('Enter who received the goods.');
      return;
    }
    if (_condition == null) {
      AppSnackbar.error('Pick the condition of the goods.');
      return;
    }
    if (_needsRemarks && remarks.isEmpty) {
      AppSnackbar.error('Describe the damage or shortage in the remarks.');
      return;
    }
    setState(() => _saving = true);
    try {
      final png = await _signature.toPng();
      final lr = await _api.recordPod(
        widget.lr.uuid!,
        receivedBy: receivedBy,
        receiverPhone: _phone.text.trim().isEmpty ? null : _phone.text.trim(),
        condition: _condition!,
        remarks: remarks.isEmpty ? null : remarks,
        photoPath: _photo?.path,
        signaturePng: png,
      );
      closeScreen(lr);
      AppSnackbar.success('Delivery recorded');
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
        title: Text('Deliver ${widget.lr.displayNo}',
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
            label: const Text('Mark delivered'),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          AppFormSection(
            icon: Icons.person_pin_circle_outlined,
            title: 'Received by',
            subtitle: '${widget.lr.consignee.name ?? 'Consignee'}, ${widget.lr.toCity ?? ''}',
            step: 1,
            children: [
              AppTextField(label: 'Receiver name', controller: _receivedBy, required: true, icon: Icons.badge_outlined),
              const SizedBox(height: 12),
              AppTextField(label: 'Receiver phone', controller: _phone, optional: true, keyboardType: TextInputType.phone),
            ],
          ),
          const SizedBox(height: 12),
          AppFormSection(
            icon: Icons.inventory_outlined,
            title: 'Condition',
            subtitle: '${widget.lr.totalPackages ?? 0} packages booked',
            step: 2,
            children: [
              AppDropdown<String>(
                label: 'Goods condition',
                items: conditions,
                value: _condition,
                required: true,
                onChanged: (v) => setState(() => _condition = v),
              ),
              const SizedBox(height: 12),
              AppTextField(
                label: _needsRemarks ? 'Remarks (what is damaged or short)' : 'Remarks',
                controller: _remarks,
                required: _needsRemarks,
                optional: !_needsRemarks,
                maxLines: 3,
              ),
            ],
          ),
          const SizedBox(height: 12),
          AppFormSection(
            icon: Icons.photo_camera_outlined,
            title: 'Photo',
            subtitle: 'Signed LR copy or the delivered goods',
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
                      tooltip: 'Remove photo',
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
                    label: Text(_photo == null ? 'Take photo' : 'Retake'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _takePhoto(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Gallery'),
                  ),
                ),
              ]),
            ],
          ),
          const SizedBox(height: 12),
          AppFormSection(
            icon: Icons.draw_outlined,
            title: 'Signature',
            subtitle: 'Receiver signs with a finger',
            step: 4,
            trailing: TextButton(onPressed: _signature.clear, child: const Text('Clear')),
            children: [SignaturePad(controller: _signature)],
          ),
        ],
      ),
    );
  }
}
