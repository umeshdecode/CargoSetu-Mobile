import 'package:cargo_setu/invoice/widgets/invoice_widgets.dart' show PdfAction, showPdfSheet;
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/util/dispose_later.dart';
import 'package:cargo_setu/widgets/app_form.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../models/challan_sheets_model.dart';
import '../services/lr_api.dart';
import '../widgets/lr_widgets.dart';
import 'lr_detail_screen.dart';

/// Trip sheet of one challan: odometer and diesel, LRs carried and their freight, expenses from
/// vouchers, lorry hire for a hired truck, and the trip's profit.
class TripSheetScreen extends StatefulWidget {
  final String challanUuid;
  const TripSheetScreen({super.key, required this.challanUuid});

  @override
  State<TripSheetScreen> createState() => _TripSheetScreenState();
}

class _TripSheetScreenState extends State<TripSheetScreen> {
  final _api = LrApi();
  final _startKm = TextEditingController();
  final _endKm = TextEditingController();
  final _diesel = TextEditingController();
  TripSheet? _t;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    disposeLater(() {
      _startKm.dispose();
      _endKm.dispose();
      _diesel.dispose();
    });
    super.dispose();
  }

  void _show(TripSheet t) {
    _startKm.text = t.startKm?.toString() ?? '';
    _endKm.text = t.endKm?.toString() ?? '';
    _diesel.text = t.dieselLitres == null ? '' : numText(t.dieselLitres);
    setState(() => _t = t);
  }

  Future<void> _load() async {
    try {
      final t = await _api.tripSheet(widget.challanUuid);
      if (mounted) _show(t);
    } catch (e) {
      if (mounted) setState(() => _error = LrApi.messageOf(e));
    }
  }

  Future<void> _saveReadings() async {
    if (_busy) return;
    final start = int.tryParse(_startKm.text.trim());
    final end = int.tryParse(_endKm.text.trim());
    if (start != null && end != null && end < start) {
      AppSnackbar.error('End km can\'t be less than start km'.tr);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      final t = await _api.saveTripReadings(widget.challanUuid,
          startKm: start, endKm: end, dieselLitres: double.tryParse(_diesel.text.trim()));
      if (mounted) _show(t);
      AppSnackbar.success('Readings saved'.tr);
    } catch (e) {
      AppSnackbar.error(LrApi.messageOf(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pdf() async {
    final t = _t;
    if (t == null || _busy) return;
    final picked = await showPdfSheet(context, title: 'Trip sheet PDF'.tr);
    if (picked == null) return;
    setState(() => _busy = true);
    try {
      final bytes = await _api.tripSheetPdf(widget.challanUuid);
      final name = 'Trip_sheet_${safeFileName(t.challanNo ?? 'challan')}.pdf';
      switch (picked.$1) {
        case PdfAction.preview:
          await openPdfBytes(bytes, name);
        case PdfAction.download:
          await downloadPdfBytes(bytes, name);
        case PdfAction.whatsapp:
          await sharePdfOnWhatsApp(bytes, name,
              text: 'Trip sheet for challan @no (@vehicle)'.trParams({'no': t.challanNo ?? '-', 'vehicle': t.vehicleNo ?? '-'}));
      }
    } catch (e) {
      AppSnackbar.error(LrApi.messageOf(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = _t;
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.primary),
        title: Text('Trip sheet'.tr, style: const TextStyle(color: AppColors.primary, fontSize: 18, fontWeight: FontWeight.w700)),
        actions: [
          if (t != null)
            IconButton(tooltip: 'PDF'.tr, onPressed: _busy ? null : _pdf, icon: const Icon(Icons.picture_as_pdf_outlined)),
        ],
      ),
      body: t == null
          ? Center(
              child: _error == null
                  ? const CircularProgressIndicator()
                  : Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(_error!, textAlign: TextAlign.center),
                      TextButton(onPressed: _load, child: Text('Try again'.tr)),
                    ]),
            )
          : RefreshIndicator(onRefresh: _load, child: _body(t)),
    );
  }

  Widget _body(TripSheet t) {
    final profitColor = t.profit < 0 ? const Color(0xFFDC2626) : const Color(0xFF16A34A);
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
      LrCard(
        title: '${'Challan'.tr} ${t.challanNo ?? ''}',
        icon: Icons.local_shipping_outlined,
        trailing: Text(t.vehicleNo ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
        children: [
          Row(children: [
            Expanded(child: AppTextField(label: 'Start km'.tr, controller: _startKm, optional: true, digitsOnly: true)),
            const SizedBox(width: 10),
            Expanded(child: AppTextField(label: 'End km'.tr, controller: _endKm, optional: true, digitsOnly: true)),
          ]),
          const SizedBox(height: 10),
          AppTextField(label: 'Diesel (litres)'.tr, controller: _diesel, optional: true, decimal: true),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: Text(
                [
                  if (t.kms != null) '@km km'.trParams({'km': numText(t.kms)}),
                  if (t.mileage != null) '@m km/litre'.trParams({'m': numText(t.mileage)}),
                ].join(' · '),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            OutlinedButton.icon(
              onPressed: _busy ? null : _saveReadings,
              icon: const Icon(Icons.save_outlined, size: 18),
              label: Text('Save'.tr),
            ),
          ]),
        ],
      ),
      LrCard(
        title: '${'LRs'.tr} (${t.lrs.length})',
        icon: Icons.receipt_long_outlined,
        children: [
          for (final lr in t.lrs)
            InkWell(
              onTap: lr.uuid == null ? null : () => Get.to(() => LrDetailScreen(uuid: lr.uuid!)),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(lr.lrNo ?? '-', style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text('${lr.consignee ?? '-'} · ${lr.toCity ?? '-'} · ${'@n pkgs'.trParams({'n': '${lr.packages ?? 0}'})}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant)),
                    ]),
                  ),
                  Text(formatInr(lr.freight), style: const TextStyle(fontWeight: FontWeight.w700)),
                ]),
              ),
            ),
        ],
      ),
      LrCard(title: 'Expenses'.tr, icon: Icons.receipt_outlined, children: [
        if (t.expenses.isEmpty && !t.hired)
          Text('No expenses yet. Add diesel, toll and driver advance as payment vouchers on the challan.'.tr,
              style: const TextStyle(color: AppColors.onSurfaceVariant, fontSize: 12.5)),
        if (t.hired) _line('Lorry hire'.tr, t.hireCost),
        for (final e in t.expenses) _line('${e.typeLabel ?? e.type ?? '-'} (${e.count})', e.amount),
      ]),
      LrCard(title: 'Trip profit'.tr, icon: Icons.trending_up, children: [
        _line('Freight income'.tr, t.income),
        _line('Less lorry hire'.tr, -t.hireCost),
        _line('Less expenses'.tr, -t.totalExpenses),
        const Divider(height: 16),
        Row(children: [
          Expanded(child: Text(t.profit < 0 ? 'Loss'.tr : 'Profit'.tr, style: const TextStyle(fontWeight: FontWeight.w800))),
          Text(formatInr(t.profit.abs()), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: profitColor)),
        ]),
      ]),
    ]);
  }

  Widget _line(String label, double amount) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(child: Text(label, style: const TextStyle(fontSize: 13))),
          Text(amount < 0 ? '− ${formatInr(-amount)}' : formatInr(amount),
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        ]),
      );
}
