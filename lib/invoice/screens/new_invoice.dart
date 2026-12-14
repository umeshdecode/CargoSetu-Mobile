import 'package:cargo_setu/quotation/models/quotation_model.dart';
import 'package:cargo_setu/quotation/models/shifting_list_model.dart';
import 'package:cargo_setu/quotation/screens/shifting_picker_screen.dart';
import 'package:cargo_setu/quotation/services/quotation_api.dart';
import 'package:cargo_setu/quotation/widgets/customer_picker_sheet.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../models/invoice_model.dart';
import '../widgets/invoice_widgets.dart';
import 'invoice_detail_screen.dart';
import 'invoice_editor_screen.dart';
import 'lr_bill_picker_screen.dart';

/// "New invoice": asks where it comes from (blank, accepted quotation, LRs, shifting), opens
/// the editor and, once saved, the invoice. [customerId] limits the choices to that customer.
Future<void> startNewInvoice(BuildContext context, {int? customerId, bool proformaOnly = false}) async {
  if (proformaOnly) {
    final q = await _pickAcceptedQuotation(context, customerId);
    if (q == null) return;
    await openNewInvoiceEditor(InvoiceEditorScreen(quotationUuid: q.uuid, proforma: true));
    return;
  }
  final choice = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (ctx) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Padding(
          padding: EdgeInsets.all(16),
          child: Text('New invoice', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        ),
        ListTile(
          leading: const Icon(Icons.local_shipping_outlined, color: AppColors.secondary),
          title: const Text('Bill LRs'),
          subtitle: const Text('One LR, or a monthly bill of many LRs for one party'),
          onTap: () => Navigator.of(ctx).pop('lrs'),
        ),
        ListTile(
          leading: const Icon(Icons.request_quote_outlined, color: AppColors.secondary),
          title: const Text('From an accepted quotation'),
          subtitle: const Text('Charges, GST and customer copied'),
          onTap: () => Navigator.of(ctx).pop('quotation'),
        ),
        ListTile(
          leading: const Icon(Icons.description_outlined, color: AppColors.secondary),
          title: Text('Proforma invoice'.tr),
          subtitle: Text('From an accepted quotation, before the job; turns into a tax invoice later'.tr),
          onTap: () => Navigator.of(ctx).pop('proforma'),
        ),
        ListTile(
          leading: const Icon(Icons.inventory_2_outlined, color: AppColors.secondary),
          title: const Text('From a shifting'),
          subtitle: const Text('Household move: its accepted quotation, or the route'),
          onTap: () => Navigator.of(ctx).pop('shifting'),
        ),
        ListTile(
          leading: const Icon(Icons.edit_note, color: AppColors.secondary),
          title: const Text('Blank invoice'),
          subtitle: const Text('Pick a customer and type the charges'),
          onTap: () => Navigator.of(ctx).pop('blank'),
        ),
        const SizedBox(height: 8),
      ]),
    ),
  );
  if (choice == null || !context.mounted) return;
  InvoiceEditorScreen? editor;
  switch (choice) {
    case 'lrs':
      final uuids = await Get.to<List<String>>(() => LrBillPickerScreen(customerId: customerId));
      if (uuids == null || uuids.isEmpty) return;
      editor = InvoiceEditorScreen(lrUuids: uuids);
    case 'quotation':
      final q = await _pickAcceptedQuotation(context, customerId);
      if (q == null) return;
      editor = InvoiceEditorScreen(quotationUuid: q.uuid);
    case 'proforma':
      final q = await _pickAcceptedQuotation(context, customerId);
      if (q == null) return;
      editor = InvoiceEditorScreen(quotationUuid: q.uuid, proforma: true);
    case 'shifting':
      final s = await Get.to<ShiftingListItem>(() => const ShiftingPickerScreen());
      if (s == null) return;
      editor = InvoiceEditorScreen(shiftingId: s.shiftingId);
    default:
      int? id = customerId;
      if (id == null) {
        final c = await CustomerPickerSheet.show(context);
        if (c == null) return;
        id = c.customerId;
      }
      editor = InvoiceEditorScreen(customerId: id);
  }
  await openNewInvoiceEditor(editor);
}

/// Opens [editor]; when the invoice is saved, opens it.
Future<void> openNewInvoiceEditor(InvoiceEditorScreen editor) async {
  final saved = await Get.to<InvoiceModel>(() => editor);
  if (saved?.uuid != null) await Get.to(() => InvoiceDetailScreen(uuid: saved!.uuid!));
}

Future<QuotationModel?> _pickAcceptedQuotation(BuildContext context, int? customerId) async {
  try {
    final page = await QuotationApi().list(status: QuotationStatus.accepted, customerId: customerId, size: 50);
    if (!context.mounted) return null;
    if (page.items.isEmpty) {
      AppSnackbar.info('No accepted quotations yet. Mark a quotation accepted first.');
      return null;
    }
    return await showModalBottomSheet<QuotationModel>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.7),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Accepted quotations', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            ),
            Flexible(
              child: ListView(shrinkWrap: true, children: [
                for (final q in page.items)
                  ListTile(
                    title: Text('${q.displayNo} · ${q.customerName}'),
                    subtitle: Text('${q.fromCity ?? '-'} → ${q.toCity ?? '-'} · ${formatInr(q.grandTotal, whole: true)}'),
                    onTap: () => Navigator.of(ctx).pop(q),
                  ),
              ]),
            ),
          ]),
        ),
      ),
    );
  } catch (e) {
    AppSnackbar.error(QuotationApi.messageOf(e));
    return null;
  }
}
