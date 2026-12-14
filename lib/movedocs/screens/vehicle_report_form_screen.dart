import 'dart:io';

import 'package:cargo_setu/lr/widgets/signature_pad.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/util/dispose_later.dart';
import 'package:cargo_setu/widgets/app_form.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

import '../move_docs_api.dart';
import '../move_docs_model.dart';
import '../widgets/vehicle_diagram.dart';
import 'vehicle_report_screen.dart';

/// New vehicle condition report for a car or bike in a move (or on an LR): details, checklist,
/// damage marks on the drawing, photos and both signatures.
class VehicleReportFormScreen extends StatefulWidget {
  final int? shiftingId;
  final String? lrUuid;
  const VehicleReportFormScreen({super.key, this.shiftingId, this.lrUuid});

  @override
  State<VehicleReportFormScreen> createState() => _VehicleReportFormScreenState();
}

class _VehicleReportFormScreenState extends State<VehicleReportFormScreen> {
  static const maxPhotos = 12;
  final _api = MoveDocsApi();
  final _opt = OptionController.to;
  final _reg = TextEditingController();
  final _make = TextEditingController();
  final _colour = TextEditingController();
  final _odometer = TextEditingController();
  final _keys = TextEditingController();
  final _place = TextEditingController();
  final _remarks = TextEditingController();
  final _customer = TextEditingController();
  final _staff = TextEditingController();
  final _customerSign = SignatureController();
  final _staffSign = SignatureController();
  final List<String> _photos = [];
  final Map<String, VehicleCheck> _checks = {};
  final List<VehicleMark> _marks = [];
  String? _type;
  String? _stage;
  String? _fuel;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _opt.load(OptionLists.moveDocs).then((_) {
      if (!mounted) return;
      setState(() {
        _type ??= _opt.defaultCode(OptionLists.movedVehicleType);
        _stage ??= _opt.defaultCode(OptionLists.vehicleReportStage);
        _fuel ??= _opt.defaultCode(OptionLists.fuelLevel);
      });
    });
  }

  @override
  void dispose() {
    _customerSign.dispose();
    _staffSign.dispose();
    disposeLater(() {
      for (final c in [_reg, _make, _colour, _odometer, _keys, _place, _remarks, _customer, _staff]) {
        c.dispose();
      }
    });
    super.dispose();
  }

  String get _diagram => _opt.find(OptionLists.movedVehicleType, _type ?? '')?.metaString('diagram') ?? 'CAR';

  /// Checklist items for the chosen vehicle type (meta "types"; none means every type).
  List<OptionItem> get _checkItems => _opt.list(OptionLists.vehicleChecklistItem).where((o) {
        final types = o.meta['types'];
        return types is! List || types.contains(_type);
      }).toList();

  String _result(String item) => _checks[item]?.result ?? _opt.defaultCode(OptionLists.vehicleCheckResult) ?? 'OK';

  Future<void> _setResult(OptionItem item, String result) async {
    final needsNote = _opt.find(OptionLists.vehicleCheckResult, result)?.metaBool('needsNote') ?? false;
    String? note = _checks[item.code]?.note;
    if (needsNote) {
      note = await _askText('What is wrong with the @item?'.trParams({'item': item.label}), note);
      if (note == null || note.trim().isEmpty) return;
    }
    setState(() => _checks[item.code] = VehicleCheck(item: item.code, result: result, note: needsNote ? note : null));
  }

  Future<String?> _askText(String title, String? initial) async {
    final c = TextEditingController(text: initial ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title, style: const TextStyle(fontSize: 16)),
        content: TextField(controller: c, autofocus: true, maxLines: 2),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text('Cancel'.tr)),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text('OK'.tr)),
        ],
      ),
    );
    final text = c.text;
    Future<void>.delayed(const Duration(milliseconds: 800), c.dispose);
    return ok == true ? text : null;
  }

  Future<void> _addMark(double x, double y) async {
    final mark = await showModalBottomSheet<VehicleMark>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      builder: (_) => _MarkSheet(x: x, y: y),
    );
    if (mark != null) setState(() => _marks.add(mark));
  }

  Future<void> _editMark(int i) async {
    final m = _marks[i];
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            title: Text('${i + 1}. ${_opt.find(OptionLists.vehicleDamageType, m.damageType)?.label ?? m.damageType}'),
            subtitle: m.note == null ? null : Text(m.note!),
          ),
          ListTile(
            leading: const Icon(Icons.delete_outline, color: Color(0xFFB91C1C)),
            title: Text('Remove mark'.tr),
            onTap: () => Navigator.of(ctx).pop('remove'),
          ),
        ]),
      ),
    );
    if (action == 'remove') setState(() => _marks.removeAt(i));
  }

  Future<void> _addPhoto(ImageSource source) async {
    if (_photos.length >= maxPhotos) return AppSnackbar.error('Add at most @n photos'.trParams({'n': '$maxPhotos'}));
    try {
      final picked = await ImagePicker().pickImage(source: source, maxWidth: 1600, maxHeight: 1600, imageQuality: 80);
      if (picked != null) setState(() => _photos.add(picked.path));
    } catch (e) {
      AppSnackbar.error('Could not open the camera'.tr);
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_reg.text.trim().isEmpty) return AppSnackbar.error('Enter the registration number.'.tr);
    final odo = _odometer.text.trim().isEmpty ? null : int.tryParse(_odometer.text.trim());
    if (_odometer.text.trim().isNotEmpty && odo == null) return AppSnackbar.error('Check the odometer reading.'.tr);
    final report = VehicleReport(
      shiftingId: widget.shiftingId,
      lrUuid: widget.lrUuid,
      stage: _stage,
      vehicleType: _type,
      makeModel: _make.text.trim(),
      registrationNo: _reg.text.trim(),
      colour: _colour.text.trim(),
      odometerKm: odo,
      fuelLevel: _fuel,
      keysCount: int.tryParse(_keys.text.trim()),
      place: _place.text.trim(),
      remarks: _remarks.text.trim(),
      customerName: _customer.text.trim(),
      staffName: _staff.text.trim(),
      checks: [
        for (final o in _checkItems) _checks[o.code] ?? VehicleCheck(item: o.code, result: _result(o.code)),
      ],
      marks: _marks,
    );
    setState(() => _saving = true);
    try {
      final saved = await _api.createVehicleReport(
        report,
        photoPaths: _photos,
        customerSignature: await _customerSign.toPng(),
        staffSignature: await _staffSign.toPng(),
      );
      AppSnackbar.success('Vehicle report saved'.tr);
      Get.off(() => VehicleReportScreen(uuid: saved.uuid!));
    } catch (e) {
      AppSnackbar.error(MoveDocsApi.messageOf(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _chips(String list, String? value, ValueChanged<String> onPick) => Wrap(spacing: 6, runSpacing: 6, children: [
        for (final o in _opt.list(list)) ChoiceChip(label: Text(o.label), selected: value == o.code, onSelected: (_) => onPick(o.code)),
      ]);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.primary),
        title: Text('Vehicle condition'.tr, style: const TextStyle(color: AppColors.primary, fontSize: 18, fontWeight: FontWeight.w700)),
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
            label: Text('Save report'.tr),
          ),
        ),
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
        AppFormSection(
          icon: Icons.directions_car_outlined,
          title: 'Vehicle'.tr,
          step: 1,
          children: [
            _chips(OptionLists.vehicleReportStage, _stage, (v) => setState(() => _stage = v)),
            const SizedBox(height: 8),
            _chips(OptionLists.movedVehicleType, _type, (v) => setState(() {
                  _type = v;
                  _marks.clear();
                })),
            const SizedBox(height: 12),
            AppTextField(label: 'Registration no.'.tr, controller: _reg, required: true, upperCase: true),
            const SizedBox(height: 12),
            AppTextField(label: 'Make and model'.tr, controller: _make, optional: true),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: AppTextField(label: 'Colour'.tr, controller: _colour, optional: true)),
              const SizedBox(width: 10),
              Expanded(child: AppTextField(label: 'Keys'.tr, controller: _keys, optional: true, digitsOnly: true)),
            ]),
            const SizedBox(height: 12),
            AppTextField(label: 'Odometer (km)'.tr, controller: _odometer, optional: true, digitsOnly: true),
            const SizedBox(height: 10),
            Text('Fuel'.tr, style: const TextStyle(fontSize: 12.5, color: AppColors.onSurfaceVariant)),
            const SizedBox(height: 6),
            _chips(OptionLists.fuelLevel, _fuel, (v) => setState(() => _fuel = v)),
          ],
        ),
        const SizedBox(height: 12),
        AppFormSection(
          icon: Icons.touch_app_outlined,
          title: 'Damage marks'.tr,
          subtitle: 'Tap the drawing where there is a scratch or dent'.tr,
          step: 2,
          children: [
            VehicleDiagram(
              diagram: _diagram,
              marks: [
                for (var i = 0; i < _marks.length; i++)
                  DiagramMark(_marks[i].x, _marks[i].y, '${i + 1}',
                      hexColor(_opt.find(OptionLists.vehicleDamageType, _marks[i].damageType)?.metaString('color'))),
              ],
              onTap: _addMark,
              onMarkTap: _editMark,
            ),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text('Rear'.tr, style: const TextStyle(fontSize: 11, color: AppColors.onSurfaceVariant)),
              Text('Front'.tr, style: const TextStyle(fontSize: 11, color: AppColors.onSurfaceVariant)),
            ]),
            for (var i = 0; i < _marks.length; i++)
              Text('${i + 1}. ${_opt.find(OptionLists.vehicleDamageType, _marks[i].damageType)?.label ?? ''}'
                  '${_marks[i].note == null ? '' : ' · ${_marks[i].note}'}',
                  style: const TextStyle(fontSize: 12.5)),
          ],
        ),
        const SizedBox(height: 12),
        AppFormSection(
          icon: Icons.checklist,
          title: 'Checklist'.tr,
          step: 3,
          children: [
            for (final item in _checkItems) _checkRow(item),
          ],
        ),
        const SizedBox(height: 12),
        AppFormSection(
          icon: Icons.photo_camera_outlined,
          title: 'Photos'.tr,
          subtitle: '@n of @max'.trParams({'n': '${_photos.length}', 'max': '$maxPhotos'}),
          step: 4,
          children: [
            if (_photos.isNotEmpty)
              SizedBox(
                height: 86,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _photos.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, i) => Stack(children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.file(File(_photos[i]), width: 86, height: 86, fit: BoxFit.cover),
                    ),
                    Positioned(
                      right: 0,
                      top: 0,
                      child: InkWell(
                        onTap: () => setState(() => _photos.removeAt(i)),
                        child: const CircleAvatar(radius: 11, backgroundColor: Colors.black54, child: Icon(Icons.close, size: 14, color: Colors.white)),
                      ),
                    ),
                  ]),
                ),
              ),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _addPhoto(ImageSource.camera),
                  icon: const Icon(Icons.photo_camera_outlined),
                  label: Text('Camera'.tr),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _addPhoto(ImageSource.gallery),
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
          title: 'Signatures'.tr,
          step: 5,
          children: [
            AppTextField(label: 'Place'.tr, controller: _place, optional: true),
            const SizedBox(height: 12),
            AppTextField(label: 'Remarks'.tr, controller: _remarks, optional: true, maxLines: 2),
            const SizedBox(height: 12),
            AppTextField(label: 'Customer name'.tr, controller: _customer, optional: true),
            const SizedBox(height: 8),
            _signLabel('Customer\'s signature'.tr, _customerSign),
            SignaturePad(controller: _customerSign),
            const SizedBox(height: 12),
            AppTextField(label: 'Checked by (our staff)'.tr, controller: _staff, optional: true),
            const SizedBox(height: 8),
            _signLabel('Staff signature'.tr, _staffSign),
            SignaturePad(controller: _staffSign),
          ],
        ),
      ]),
    );
  }

  Widget _signLabel(String text, SignatureController c) => Row(children: [
        Expanded(child: Text(text, style: const TextStyle(fontSize: 12.5, color: AppColors.onSurfaceVariant))),
        TextButton(onPressed: c.clear, child: Text('Clear'.tr)),
      ]);

  Widget _checkRow(OptionItem item) {
    final current = _result(item.code);
    final note = _checks[item.code]?.note;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(item.label, style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        Wrap(spacing: 6, runSpacing: 4, children: [
          for (final r in _opt.list(OptionLists.vehicleCheckResult))
            ChoiceChip(
              visualDensity: VisualDensity.compact,
              label: Text(r.label, style: const TextStyle(fontSize: 12)),
              selected: current == r.code,
              selectedColor: hexColor(r.metaString('color'), fallback: AppColors.primary).withValues(alpha: 0.18),
              onSelected: (_) => _setResult(item, r.code),
            ),
        ]),
        if (note != null) Text(note, style: const TextStyle(fontSize: 12, color: Color(0xFFB91C1C))),
      ]),
    );
  }
}

/// Pick the damage type for a mark and an optional note.
class _MarkSheet extends StatefulWidget {
  final double x;
  final double y;
  const _MarkSheet({required this.x, required this.y});

  @override
  State<_MarkSheet> createState() => _MarkSheetState();
}

class _MarkSheetState extends State<_MarkSheet> {
  final _opt = OptionController.to;
  final _note = TextEditingController();
  String? _type;

  @override
  void initState() {
    super.initState();
    _type = _opt.defaultCode(OptionLists.vehicleDamageType);
  }

  @override
  void dispose() {
    disposeLater(_note.dispose);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 16),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('What is here?'.tr, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.primary)),
        const SizedBox(height: 12),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final t in _opt.list(OptionLists.vehicleDamageType))
            ChoiceChip(label: Text(t.label), selected: _type == t.code, onSelected: (_) => setState(() => _type = t.code)),
        ]),
        const SizedBox(height: 12),
        AppTextField(label: 'Note'.tr, controller: _note, optional: true),
        const SizedBox(height: 16),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.primary, minimumSize: const Size.fromHeight(48)),
          onPressed: _type == null
              ? null
              : () => Navigator.of(context).pop(VehicleMark(
                    x: widget.x,
                    y: widget.y,
                    damageType: _type!,
                    note: _note.text.trim().isEmpty ? null : _note.text.trim(),
                  )),
          child: Text('Add mark'.tr),
        ),
      ]),
    );
  }
}
