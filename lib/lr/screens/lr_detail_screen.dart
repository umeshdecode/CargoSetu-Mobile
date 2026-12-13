import 'package:cargo_setu/documents/linked_documents.dart';
import 'package:cargo_setu/invoice/screens/invoice_editor_screen.dart';
import 'package:cargo_setu/invoice/screens/lr_bill_picker_screen.dart';
import 'package:cargo_setu/invoice/screens/new_invoice.dart';
import 'package:cargo_setu/util/close_screen.dart';
import 'package:cargo_setu/util/dispose_later.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/widgets/api_image.dart';
import 'package:cargo_setu/voucher/screens/voucher_list_screen.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:cargo_setu/movedocs/move_docs_api.dart';
import 'package:cargo_setu/movedocs/move_docs_model.dart';
import 'package:cargo_setu/movedocs/screens/vehicle_report_form_screen.dart';
import 'package:cargo_setu/movedocs/screens/vehicle_report_screen.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../models/delivery_receipt_model.dart';
import '../models/lr_model.dart';
import '../services/lr_api.dart';
import '../widgets/lr_widgets.dart';
import 'challan_detail_screen.dart';
import 'delivery_receipt_screen.dart';
import 'lr_form_screen.dart';
import 'pod_screen.dart';

/// One LR: parties, goods, freight, POD, and the actions its status allows.
class LrDetailScreen extends StatefulWidget {
  final String uuid;
  const LrDetailScreen({super.key, required this.uuid});

  @override
  State<LrDetailScreen> createState() => _LrDetailScreenState();
}

class _LrDetailScreenState extends State<LrDetailScreen> {
  final _api = LrApi();
  LrModel? _lr;
  List<DeliveryReceiptModel> _receipts = [];
  List<VehicleReport> _vehicleReports = [];

  /// Bumped after actions so the linked documents card reloads.
  int _linksVersion = 0;
  String? _error;
  bool _loading = true;
  bool _busy = false;

  OptionController get _opt => OptionController.to;

  @override
  void initState() {
    super.initState();
    _opt.load(OptionLists.lr).then((_) {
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
      final lr = await _api.get(widget.uuid);
      if (mounted) {
        setState(() {
          _lr = lr;
          _linksVersion++;
        });
      }
      if (lr.status == LrStatus.delivered) {
        _api.deliveryReceipts(widget.uuid).then((r) {
          if (mounted) setState(() => _receipts = r);
        }).catchError((_) {});
      }
      MoveDocsApi().vehicleReports(lrUuid: widget.uuid).then((r) {
        if (mounted) setState(() => _vehicleReports = r);
      }).catchError((_) {});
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
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('OK')),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _edit() async {
    final saved = await Get.to<LrModel>(() => LrFormScreen(uuid: widget.uuid));
    if (saved != null) _load();
  }

  Future<void> _book() async {
    final ok = await _confirm('Book LR', 'The LR gets its number now. You can still edit it until it is dispatched.');
    if (ok) await _run(() => _api.book(widget.uuid), done: 'LR booked');
  }

  Future<void> _dispatch() async {
    final ok = await _confirm('Mark in transit', 'Use this when the goods leave without a challan, for example on your own truck.');
    if (ok) await _run(() => _api.dispatch(widget.uuid), done: 'LR marked in transit');
  }

  Future<void> _delete() async {
    if (!await _confirm('Delete draft', 'This draft LR will be deleted.')) return;
    setState(() => _busy = true);
    try {
      await _api.delete(widget.uuid);
      AppSnackbar.success('Draft deleted');
      closeScreen();
    } catch (e) {
      AppSnackbar.error(LrApi.messageOf(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancel() async {
    final reasons = _opt.list(OptionLists.lrCancelReason);
    String? reason = _opt.defaultCode(OptionLists.lrCancelReason);
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Cancel LR'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('The LR number stays used and the PDF shows CANCELLED.'),
            const SizedBox(height: 8),
            for (final r in reasons)
              RadioListTile<String>(
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: r.code,
                groupValue: reason,
                title: Text(r.label),
                onChanged: (v) => setLocal(() => reason = v),
              ),
            TextField(controller: note, decoration: const InputDecoration(labelText: 'Note (optional)')),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Keep')),
            TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Cancel LR')),
          ],
        ),
      ),
    );
    final text = note.text.trim();
    disposeLater(note.dispose);
    if (ok == true && reason != null) {
      await _run(() => _api.cancel(widget.uuid, reason: reason!, note: text.isEmpty ? null : text), done: 'LR cancelled');
    }
  }

  /// Bills this LR. The picker opens with it ticked, so more LRs of the same party can be added.
  Future<void> _createInvoice() async {
    final uuids = await Get.to<List<String>>(() => LrBillPickerScreen(customerId: _lr?.customerId, preselected: [widget.uuid]));
    if (uuids == null || uuids.isEmpty) return;
    await openNewInvoiceEditor(InvoiceEditorScreen(lrUuids: uuids));
  }

  Future<void> _pod() async {
    final done = await Get.to<LrModel>(() => PodScreen(lr: _lr!));
    if (done != null) _load();
  }

  /// The LR PDF sheet: pick the copies, then Preview, Download or send on WhatsApp.
  Future<void> _share() async {
    final copies = _opt.list(OptionLists.lrCopy);
    final selected = {for (final c in copies) if (c.isDefault) c.code};
    Widget action(BuildContext ctx, _PdfAction a, String label, IconData icon, {bool primary = false}) {
      final onPressed = selected.isEmpty ? null : () => Navigator.of(ctx).pop((a, selected));
      final style = ButtonStyle(minimumSize: WidgetStateProperty.all(const Size.fromHeight(46)));
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: primary
              ? FilledButton.icon(
                  style: style.copyWith(backgroundColor: WidgetStateProperty.resolveWith(
                      (s) => s.contains(WidgetState.disabled) ? null : const Color(0xFF16A34A))),
                  onPressed: onPressed,
                  icon: Icon(icon, size: 18),
                  label: Text(label),
                )
              : OutlinedButton.icon(style: style, onPressed: onPressed, icon: Icon(icon, size: 18), label: Text(label)),
        ),
      );
    }

    final picked = await showModalBottomSheet<(_PdfAction, Set<String>)>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Text('LR PDF', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            ),
            const Text('Copies to include', style: TextStyle(color: AppColors.onSurfaceVariant)),
            for (final c in copies)
              CheckboxListTile(
                value: selected.contains(c.code),
                title: Text(c.label),
                onChanged: (v) => setLocal(() => v == true ? selected.add(c.code) : selected.remove(c.code)),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
              child: Row(children: [
                action(ctx, _PdfAction.preview, 'Preview', Icons.visibility_outlined),
                action(ctx, _PdfAction.download, 'Download', Icons.download_outlined),
                action(ctx, _PdfAction.whatsapp, 'WhatsApp', Icons.send_outlined, primary: true),
              ]),
            ),
          ]),
        ),
      ),
    );
    if (picked == null) return;
    final (what, chosen) = picked;
    await _run(() async {
      final lr = _lr!;
      final bytes = await _api.pdf(widget.uuid, copies: chosen.toList());
      final name = 'LR_${safeFileName(lr.displayNo)}.pdf';
      switch (what) {
        case _PdfAction.preview:
          await openPdfBytes(bytes, name);
        case _PdfAction.download:
          await downloadPdfBytes(bytes, name);
        case _PdfAction.whatsapp:
          final payer = lr.billingParty == 'CONSIGNEE' ? lr.consignee : (lr.billingParty == 'OTHER' ? lr.billing : lr.consignor);
          await sharePdfOnWhatsApp(bytes, name,
              phone: payer.phone,
              text: 'LR ${lr.displayNo} dated ${formatDay(lr.lrDate)}: ${lr.totalPackages ?? 0} packages, '
                  '${lr.route}${lr.vehicleNo != null ? ', vehicle ${lr.vehicleNo}' : ''}.');
      }
      return null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final lr = _lr;
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.primary),
        title: Text(lr?.displayNo ?? 'LR',
            style: const TextStyle(color: AppColors.primary, fontSize: 18, fontWeight: FontWeight.w700)),
        actions: [
          if (lr != null && lr.isDraft)
            IconButton(tooltip: 'Delete draft', icon: const Icon(Icons.delete_outline), onPressed: _busy ? null : _delete),
          if (lr != null)
            IconButton(tooltip: 'PDF', icon: const Icon(Icons.picture_as_pdf_outlined), onPressed: _busy ? null : _share),
        ],
      ),
      bottomNavigationBar: lr == null ? null : _actions(lr),
      body: _loading && lr == null
          ? const Center(child: CircularProgressIndicator())
          : _error != null && lr == null
              ? Center(child: Text(_error!))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: _body(lr!)),
                ),
    );
  }

  List<Widget> _body(LrModel lr) {
    String state(String? code) => code == null ? '' : _opt.labelOf(OptionLists.indianState, code);
    Widget party(String title, IconData icon, LrParty p) => LrCard(title: title, icon: icon, children: [
          Text(p.name ?? '-', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          if ((p.address ?? '').isNotEmpty) Text(p.address!),
          Text([p.city, state(p.stateCode), p.pincode].where((e) => (e ?? '').isNotEmpty).join(', ')),
          InfoLine('GSTIN', p.gstin),
          InfoLine('Phone', p.phone),
        ]);
    return [
      Row(children: [
        OptionStatusBadge(OptionLists.lrStatus, lr.status),
        const SizedBox(width: 8),
        Expanded(child: Text('${formatDay(lr.lrDate)} · ${lr.route}', style: const TextStyle(fontWeight: FontWeight.w600))),
      ]),
      const SizedBox(height: 12),
      if (lr.status == LrStatus.cancelled)
        LrCard(title: 'Cancelled', icon: Icons.block, children: [
          InfoLine('Reason', _opt.labelOf(OptionLists.lrCancelReason, lr.cancelReason)),
          InfoLine('Note', lr.cancelNote),
        ]),
      if (lr.status == LrStatus.delivered) _podCard(lr),
      if (lr.status == LrStatus.delivered) _receiptCard(lr),
      if (lr.status != LrStatus.cancelled) _vehicleCard(lr),
      party('Consignor', Icons.upload_outlined, lr.consignor),
      party('Consignee', Icons.download_outlined, lr.consignee),
      LrCard(title: 'Transport', icon: Icons.local_shipping_outlined, children: [
        InfoLine('Vehicle', lr.vehicleNo),
        InfoLine('Driver', [lr.driverName, lr.driverPhone].where((e) => (e ?? '').isNotEmpty).join(' · ')),
        InfoLine('Driving licence'.tr, lr.driverLicenseNo),
        if (lr.demurragePerDay != null && lr.demurragePerDay! > 0)
          InfoLine(
              'Demurrage'.tr,
              '₹@rate per day after @days free days'.trParams({
                'rate': numText(lr.demurragePerDay!),
                'days': '${lr.demurrageFreeDays ?? 0}',
              })),
        if (lr.challanNo != null)
          InkWell(
            onTap: lr.challanUuid == null ? null : () => Get.to(() => ChallanDetailScreen(uuid: lr.challanUuid!)),
            child: InfoLine('Challan', lr.challanNo, bold: true),
          ),
        InfoLine('Quotation', lr.quotationNo),
        InfoLine('E-way bill', lr.ewayBillNo == null
            ? null
            : '${lr.ewayBillNo}${lr.ewayBillValidTill != null ? ' (valid till ${formatDay(lr.ewayBillValidTill)})' : ''}'),
        InfoLine('Goods invoice', [lr.goodsInvoiceNo, if (lr.goodsInvoiceDate != null) formatDay(lr.goodsInvoiceDate)]
            .where((e) => (e ?? '').isNotEmpty)
            .join(' · ')),
        InfoLine('Invoice value', lr.goodsValue == null ? null : formatInr(lr.goodsValue)),
        InfoLine('Declared value', lr.declaredValue == null ? null : formatInr(lr.declaredValue)),
        InfoLine('Risk', _opt.labelOf(OptionLists.riskType, lr.riskType)),
        InfoLine('Insurance', [lr.insuranceCompany, lr.insurancePolicyNo].where((e) => (e ?? '').isNotEmpty).join(' · ')),
      ]),
      LrCard(
        title: 'Goods',
        icon: Icons.inventory_2_outlined,
        trailing: Text('${lr.totalPackages ?? 0} pkgs · ${numText(lr.totalChargedWeight)} kg',
            style: const TextStyle(fontWeight: FontWeight.w700)),
        children: [
          for (final p in lr.packages)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(
                  width: 56,
                  child: Text('${p.packageCount ?? '-'}', style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
                Expanded(
                  child: Text([p.packingTypeLabel, p.description].where((e) => (e ?? '').isNotEmpty).join(' · ')),
                ),
                Text('${numText(p.chargedWeight ?? p.actualWeight)} kg'),
              ]),
            ),
        ],
      ),
      LrCard(
        title: 'Freight',
        icon: Icons.currency_rupee,
        trailing: Text(lr.paymentTermLabel ?? '', style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.secondary)),
        children: [
          for (final c in lr.charges)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(children: [
                Expanded(child: Text(c.description ?? _opt.labelOf(OptionLists.lrCharge, c.chargeCode))),
                Text(formatInr(c.amount)),
              ]),
            ),
          const Divider(),
          Row(children: [
            const Expanded(child: Text('Total freight', style: TextStyle(fontWeight: FontWeight.w800))),
            Text(formatInr(lr.freightTotal), style: const TextStyle(fontWeight: FontWeight.w800)),
          ]),
          if ((lr.advanceReceived ?? 0) > 0) ...[
            InfoLine('Advance received', formatInr(lr.advanceReceived)),
            InfoLine('Balance', formatInr(lr.balanceDue), bold: true),
          ],
          const SizedBox(height: 4),
          InfoLine('Billed to', lr.payerName),
          InfoLine('GST payable by', _opt.labelOf(OptionLists.gstPayer, lr.gstPayer)),
        ],
      ),
      if ((lr.remarks ?? '').isNotEmpty)
        LrCard(title: 'Remarks', icon: Icons.notes_outlined, children: [Text(lr.remarks!)]),
      if (lr.uuid != null) LinkedDocumentsCard(type: DocType.lr, uuid: lr.uuid!, refreshKey: _linksVersion),
    ];
  }

  /// Condition reports for a car or bike carried on this LR (pickup and delivery).
  Widget _vehicleCard(LrModel lr) {
    final active = _vehicleReports.where((r) => !r.isCancelled).toList();
    return LrCard(
      title: 'Vehicle condition'.tr,
      icon: Icons.directions_car_outlined,
      children: [
        for (final r in active)
          InkWell(
            onTap: () async {
              await Get.to(() => VehicleReportScreen(uuid: r.uuid!));
              _load();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                Expanded(
                  child: Text(
                    [r.displayNo, r.stageLabel, r.registrationNo ?? r.vehicleTypeLabel].whereType<String>().join(' · '),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                const Icon(Icons.chevron_right, size: 18),
              ]),
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: () async {
              await Get.to(() => VehicleReportFormScreen(lrUuid: lr.uuid));
              _load();
            },
            icon: const Icon(Icons.add),
            label: Text('Vehicle condition report'.tr),
          ),
        ),
      ],
    );
  }

  /// The numbered delivery receipt of a delivered LR; older deliveries can get one afterwards.
  Widget _receiptCard(LrModel lr) {
    final active = _receipts.where((r) => !r.isCancelled).toList();
    return LrCard(
      title: 'Delivery receipt'.tr,
      icon: Icons.assignment_turned_in_outlined,
      children: [
        for (final r in active)
          InkWell(
            onTap: () async {
              await Get.to(() => DeliveryReceiptScreen(uuid: r.uuid!));
              _load();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                Expanded(
                  child: Text(
                    '${r.displayNo} · ${r.items.isEmpty ? 'No shortage or damage'.tr : '@n damaged / short'.trParams({'n': '${r.items.length}'})}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                const Icon(Icons.chevron_right, size: 18),
              ]),
            ),
          ),
        if (active.isEmpty)
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: _busy ? null : _pod,
              icon: const Icon(Icons.add),
              label: Text('Make delivery receipt'.tr),
            ),
          ),
      ],
    );
  }

  Future<void> _vouchers() async {
    final lr = _lr!;
    await Get.to(() => VoucherListScreen(lrUuid: lr.uuid, lrNo: lr.displayNo, vehicleNo: lr.vehicleNo));
    _load();
  }

  Widget _podCard(LrModel lr) => LrCard(
        title: 'Proof of delivery',
        icon: Icons.verified_outlined,
        trailing: lr.podCondition == null ? null : OptionStatusBadge(OptionLists.podCondition, lr.podCondition!),
        children: [
          InfoLine('Received by', lr.podReceivedBy, bold: true),
          InfoLine('Phone', lr.podReceiverPhone),
          InfoLine('Delivered', lr.deliveredAt == null ? null : '${formatDay(lr.deliveredAt)} ${TimeOfDay.fromDateTime(lr.deliveredAt!).format(context)}'),
          InfoLine('Remarks', lr.podRemarks),
          if (lr.hasPodPhoto || lr.hasPodSignature) const SizedBox(height: 8),
          Row(children: [
            if (lr.hasPodPhoto)
              Expanded(child: _podImage(LrApi.podImageUrl(lr, 'photo'), 'Photo')),
            if (lr.hasPodPhoto && lr.hasPodSignature) const SizedBox(width: 10),
            if (lr.hasPodSignature)
              Expanded(child: _podImage(LrApi.podImageUrl(lr, 'signature'), 'Signature', contain: true)),
          ]),
        ],
      );

  Widget _podImage(String url, String label, {bool contain = false}) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: AppColors.onSurfaceVariant, fontSize: 12)),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Container(
              height: 120,
              color: const Color(0xFFF1F5F9),
              child: ApiImage(url,
                  fit: contain ? BoxFit.contain : BoxFit.cover,
                  fallback: const Center(child: Icon(Icons.image_not_supported_outlined))),
            ),
          ),
        ],
      );

  Widget? _actions(LrModel lr) {
    final buttons = <Widget>[];
    void add(String label, IconData icon, VoidCallback onTap, {bool primary = false}) {
      buttons.add(Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: primary
              ? FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: AppColors.primary, minimumSize: const Size.fromHeight(46)),
                  onPressed: _busy ? null : onTap,
                  icon: Icon(icon, size: 18),
                  label: Text(label),
                )
              : OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
                  onPressed: _busy ? null : onTap,
                  icon: Icon(icon, size: 18),
                  label: Text(label),
                ),
        ),
      ));
    }

    final editable = lr.canEdit && !(lr.challanId != null && lr.status != LrStatus.booked && lr.status != LrStatus.draft);
    if (lr.canBook) {
      add('Edit', Icons.edit_outlined, _edit);
      add('Book LR', Icons.check_circle_outline, _book, primary: true);
    } else if (lr.status == LrStatus.booked) {
      if (editable) add('Edit', Icons.edit_outlined, _edit);
      add('Share', Icons.share_outlined, _share);
      add('Delivered', Icons.verified_outlined, _pod, primary: true);
    } else if (lr.status == LrStatus.inTransit) {
      add('Share', Icons.share_outlined, _share);
      add('Record delivery', Icons.verified_outlined, _pod, primary: true);
    } else {
      add('Share', Icons.share_outlined, _share, primary: true);
    }
    final more = <PopupMenuEntry<String>>[
      if (lr.canDispatch) const PopupMenuItem(value: 'dispatch', child: Text('Mark in transit (no challan)')),
      if (lr.status == LrStatus.booked || lr.status == LrStatus.inTransit || lr.status == LrStatus.delivered)
        const PopupMenuItem(value: 'invoice', child: Text('Create invoice')),
      if (!lr.isDraft && lr.status != LrStatus.cancelled)
        PopupMenuItem(value: 'vouchers', child: Text('Payment vouchers'.tr)),
      if (lr.canCancel) const PopupMenuItem(value: 'cancel', child: Text('Cancel LR')),
    ];
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Row(children: [
          ...buttons,
          if (more.isNotEmpty)
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert),
              itemBuilder: (_) => more,
              onSelected: (v) => switch (v) {
                'dispatch' => _dispatch(),
                'invoice' => _createInvoice(),
                'vouchers' => _vouchers(),
                _ => _cancel(),
              },
            ),
        ]),
      ),
    );
  }
}

enum _PdfAction { preview, download, whatsapp }
