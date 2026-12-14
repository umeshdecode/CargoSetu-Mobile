import 'package:cargo_setu/documents/linked_documents.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/voucher/screens/voucher_list_screen.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../models/lr_model.dart';
import '../services/lr_api.dart';
import '../widgets/lr_widgets.dart';
import 'challan_form_screen.dart';
import 'hire_slip_screen.dart';
import 'lr_detail_screen.dart';
import 'pod_screen.dart';
import 'trip_sheet_screen.dart';

/// One truck hire challan: the truck, driver, hire, its LRs with their POD state, and the
/// actions its status allows (edit, dispatch, arrive, PDF).
class ChallanDetailScreen extends StatefulWidget {
  final String uuid;
  const ChallanDetailScreen({super.key, required this.uuid});

  @override
  State<ChallanDetailScreen> createState() => _ChallanDetailScreenState();
}

class _ChallanDetailScreenState extends State<ChallanDetailScreen> {
  final _api = LrApi();
  ChallanModel? _c;
  String? _error;
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    OptionController.to.load(OptionLists.lr).then((_) {
      if (mounted) setState(() {});
    });
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final c = await _api.challan(widget.uuid);
      if (mounted) setState(() => _c = c);
    } catch (e) {
      if (mounted) setState(() => _error = LrApi.messageOf(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _run(Future<Object?> Function() action, {String? done}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (done != null) AppSnackbar.success(done);
      await _load();
    } catch (e) {
      AppSnackbar.error(LrApi.messageOf(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _confirm(String title, String message) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text('Cancel'.tr)),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('OK')),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _edit() async {
    final saved = await Get.to<ChallanModel>(() => ChallanFormScreen(uuid: widget.uuid));
    if (saved != null) _load();
  }

  Future<void> _dispatch() async {
    final ok = await _confirm('Dispatch truck'.tr,
        'The challan gets its number and all ${_c!.lrUuids.length} LRs on it move to In transit. You can\'t edit it after this.');
    if (ok) await _run(() => _api.dispatchChallan(widget.uuid), done: 'Truck dispatched'.tr);
  }

  Future<void> _arrive() async {
    final ok = await _confirm('Mark arrived'.tr, 'Use this when the truck reaches. Record each LR\'s delivery (POD) below.');
    if (ok) await _run(() => _api.arriveChallan(widget.uuid), done: 'Challan marked arrived'.tr);
  }

  Future<void> _delete() async {
    if (!await _confirm('Delete draft'.tr, 'This draft challan will be deleted. Its LRs stay booked.')) return;
    setState(() => _busy = true);
    try {
      await _api.deleteChallan(widget.uuid);
      AppSnackbar.success('Draft deleted'.tr);
      Get.back();
    } catch (e) {
      AppSnackbar.error(LrApi.messageOf(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pdf({bool whatsapp = false}) async {
    await _run(() async {
      final c = _c!;
      final bytes = await _api.challanPdf(widget.uuid);
      final name = 'Challan_${safeFileName(c.displayNo)}.pdf';
      if (whatsapp) {
        final to = c.vehicleSource == 'HIRED' && c.ownerPhone != null ? c.ownerPhone : c.driverPhone;
        await sharePdfOnWhatsApp(bytes, name,
            phone: to,
            text: 'Challan @displayNo: @vehicleNo, @route, @length LRs, @vA packages.'.trParams({'displayNo': '${c.displayNo}', 'vehicleNo': '${c.vehicleNo ?? ''}', 'route': '${c.route}', 'length': '${c.lrUuids.length}', 'vA': '${c.totalPackages ?? 0}'}));
      } else {
        await openPdfBytes(bytes, name);
      }
      return null;
    });
  }

  Future<void> _pod(LrModel lr) async {
    final done = await Get.to<LrModel>(() => PodScreen(lr: lr));
    if (done != null) _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.primary),
        title: Text(c?.displayNo ?? 'Challan'.tr,
            style: const TextStyle(color: AppColors.primary, fontSize: 18, fontWeight: FontWeight.w700)),
        actions: [
          if (c != null && c.isDraft) IconButton(tooltip: 'Edit'.tr, onPressed: _busy ? null : _edit, icon: const Icon(Icons.edit_outlined)),
          if (c != null && c.isDraft)
            IconButton(tooltip: 'Delete draft'.tr, onPressed: _busy ? null : _delete, icon: const Icon(Icons.delete_outline)),
        ],
      ),
      bottomNavigationBar: c == null ? null : _actions(c),
      body: _loading && c == null
          ? const Center(child: CircularProgressIndicator())
          : _error != null && c == null
              ? Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(_error!, textAlign: TextAlign.center),
                    TextButton(onPressed: _load, child: Text('Try again'.tr)),
                  ]),
                )
              : RefreshIndicator(onRefresh: _load, child: _body(c!)),
    );
  }

  Widget _actions(ChallanModel c) {
    final primary = switch (c.status) {
      ChallanStatus.draft => FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: AppColors.primary, minimumSize: const Size.fromHeight(48)),
          onPressed: _busy ? null : _dispatch,
          icon: const Icon(Icons.local_shipping),
          label: Text('Dispatch'.tr),
        ),
      ChallanStatus.dispatched => FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: AppColors.primary, minimumSize: const Size.fromHeight(48)),
          onPressed: _busy ? null : _arrive,
          icon: const Icon(Icons.flag_outlined),
          label: Text('Mark arrived'.tr),
        ),
      _ => null,
    };
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Row(children: [
          IconButton.outlined(
            tooltip: 'Open PDF'.tr,
            onPressed: _busy ? null : () => _pdf(),
            icon: const Icon(Icons.picture_as_pdf_outlined),
          ),
          const SizedBox(width: 8),
          IconButton.outlined(
            tooltip: 'Share on WhatsApp'.tr,
            onPressed: _busy ? null : () => _pdf(whatsapp: true),
            icon: const Icon(Icons.share_outlined),
          ),
          if (!c.isDraft) ...[
            const SizedBox(width: 8),
            IconButton.outlined(
              tooltip: 'Payment vouchers'.tr,
              onPressed: _busy ? null : () => _vouchers(c),
              icon: const Icon(Icons.currency_rupee),
            ),
          ],
          const SizedBox(width: 10),
          if (primary != null) Expanded(child: primary),
          if (_busy && primary == null) const Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator()),
        ]),
      ),
    );
  }

  Widget _body(ChallanModel c) {
    final hired = c.vehicleSource == 'HIRED';
    final opt = OptionController.to;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Row(children: [
          OptionStatusBadge(OptionLists.challanStatus, c.status),
          const SizedBox(width: 10),
          Text(formatDay(c.challanDate), style: const TextStyle(color: AppColors.onSurfaceVariant)),
        ]),
        const SizedBox(height: 12),
        LrCard(title: 'Truck'.tr, icon: Icons.local_shipping_outlined, children: [
          InfoLine('Vehicle'.tr, opt.labelOf(OptionLists.vehicleSource, c.vehicleSource ?? '')),
          InfoLine('Number'.tr, c.vehicleNo, bold: true),
          InfoLine('Route'.tr, c.route),
          InfoLine('Driver'.tr, [c.driverName, c.driverPhone].whereType<String>().join(' · ')),
          InfoLine('Licence'.tr, c.driverLicenseNo),
          InfoLine('Dispatched'.tr, c.dispatchedAt == null ? null : formatDay(c.dispatchedAt)),
          InfoLine('Arrived'.tr, c.arrivedAt == null ? null : formatDay(c.arrivedAt)),
        ]),
        if (hired)
          LrCard(title: 'Owner and hire'.tr, icon: Icons.handshake_outlined, children: [
            InfoLine('Owner'.tr, c.ownerName),
            InfoLine('Phone'.tr, c.ownerPhone),
            InfoLine('PAN', c.ownerPan),
            InfoLine('Broker'.tr, [c.brokerName, c.brokerPhone].whereType<String>().join(' · ')),
            InfoLine('Hire'.tr, c.hireAmount == null ? null : formatInr(c.hireAmount)),
            InfoLine('Advance'.tr, c.advanceAmount == null ? null : formatInr(c.advanceAmount)),
            InfoLine('Balance'.tr, c.balanceAmount == null ? null : formatInr(c.balanceAmount), bold: true),
            if (c.settled) InfoLine('Hire'.tr, 'Settled'.tr, bold: true),
          ]),
        if (!c.isDraft && c.uuid != null)
          LrCard(title: 'Trip documents'.tr, icon: Icons.folder_open_outlined, children: [
            Wrap(spacing: 8, runSpacing: 8, children: [
              OutlinedButton.icon(
                onPressed: () => _open(TripSheetScreen(challanUuid: c.uuid!)),
                icon: const Icon(Icons.route_outlined, size: 18),
                label: Text('Trip sheet'.tr),
              ),
              if (hired)
                OutlinedButton.icon(
                  onPressed: () => _open(HireSlipScreen(challanUuid: c.uuid!)),
                  icon: const Icon(Icons.handshake_outlined, size: 18),
                  label: Text('Hire slip'.tr),
                ),
            ]),
          ]),
        LrCard(
          title: 'LRs (@length)'.trParams({'length': '${c.lrs.length}'}),
          icon: Icons.receipt_long_outlined,
          trailing: Text('@v pkgs · @numText kg'.trParams({'v': '${c.totalPackages ?? 0}', 'numText': '${numText(c.totalWeight)}'}),
              style: const TextStyle(fontSize: 12.5, color: AppColors.onSurfaceVariant)),
          children: [
            if (c.lrs.isEmpty)
              Text('No LRs yet. Tap edit to load booked LRs.'.tr, style: TextStyle(color: AppColors.onSurfaceVariant)),
            for (final lr in c.lrs) _lrRow(c, lr),
          ],
        ),
        if ((c.remarks ?? '').isNotEmpty) LrCard(title: 'Remarks'.tr, icon: Icons.notes_outlined, children: [Text(c.remarks!)]),
        if (c.uuid != null) LinkedDocumentsCard(type: DocType.challan, uuid: c.uuid!, refreshKey: c),
      ],
    );
  }

  Future<void> _open(Widget screen) async {
    await Get.to(() => screen);
    _load();
  }

  /// Driver advance, diesel, toll and broker payments for this trip.
  Future<void> _vouchers(ChallanModel c) async {
    await Get.to(() => VoucherListScreen(challanUuid: c.uuid, challanNo: c.displayNo, vehicleNo: c.vehicleNo));
    _load();
  }

  Widget _lrRow(ChallanModel c, LrModel lr) {
    final canPod = c.status != ChallanStatus.draft && lr.canDeliver;
    return InkWell(
      onTap: () async {
        await Get.to(() => LrDetailScreen(uuid: lr.uuid!));
        _load();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text(lr.displayNo, style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(width: 8),
                OptionStatusBadge(OptionLists.lrStatus, lr.status),
              ]),
              const SizedBox(height: 3),
              Text('${lr.consignee.name ?? '-'} · ${lr.toCity ?? '-'}',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5)),
              Text('@v pkgs · @numText kg'.trParams({'v': '${lr.totalPackages ?? 0}', 'numText': '${numText(lr.totalChargedWeight)}'}),
                  style: const TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant)),
            ]),
          ),
          if (canPod)
            TextButton.icon(
              onPressed: () => _pod(lr),
              icon: const Icon(Icons.task_alt, size: 18),
              label: const Text('POD'),
            ),
        ]),
      ),
    );
  }
}
