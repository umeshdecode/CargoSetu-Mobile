import 'dart:async';

import 'package:cargo_setu/invoice/widgets/invoice_widgets.dart' show DateBox;
import 'package:cargo_setu/lr/widgets/lr_widgets.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/util/dispose_later.dart';
import 'package:cargo_setu/vehicle_management/models/driver_model.dart';
import 'package:cargo_setu/vehicle_management/models/vehicle_model.dart';
import 'package:cargo_setu/vehicle_management/services/vehicle_service.dart';
import 'package:cargo_setu/widgets/app_dropdown.dart';
import 'package:cargo_setu/widgets/app_form.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../g6_api.dart';
import '../g6_models.dart';
import '../g6_widgets.dart';

/// Delivery run sheets: many LRs on one vehicle for local delivery. Open ones first.
class RunSheetListScreen extends StatefulWidget {
  const RunSheetListScreen({super.key});

  @override
  State<RunSheetListScreen> createState() => _RunSheetListScreenState();
}

class _RunSheetListScreenState extends State<RunSheetListScreen> {
  final _api = G6Api();
  final List<RunSheet> _items = [];
  String _status = 'OPEN';
  int _page = 0;
  int _pages = 1;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    OptionController.to.load(OptionLists.g6).then((_) {
      if (mounted) setState(() {});
    });
    _load();
  }

  Future<void> _load({bool more = false}) async {
    if (_loading || (more && _page + 1 >= _pages)) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final p = await _api.runSheets(status: _status, page: more ? _page + 1 : 0);
      if (!mounted) return;
      setState(() {
        if (!more) _items.clear();
        _items.addAll(p.items);
        _page = more ? _page + 1 : 0;
        _pages = p.totalPages;
      });
    } catch (e) {
      if (mounted) setState(() => _error = G6Api.messageOf(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _open(Widget screen) async {
    await Get.to(() => screen);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final filters = {'OPEN': 'Open'.tr, 'CLOSED': 'Closed'.tr, 'CANCELLED': 'Cancelled'.tr, '': 'All'.tr};
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: g6AppBar('Delivery run sheets'.tr),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: () => _open(const RunSheetFormScreen()),
        icon: const Icon(Icons.add),
        label: Text('New run sheet'.tr),
      ),
      body: Column(children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Row(children: [
            for (final f in filters.entries)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text(f.value),
                  selected: _status == f.key,
                  onSelected: (_) {
                    setState(() => _status = f.key);
                    _load();
                  },
                ),
              ),
          ]),
        ),
        Expanded(
          child: _items.isEmpty
              ? (_loading || _error != null
                  ? loadingOrError(_error, _load)
                  : Center(
                      child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text('No run sheets yet. Put the LRs going out for local delivery on one sheet.'.tr,
                          textAlign: TextAlign.center, style: const TextStyle(color: AppColors.onSurfaceVariant)),
                    )))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: NotificationListener<ScrollNotification>(
                    onNotification: (n) {
                      if (n.metrics.pixels >= n.metrics.maxScrollExtent - 200) _load(more: true);
                      return false;
                    },
                    child: ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
                      itemCount: _items.length,
                      itemBuilder: (_, i) {
                        final r = _items[i];
                        return Card(
                          color: Colors.white,
                          elevation: 0,
                          margin: const EdgeInsets.only(bottom: 8),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                            child: DocRow(
                              title: '${r.displayNo} · ${r.vehicleNo ?? ''}',
                              subtitle: [
                                formatDay(r.runDate),
                                r.driverName,
                                '@n LRs, @d delivered'.trParams({'n': '${r.stops.isEmpty ? r.delivered + r.pending : r.stops.length}', 'd': '${r.delivered}'}),
                              ].whereType<String>().join(' · '),
                              amount: r.totalToCollect > 0 ? formatInr(r.totalToCollect) : null,
                              badge: StatusChip(_statusLabel(r.status), _statusColor(r.status)),
                              struck: r.status == 'CANCELLED',
                              onTap: () => _open(RunSheetScreen(uuid: r.uuid!)),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
        ),
      ]),
    );
  }
}

String _statusLabel(String s) => switch (s) { 'OPEN' => 'Open'.tr, 'CLOSED' => 'Closed'.tr, _ => 'Cancelled'.tr };
Color _statusColor(String s) => switch (s) { 'OPEN' => const Color(0xFF2563EB), 'CLOSED' => const Color(0xFF15803D), _ => const Color(0xFF6B7280) };

/// New run sheet: date, vehicle, driver, start km, area, and the LRs to deliver.
class RunSheetFormScreen extends StatefulWidget {
  const RunSheetFormScreen({super.key});

  @override
  State<RunSheetFormScreen> createState() => _RunSheetFormScreenState();
}

class _RunSheetFormScreenState extends State<RunSheetFormScreen> {
  final _api = G6Api();
  final _vehicleNo = TextEditingController();
  final _driverName = TextEditingController();
  final _driverPhone = TextEditingController();
  final _startKm = TextEditingController();
  final _area = TextEditingController();
  final _remarks = TextEditingController();
  final _search = TextEditingController();
  DateTime _date = DateTime.now();
  List<VehicleModel> _vehicles = const [];
  List<DriverModel> _drivers = const [];
  int? _vehicleId;
  int? _driverId;
  List<RunSheetCandidate>? _candidates;
  final Set<String> _picked = {};
  String? _error;
  bool _saving = false;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _loadCandidates();
    final v = VehicleService();
    v.getVehicles().then((l) => mounted ? setState(() => _vehicles = l) : null).catchError((_) => null);
    v.getDrivers().then((l) => mounted ? setState(() => _drivers = l) : null).catchError((_) => null);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    disposeLater(() {
      _vehicleNo.dispose();
      _driverName.dispose();
      _driverPhone.dispose();
      _startKm.dispose();
      _area.dispose();
      _remarks.dispose();
      _search.dispose();
    });
    super.dispose();
  }

  Future<void> _loadCandidates() async {
    try {
      final c = await _api.runSheetCandidates(query: _search.text);
      if (mounted) {
        setState(() {
          _candidates = c;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = G6Api.messageOf(e));
    }
  }

  double get _toCollect =>
      (_candidates ?? const <RunSheetCandidate>[]).where((c) => _picked.contains(c.lrUuid)).fold(0, (s, c) => s + c.toCollect);

  Future<void> _save() async {
    if (_saving) return;
    if (_picked.isEmpty) return AppSnackbar.error('Pick at least one LR.'.tr);
    if (_vehicleId == null && _vehicleNo.text.trim().isEmpty) return AppSnackbar.error('Choose or enter the vehicle.'.tr);
    setState(() => _saving = true);
    try {
      final r = await _api.createRunSheet({
        'runDate': apiDay(_date),
        'vehicleId': _vehicleId,
        'vehicleNo': _vehicleId == null ? _vehicleNo.text.trim() : null,
        'driverId': _driverId,
        'driverName': _driverId == null ? _driverName.text.trim() : null,
        'driverPhone': _driverId == null ? _driverPhone.text.trim() : null,
        'startKm': int.tryParse(_startKm.text.trim()),
        'area': _area.text.trim(),
        'remarks': _remarks.text.trim(),
        'lrUuids': _picked.toList(),
      });
      AppSnackbar.success('Run sheet saved'.tr);
      Get.off(() => RunSheetScreen(uuid: r.uuid!));
    } catch (e) {
      AppSnackbar.error(G6Api.messageOf(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = _candidates;
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: g6AppBar('New run sheet'.tr),
      bottomNavigationBar: bottomButton(
        label: _picked.isEmpty
            ? 'Save run sheet'.tr
            : 'Save with @n LRs'.trParams({'n': '${_picked.length}'}),
        icon: Icons.check,
        busy: _saving,
        onPressed: _save,
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
        AppFormSection(icon: Icons.local_shipping_outlined, title: 'Vehicle and driver'.tr, step: 1, children: [
          DateBox(label: 'Date'.tr, value: _date, onPicked: (d) => setState(() => _date = d)),
          const SizedBox(height: 12),
          if (_vehicles.isNotEmpty)
            AppDropdown<int>(
              label: 'Vehicle'.tr,
              items: [for (final v in _vehicles) if (v.id != null) AppDropdownItem(value: v.id!, label: v.registrationNumber, subtitle: v.model)],
              value: _vehicleId,
              clearable: true,
              optional: true,
              onChanged: (v) => setState(() => _vehicleId = v),
            ),
          if (_vehicleId == null) ...[
            const SizedBox(height: 12),
            AppTextField(label: 'Vehicle number'.tr, controller: _vehicleNo, upperCase: true, optional: _vehicles.isNotEmpty),
          ],
          const SizedBox(height: 12),
          if (_drivers.isNotEmpty)
            AppDropdown<int>(
              label: 'Driver'.tr,
              items: [for (final d in _drivers) if (d.id != null) AppDropdownItem(value: d.id!, label: d.name, subtitle: d.phoneNumber)],
              value: _driverId,
              clearable: true,
              optional: true,
              onChanged: (v) => setState(() => _driverId = v),
            ),
          if (_driverId == null) ...[
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: AppTextField(label: 'Driver name'.tr, controller: _driverName, optional: true)),
              const SizedBox(width: 10),
              Expanded(child: AppTextField(label: 'Driver phone'.tr, controller: _driverPhone, optional: true, keyboardType: TextInputType.phone)),
            ]),
          ],
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: AppTextField(label: 'Start km'.tr, controller: _startKm, optional: true, digitsOnly: true)),
            const SizedBox(width: 10),
            Expanded(child: AppTextField(label: 'Area / route'.tr, controller: _area, optional: true)),
          ]),
        ]),
        const SizedBox(height: 12),
        AppFormSection(
          icon: Icons.description_outlined,
          title: 'LRs to deliver'.tr,
          subtitle: _picked.isEmpty
              ? 'Booked or in-transit LRs not on another open sheet'.tr
              : '@n picked · to collect @amount'.trParams({'n': '${_picked.length}', 'amount': formatInr(_toCollect)}),
          step: 2,
          children: [
            AppTextField(
              label: 'Search LR, consignee or city'.tr,
              controller: _search,
              optional: true,
              onChanged: (_) {
                _debounce?.cancel();
                _debounce = Timer(const Duration(milliseconds: 400), _loadCandidates);
              },
            ),
            const SizedBox(height: 8),
            if (list == null) loadingOrError(_error, _loadCandidates),
            if (list != null && list.isEmpty)
              Text('No LRs waiting for delivery.'.tr, style: const TextStyle(color: AppColors.onSurfaceVariant)),
            if (list != null)
              for (final c in list)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  value: _picked.contains(c.lrUuid),
                  onChanged: (v) => setState(() => v == true ? _picked.add(c.lrUuid) : _picked.remove(c.lrUuid)),
                  title: Text('${c.lrNo ?? '-'} · ${c.consigneeName ?? ''}', style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(
                    [c.toCity, if (c.packages != null) '@n packages'.trParams({'n': '${c.packages}'}), if (c.toCollect > 0) '${'To collect'.tr} ${formatInr(c.toCollect)}']
                        .whereType<String>()
                        .join(' · '),
                  ),
                ),
          ],
        ),
        const SizedBox(height: 12),
        AppTextField(label: 'Remarks'.tr, controller: _remarks, optional: true, maxLines: 2),
      ]),
    );
  }
}

/// One run sheet: stops with what happened at each, close at the end of the day, PDF.
class RunSheetScreen extends StatefulWidget {
  final String uuid;
  const RunSheetScreen({super.key, required this.uuid});

  @override
  State<RunSheetScreen> createState() => _RunSheetScreenState();
}

class _RunSheetScreenState extends State<RunSheetScreen> {
  final _api = G6Api();
  final _opt = OptionController.to;
  RunSheet? _r;
  String? _error;
  bool _busy = false;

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
      final r = await _api.runSheet(widget.uuid);
      if (mounted) setState(() => _r = r);
    } catch (e) {
      if (mounted) setState(() => _error = G6Api.messageOf(e));
    }
  }

  Future<void> _report(RunSheetStop s) async {
    final saved = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (_) => _StopSheet(stop: s),
    );
    if (saved == null) return;
    try {
      final r = await _api.reportStops(widget.uuid, [saved]);
      if (mounted) setState(() => _r = r);
    } catch (e) {
      AppSnackbar.error(G6Api.messageOf(e));
    }
  }

  Future<void> _close() async {
    final r = _r!;
    if (r.stops.any((s) => s.isPending)) return AppSnackbar.error('Report every stop before closing.'.tr);
    final km = TextEditingController();
    bool mark = true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text('Close run sheet'.tr),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: km, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: 'End km'.tr)),
            const SizedBox(height: 8),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: mark,
              onChanged: (v) => set(() => mark = v ?? true),
              title: Text('Mark delivered LRs as delivered (POD)'.tr, style: const TextStyle(fontSize: 14)),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text('Back'.tr)),
            TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text('Close sheet'.tr)),
          ],
        ),
      ),
    );
    final endKm = int.tryParse(km.text.trim());
    Future<void>.delayed(const Duration(milliseconds: 800), km.dispose);
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      final closed = await _api.closeRunSheet(widget.uuid, endKm: endKm, markLrsDelivered: mark);
      if (mounted) setState(() => _r = closed);
      AppSnackbar.success('Run sheet closed'.tr);
    } catch (e) {
      AppSnackbar.error(G6Api.messageOf(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancel() async {
    final note = await askNote(context, title: 'Cancel run sheet'.tr, okLabel: 'Cancel it'.tr);
    if (note == null) return;
    try {
      final r = await _api.cancelRunSheet(widget.uuid, note);
      if (mounted) setState(() => _r = r);
    } catch (e) {
      AppSnackbar.error(G6Api.messageOf(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = _r;
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: g6AppBar(r?.displayNo ?? 'Run sheet'.tr, subtitle: r?.vehicleNo, actions: [
        if (r != null)
          IconButton(
            tooltip: 'PDF'.tr,
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: () => pdfFlow(context,
                title: 'Run sheet PDF'.tr,
                fetch: () => _api.runSheetPdf(widget.uuid),
                fileName: 'Run_sheet_${r.displayNo}',
                phone: r.driverPhone,
                text: 'Run sheet @no: @n LRs, vehicle @vehicle'.trParams({'no': r.displayNo, 'n': '${r.stops.length}', 'vehicle': r.vehicleNo ?? '-'})),
          ),
        if (r != null && r.isOpen) IconButton(tooltip: 'Cancel run sheet'.tr, onPressed: _cancel, icon: const Icon(Icons.block)),
      ]),
      bottomNavigationBar: r != null && r.isOpen
          ? bottomButton(label: 'Close run sheet'.tr, icon: Icons.flag_outlined, busy: _busy, onPressed: _close)
          : null,
      body: r == null
          ? loadingOrError(_error, _load)
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
                if (r.status == 'CANCELLED')
                  LrCard(title: 'Cancelled'.tr, icon: Icons.block, children: [if (r.cancelNote != null) Text(r.cancelNote!)]),
                LrCard(
                  title: 'Run'.tr,
                  icon: Icons.local_shipping_outlined,
                  trailing: StatusChip(_statusLabel(r.status), _statusColor(r.status)),
                  children: [
                    InfoLine('Date'.tr, formatDay(r.runDate)),
                    InfoLine('Vehicle'.tr, r.vehicleNo, bold: true),
                    InfoLine('Driver'.tr, [r.driverName, r.driverPhone].whereType<String>().join(' · ')),
                    InfoLine('Area / route'.tr, r.area),
                    InfoLine('Km'.tr, [r.startKm, r.endKm].map((e) => e?.toString() ?? '-').join(' → ')),
                    InfoLine('To collect'.tr, formatInr(r.totalToCollect)),
                    InfoLine('Collected'.tr, formatInr(r.totalCollected), bold: true),
                  ],
                ),
                LrCard(
                  title: 'Stops'.tr,
                  icon: Icons.place_outlined,
                  trailing: Text('@d of @n done'.trParams({'d': '${r.stops.length - r.pending}', 'n': '${r.stops.length}'}),
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  children: [
                    for (final s in r.stops)
                      InkWell(
                        onTap: r.isOpen ? () => _report(s) : null,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text('${s.lrNo ?? '-'} · ${s.consigneeName ?? ''}', style: const TextStyle(fontWeight: FontWeight.w700)),
                                if (s.address != null) Text(s.address!, style: const TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant)),
                                Text(
                                  [
                                    if (s.packages != null) '@n packages'.trParams({'n': '${s.packages}'}),
                                    if (s.toCollect > 0) '${'To collect'.tr} ${formatInr(s.toCollect)}',
                                    if (s.collected != null && s.collected! > 0) '${'Collected'.tr} ${formatInr(s.collected)}',
                                    s.receivedBy,
                                    s.note,
                                  ].whereType<String>().join(' · '),
                                  style: const TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant),
                                ),
                              ]),
                            ),
                            StatusChip(s.resultLabel ?? _opt.labelOf(OptionLists.runSheetResult, s.result ?? 'PENDING'),
                                hexColor(s.resultColor, fallback: optionColor(OptionLists.runSheetResult, s.result ?? 'PENDING'))),
                          ]),
                        ),
                      ),
                    if (r.isOpen)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text('Tap a stop to report what happened.'.tr,
                            style: const TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant)),
                      ),
                  ],
                ),
                if ((r.remarks ?? '').isNotEmpty) LrCard(title: 'Remarks'.tr, icon: Icons.notes_outlined, children: [Text(r.remarks!)]),
              ]),
            ),
    );
  }
}

/// Report one stop: result (RUN_SHEET_RESULT), cash collected, received by, note.
class _StopSheet extends StatefulWidget {
  final RunSheetStop stop;
  const _StopSheet({required this.stop});

  @override
  State<_StopSheet> createState() => _StopSheetState();
}

class _StopSheetState extends State<_StopSheet> {
  final _opt = OptionController.to;
  late String? _result = widget.stop.isPending ? null : widget.stop.result;
  late final _collected = TextEditingController(
      text: widget.stop.collected != null ? numText(widget.stop.collected) : (widget.stop.toCollect > 0 ? numText(widget.stop.toCollect) : ''));
  late final _receivedBy = TextEditingController(text: widget.stop.receivedBy ?? widget.stop.consigneeName ?? '');
  late final _note = TextEditingController(text: widget.stop.note ?? '');

  @override
  void dispose() {
    disposeLater(() {
      _collected.dispose();
      _receivedBy.dispose();
      _note.dispose();
    });
    super.dispose();
  }

  OptionItem? get _picked => _opt.find(OptionLists.runSheetResult, _result);

  void _done() {
    if (_result == null) return AppSnackbar.error('Choose what happened.'.tr);
    final needsNote = _picked?.metaBool('needsNote') ?? false;
    if (needsNote && _note.text.trim().isEmpty) return AppSnackbar.error('Write a note for this result.'.tr);
    final delivered = _picked?.metaBool('delivered') ?? false;
    Navigator.of(context).pop({
      'stopId': widget.stop.stopId,
      'result': _result,
      'collected': delivered ? double.tryParse(_collected.text.trim()) : null,
      'receivedBy': delivered ? _receivedBy.text.trim() : null,
      'note': _note.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    final delivered = _picked?.metaBool('delivered') ?? false;
    final needsNote = _picked?.metaBool('needsNote') ?? false;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 16),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${widget.stop.lrNo ?? ''} · ${widget.stop.consigneeName ?? ''}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 12),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final o in _opt.list(OptionLists.runSheetResult).where((o) => o.code != 'PENDING'))
              ChoiceChip(label: Text(o.label), selected: _result == o.code, onSelected: (_) => setState(() => _result = o.code)),
          ]),
          if (delivered) ...[
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: AppTextField(label: 'Cash collected (₹)'.tr, controller: _collected, optional: true, decimal: true)),
              const SizedBox(width: 10),
              Expanded(child: AppTextField(label: 'Received by'.tr, controller: _receivedBy, optional: true)),
            ]),
          ],
          const SizedBox(height: 12),
          AppTextField(label: 'Note'.tr, controller: _note, required: needsNote, optional: !needsNote, maxLines: 2),
          const SizedBox(height: 16),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary, minimumSize: const Size.fromHeight(48)),
            onPressed: _done,
            child: Text('Save'.tr),
          ),
        ]),
      ),
    );
  }
}
