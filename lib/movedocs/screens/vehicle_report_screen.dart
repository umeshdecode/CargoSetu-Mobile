import 'dart:typed_data';

import 'package:cargo_setu/documents/linked_documents.dart';
import 'package:cargo_setu/invoice/widgets/invoice_widgets.dart' show PdfAction, showPdfSheet;
import 'package:cargo_setu/lr/widgets/lr_widgets.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../move_docs_api.dart';
import '../move_docs_model.dart';
import '../widgets/vehicle_diagram.dart';
import 'goods_declaration_screen.dart' show askCancelNote;

/// One saved vehicle condition report: details, damage marks, checklist, photos, PDF, cancel.
class VehicleReportScreen extends StatefulWidget {
  final String uuid;
  const VehicleReportScreen({super.key, required this.uuid});

  @override
  State<VehicleReportScreen> createState() => _VehicleReportScreenState();
}

class _VehicleReportScreenState extends State<VehicleReportScreen> {
  final _api = MoveDocsApi();
  final _opt = OptionController.to;
  final Map<String, Future<Uint8List>> _images = {};
  VehicleReport? _r;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _opt.load(OptionLists.moveDocs).then((_) {
      if (mounted) setState(() {});
    });
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await _api.vehicleReport(widget.uuid);
      if (mounted) setState(() => _r = r);
    } catch (e) {
      if (mounted) setState(() => _error = MoveDocsApi.messageOf(e));
    }
  }

  Future<Uint8List> _image(String which) => _images.putIfAbsent(which, () => _api.vehicleImage(widget.uuid, which));

  Future<void> _pdf() async {
    final r = _r;
    if (r == null || _busy) return;
    final picked = await showPdfSheet(context, title: 'Vehicle report PDF'.tr);
    if (picked == null) return;
    setState(() => _busy = true);
    try {
      final bytes = await _api.vehicleReportPdf(widget.uuid);
      final name = 'Vehicle_report_${safeFileName(r.displayNo)}.pdf';
      switch (picked.$1) {
        case PdfAction.preview:
          await openPdfBytes(bytes, name);
        case PdfAction.download:
          await downloadPdfBytes(bytes, name);
        case PdfAction.whatsapp:
          await sharePdfOnWhatsApp(bytes, name,
              phone: r.customerPhone,
              text: 'Vehicle condition report @no for @vehicle'.tr
                  .trParams({'no': r.displayNo, 'vehicle': r.registrationNo ?? r.makeModel ?? (r.vehicleTypeLabel ?? '')}));
      }
    } catch (e) {
      AppSnackbar.error(MoveDocsApi.messageOf(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancel() async {
    final note = await askCancelNote(context, 'Cancel report'.tr);
    if (note == null) return;
    try {
      final r = await _api.cancelVehicleReport(widget.uuid, note);
      if (mounted) setState(() => _r = r);
      AppSnackbar.success('Report cancelled'.tr);
    } catch (e) {
      AppSnackbar.error(MoveDocsApi.messageOf(e));
    }
  }

  Color _damageColor(String code) =>
      hexColor(_opt.find(OptionLists.vehicleDamageType, code)?.metaString('color'), fallback: AppColors.error);

  Color _resultColor(String code) =>
      hexColor(_opt.find(OptionLists.vehicleCheckResult, code)?.metaString('color'), fallback: AppColors.onSurfaceVariant);

  Widget _picture(String which, {double height = 110}) => FutureBuilder<Uint8List>(
        future: _image(which),
        builder: (context, snap) {
          if (snap.hasData) {
            return ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.memory(snap.data!, height: height, fit: BoxFit.cover),
            );
          }
          return Container(
            height: height,
            width: height,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: AppColors.surfaceContainer, borderRadius: BorderRadius.circular(8)),
            child: snap.hasError
                ? const Icon(Icons.broken_image_outlined, color: AppColors.onSurfaceVariant)
                : const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
          );
        },
      );

  @override
  Widget build(BuildContext context) {
    final r = _r;
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.primary),
        title: Text(r?.displayNo ?? 'Vehicle report'.tr,
            style: const TextStyle(color: AppColors.primary, fontSize: 18, fontWeight: FontWeight.w700)),
        actions: [
          if (r != null) IconButton(tooltip: 'PDF'.tr, onPressed: _busy ? null : _pdf, icon: const Icon(Icons.picture_as_pdf_outlined)),
          if (r != null && !r.isCancelled) IconButton(tooltip: 'Cancel report'.tr, onPressed: _cancel, icon: const Icon(Icons.block)),
        ],
      ),
      body: r == null
          ? Center(child: _error == null ? const CircularProgressIndicator() : Text(_error!, textAlign: TextAlign.center))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
                if (r.isCancelled) LrCard(title: 'Cancelled'.tr, icon: Icons.block, children: const []),
                LrCard(title: 'Vehicle'.tr, icon: Icons.directions_car_outlined, children: [
                  InfoLine('Stage'.tr, r.stageLabel, bold: true),
                  InfoLine('Type'.tr, r.vehicleTypeLabel),
                  InfoLine('Registration no.'.tr, r.registrationNo),
                  InfoLine('Make and model'.tr, r.makeModel),
                  InfoLine('Colour'.tr, r.colour),
                  InfoLine('Odometer (km)'.tr, r.odometerKm?.toString()),
                  InfoLine('Fuel'.tr, r.fuelLevelLabel),
                  InfoLine('Keys'.tr, r.keysCount?.toString()),
                  InfoLine('Date'.tr, formatDay(r.inspectedAt)),
                  InfoLine('Place'.tr, r.place),
                  if (r.lrNo != null) InfoLine('LR no.'.tr, r.lrNo),
                ]),
                LrCard(title: 'Damage marks'.tr, icon: Icons.ads_click, children: [
                  VehicleDiagram(
                    diagram: r.diagram,
                    marks: [
                      for (var i = 0; i < r.marks.length; i++)
                        DiagramMark(r.marks[i].x, r.marks[i].y, '${i + 1}', _damageColor(r.marks[i].damageType)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (r.marks.isEmpty) Text('No damage marked'.tr, style: const TextStyle(color: AppColors.onSurfaceVariant)),
                  for (var i = 0; i < r.marks.length; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text('${i + 1}. ${[r.marks[i].damageTypeLabel ?? r.marks[i].damageType, r.marks[i].note].whereType<String>().join(' · ')}'),
                    ),
                ]),
                LrCard(title: 'Checklist'.tr, icon: Icons.checklist, children: [
                  for (final c in r.checks)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(c.itemLabel ?? c.item),
                            if ((c.note ?? '').isNotEmpty)
                              Text(c.note!, style: const TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant)),
                          ]),
                        ),
                        Text(c.resultLabel ?? c.result, style: TextStyle(fontWeight: FontWeight.w700, color: _resultColor(c.result))),
                      ]),
                    ),
                ]),
                if (r.photoCount > 0)
                  LrCard(title: 'Photos'.tr, icon: Icons.photo_library_outlined, children: [
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (var i = 0; i < r.photoCount; i++)
                        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          _picture('$i'),
                          if (i < r.photoCaptions.length && (r.photoCaptions[i] ?? '').isNotEmpty)
                            SizedBox(width: 110, child: Text(r.photoCaptions[i]!, style: const TextStyle(fontSize: 11))),
                        ]),
                    ]),
                  ]),
                LrCard(title: 'Signatures'.tr, icon: Icons.draw_outlined, children: [
                  InfoLine('Customer'.tr, [r.customerName, r.customerSigned ? 'Signed'.tr : 'Not signed in the app'.tr].whereType<String>().join(' · ')),
                  if (r.customerSigned) Padding(padding: const EdgeInsets.only(bottom: 8), child: _picture('customer', height: 70)),
                  InfoLine('Staff'.tr, [r.staffName, r.staffSigned ? 'Signed'.tr : 'Not signed in the app'.tr].whereType<String>().join(' · ')),
                  if (r.staffSigned) _picture('staff', height: 70),
                ]),
                if ((r.remarks ?? '').isNotEmpty) LrCard(title: 'Remarks'.tr, icon: Icons.notes_outlined, children: [Text(r.remarks!)]),
                if (r.uuid != null) LinkedDocumentsCard(type: DocType.vehicleCondition, uuid: r.uuid!, refreshKey: r),
              ]),
            ),
    );
  }
}
