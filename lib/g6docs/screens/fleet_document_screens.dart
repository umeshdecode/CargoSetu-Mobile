import 'package:cargo_setu/invoice/widgets/invoice_widgets.dart' show DateBox, confirmDialog;
import 'package:cargo_setu/lr/widgets/lr_widgets.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/util/dispose_later.dart';
import 'package:cargo_setu/vehicle_management/models/vehicle_model.dart';
import 'package:cargo_setu/vehicle_management/services/vehicle_service.dart';
import 'package:cargo_setu/widgets/app_dropdown.dart';
import 'package:cargo_setu/widgets/app_form.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../g6_api.dart';
import '../g6_models.dart';
import '../g6_widgets.dart';

/// Fleet document expiry sheet: RC, insurance, permit, fitness, PUC and driver licences, worst first.
class FleetExpiryScreen extends StatefulWidget {
  const FleetExpiryScreen({super.key});

  @override
  State<FleetExpiryScreen> createState() => _FleetExpiryScreenState();
}

class _FleetExpiryScreenState extends State<FleetExpiryScreen> {
  final _api = G6Api();
  ExpirySheet? _sheet;
  String? _error;
  String _filter = '';

  @override
  void initState() {
    super.initState();
    OptionController.to.load(OptionLists.g6).then((_) {
      if (mounted) setState(() {});
    });
    _load();
  }

  Future<void> _load() async {
    try {
      final s = await _api.expirySheet();
      if (mounted) {
        setState(() {
          _sheet = s;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = G6Api.messageOf(e));
    }
  }

  Future<void> _open(ExpiryRow row) async {
    if (row.kind == 'DRIVER') return AppSnackbar.info('Update the licence date in the driver\'s details.'.tr);
    final screen = row.uuid != null
        ? FleetDocumentFormScreen(uuid: row.uuid)
        : FleetDocumentFormScreen(vehicleId: row.vehicleId, docType: row.docType);
    final saved = await Get.to<bool>(() => screen);
    if (saved == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final s = _sheet;
    final rows = s == null ? const <ExpiryRow>[] : s.rows.where((r) => _filter.isEmpty || r.state == _filter).toList();
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: g6AppBar('Fleet documents'.tr, actions: [
        IconButton(
          tooltip: 'PDF'.tr,
          icon: const Icon(Icons.picture_as_pdf_outlined),
          onPressed: () => pdfFlow(context,
              title: 'Expiry sheet PDF'.tr,
              fetch: () => _api.expirySheetPdf(),
              fileName: 'Fleet_expiry_sheet',
              text: 'Fleet document expiry sheet'.tr),
        ),
      ]),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: () async {
          final saved = await Get.to<bool>(() => const FleetDocumentFormScreen());
          if (saved == true) _load();
        },
        icon: const Icon(Icons.add),
        label: Text('Add document'.tr),
      ),
      body: s == null
          ? loadingOrError(_error, _load)
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 90), children: [
                Wrap(spacing: 6, runSpacing: 6, children: [
                  _chip('', 'All'.tr, s.rows.length, AppColors.primary),
                  _chip('EXPIRED', OptionController.to.labelOf(OptionLists.fleetDocState, 'EXPIRED'), s.expired, optionColor(OptionLists.fleetDocState, 'EXPIRED')),
                  _chip('DUE_SOON', OptionController.to.labelOf(OptionLists.fleetDocState, 'DUE_SOON'), s.dueSoon, optionColor(OptionLists.fleetDocState, 'DUE_SOON')),
                  _chip('MISSING', OptionController.to.labelOf(OptionLists.fleetDocState, 'MISSING'), s.missing, optionColor(OptionLists.fleetDocState, 'MISSING')),
                  _chip('VALID', OptionController.to.labelOf(OptionLists.fleetDocState, 'VALID'), s.valid, optionColor(OptionLists.fleetDocState, 'VALID')),
                ]),
                const SizedBox(height: 10),
                if (rows.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text('Nothing here. Add vehicles and their documents to track expiry dates.'.tr,
                        textAlign: TextAlign.center, style: const TextStyle(color: AppColors.onSurfaceVariant)),
                  ),
                for (final r in rows)
                  Card(
                    color: Colors.white,
                    elevation: 0,
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      onTap: () => _open(r),
                      leading: Icon(r.kind == 'DRIVER' ? Icons.badge_outlined : Icons.local_shipping_outlined, color: AppColors.primary),
                      title: Text('${r.owner} · ${r.docTypeLabel ?? r.docType ?? ''}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text([
                        r.docNo,
                        if (r.validTill != null) '${'Valid till'.tr} ${formatDay(r.validTill)}',
                        if (r.daysLeft != null && r.daysLeft! >= 0) '@n days left'.trParams({'n': '${r.daysLeft}'}),
                        if (r.daysLeft != null && r.daysLeft! < 0) '@n days ago'.trParams({'n': '${-r.daysLeft!}'}),
                      ].whereType<String>().join(' · ')),
                      trailing: StatusChip(r.stateLabel ?? r.state, hexColor(r.stateColor, fallback: optionColor(OptionLists.fleetDocState, r.state))),
                    ),
                  ),
              ]),
            ),
    );
  }

  Widget _chip(String code, String label, int n, Color color) => ChoiceChip(
        label: Text('$label ($n)'),
        selected: _filter == code,
        selectedColor: color.withValues(alpha: 0.15),
        onSelected: (_) => setState(() => _filter = code),
      );
}

/// Add or edit one fleet document, with a photo or PDF of it. Pops true when saved or deleted.
class FleetDocumentFormScreen extends StatefulWidget {
  final String? uuid;
  final int? vehicleId;
  final String? docType;
  const FleetDocumentFormScreen({super.key, this.uuid, this.vehicleId, this.docType});

  @override
  State<FleetDocumentFormScreen> createState() => _FleetDocumentFormScreenState();
}

class _FleetDocumentFormScreenState extends State<FleetDocumentFormScreen> {
  final _api = G6Api();
  final _opt = OptionController.to;
  final _docNo = TextEditingController();
  final _issuer = TextEditingController();
  final _amount = TextEditingController();
  final _remarks = TextEditingController();
  FleetDocument? _d;
  List<VehicleModel> _vehicles = const [];
  String? _filePath;
  String? _fileName;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _opt.load(OptionLists.g6).then((_) {
      if (mounted) setState(() => _d?.docType ??= _types.isEmpty ? null : _types.first.code);
    });
    VehicleService().getVehicles().then((l) => mounted ? setState(() => _vehicles = l) : null).catchError((_) => null);
    _load();
  }

  @override
  void dispose() {
    disposeLater(() {
      _docNo.dispose();
      _issuer.dispose();
      _amount.dispose();
      _remarks.dispose();
    });
    super.dispose();
  }

  List<OptionItem> get _types => _opt.list(OptionLists.fleetDocType).where((o) => !o.metaBool('driver')).toList();

  Future<void> _load() async {
    if (widget.uuid == null) {
      setState(() => _d = FleetDocument(vehicleId: widget.vehicleId, docType: widget.docType));
      return;
    }
    try {
      final d = await _api.fleetDocument(widget.uuid!);
      if (!mounted) return;
      _docNo.text = d.docNo ?? '';
      _issuer.text = d.issuer ?? '';
      _amount.text = d.amount == null ? '' : numText(d.amount);
      _remarks.text = d.remarks ?? '';
      setState(() => _d = d);
    } catch (e) {
      if (mounted) setState(() => _error = G6Api.messageOf(e));
    }
  }

  Future<void> _pickFile() async {
    final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png']);
    if (f == null || f.path == null) return;
    if (await f.length() > 8 * 1024 * 1024) return AppSnackbar.error('The file must be 8 MB or smaller.'.tr);
    setState(() {
      _filePath = f.path;
      _fileName = f.name;
    });
  }

  Future<void> _viewFile() async {
    final d = _d!;
    try {
      final bytes = await _api.fleetDocumentFile(d.uuid!);
      if ((d.fileType ?? '').contains('pdf')) {
        await openPdfBytes(bytes, '${safeFileName('${d.vehicleNo}-${d.docType}')}.pdf');
      } else if (mounted) {
        await showDialog<void>(context: context, builder: (_) => Dialog(child: InteractiveViewer(child: Image.memory(bytes))));
      }
    } catch (e) {
      AppSnackbar.error(G6Api.messageOf(e));
    }
  }

  Future<void> _save() async {
    final d = _d;
    if (d == null || _saving) return;
    if (d.vehicleId == null) return AppSnackbar.error('Choose the vehicle.'.tr);
    if (d.docType == null) return AppSnackbar.error('Choose the document type.'.tr);
    final expires = _opt.find(OptionLists.fleetDocType, d.docType)?.metaBool('expires') ?? false;
    if (expires && d.validTill == null) return AppSnackbar.error('Enter the valid till date.'.tr);
    d.docNo = _docNo.text.trim();
    d.issuer = _issuer.text.trim();
    d.amount = double.tryParse(_amount.text.trim());
    d.remarks = _remarks.text.trim();
    setState(() => _saving = true);
    try {
      await _api.saveFleetDocument(d, filePath: _filePath, fileName: _fileName);
      AppSnackbar.success('Document saved'.tr);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      AppSnackbar.error(G6Api.messageOf(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    if (!await confirmDialog(context, 'Delete document'.tr, 'Delete this document record?'.tr, okLabel: 'Delete'.tr)) return;
    try {
      await _api.deleteFleetDocument(widget.uuid!);
      AppSnackbar.success('Document deleted'.tr);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      AppSnackbar.error(G6Api.messageOf(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    final expires = d == null ? true : (_opt.find(OptionLists.fleetDocType, d.docType)?.metaBool('expires') ?? true);
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: g6AppBar(widget.uuid == null ? 'Add document'.tr : 'Edit document'.tr, actions: [
        if (widget.uuid != null) IconButton(tooltip: 'Delete'.tr, onPressed: _delete, icon: const Icon(Icons.delete_outline)),
      ]),
      bottomNavigationBar: d == null ? null : bottomButton(label: 'Save document'.tr, icon: Icons.check, busy: _saving, onPressed: _save),
      body: d == null
          ? loadingOrError(_error, _load)
          : ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
              AppFormSection(icon: Icons.description_outlined, title: 'Document'.tr, children: [
                AppDropdown<int>(
                  label: 'Vehicle'.tr,
                  required: true,
                  items: [
                    for (final v in _vehicles)
                      if (v.id != null) AppDropdownItem(value: v.id!, label: v.registrationNumber, subtitle: v.model),
                    if (d.vehicleId != null && _vehicles.every((v) => v.id != d.vehicleId))
                      AppDropdownItem(value: d.vehicleId!, label: d.vehicleNo ?? '#${d.vehicleId}'),
                  ],
                  value: d.vehicleId,
                  onChanged: (v) => setState(() => d.vehicleId = v),
                ),
                const SizedBox(height: 12),
                AppDropdown<String>(
                  label: 'Document type'.tr,
                  required: true,
                  items: [for (final t in _types) AppDropdownItem(value: t.code, label: t.label)],
                  value: d.docType,
                  onChanged: (v) => setState(() => d.docType = v),
                ),
                const SizedBox(height: 12),
                AppTextField(label: 'Document number'.tr, controller: _docNo, optional: true, upperCase: true),
                const SizedBox(height: 12),
                AppTextField(label: 'Issued by'.tr, controller: _issuer, optional: true, hintText: 'RTO, insurance company…'.tr),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: DateBox(
                        label: 'Issued on'.tr,
                        value: d.issuedOn,
                        first: DateTime(2000),
                        last: DateTime.now(),
                        onPicked: (v) => setState(() => d.issuedOn = v)),
                  ),
                  const SizedBox(width: 10),
                  if (expires)
                    Expanded(
                      child: DateBox(
                          label: 'Valid till'.tr,
                          value: d.validTill,
                          first: DateTime(2000),
                          last: DateTime(DateTime.now().year + 20),
                          onPicked: (v) => setState(() => d.validTill = v)),
                    ),
                ]),
                const SizedBox(height: 12),
                AppTextField(label: 'Amount paid (₹)'.tr, controller: _amount, optional: true, decimal: true),
                const SizedBox(height: 12),
                AppTextField(label: 'Remarks'.tr, controller: _remarks, optional: true, maxLines: 2),
              ]),
              const SizedBox(height: 12),
              AppFormSection(icon: Icons.attach_file, title: 'Photo or PDF'.tr, subtitle: 'Optional, up to 8 MB'.tr, children: [
                if (_fileName != null) Text(_fileName!, style: const TextStyle(fontWeight: FontWeight.w600)),
                Wrap(spacing: 8, children: [
                  OutlinedButton.icon(
                      onPressed: _pickFile,
                      icon: const Icon(Icons.upload_file),
                      label: Text(d.hasFile || _fileName != null ? 'Replace file'.tr : 'Attach file'.tr)),
                  if (d.hasFile && d.uuid != null && _fileName == null)
                    OutlinedButton.icon(onPressed: _viewFile, icon: const Icon(Icons.visibility_outlined), label: Text('View file'.tr)),
                ]),
              ]),
            ]),
    );
  }
}
