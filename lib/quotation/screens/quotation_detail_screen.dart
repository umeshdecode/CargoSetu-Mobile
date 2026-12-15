import 'package:cargo_setu/l10n/translate_in.dart';
import 'package:cargo_setu/documents/linked_documents.dart';
import 'package:cargo_setu/document_designs/design_picker.dart';
import 'package:cargo_setu/invoice/screens/invoice_editor_screen.dart';
import 'package:cargo_setu/invoice/screens/new_invoice.dart';
import 'dart:io';

import 'package:cargo_setu/util/open_file.dart';
import 'package:cargo_setu/util/dispose_later.dart';
import 'package:cargo_setu/customer/services/template_service.dart';
import 'package:cargo_setu/customer/widgets/customer_form_fields.dart';
import 'package:cargo_setu/lr/models/lr_model.dart';
import 'package:cargo_setu/lr/screens/lr_detail_screen.dart';
import 'package:cargo_setu/lr/screens/lr_form_screen.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/quotation_model.dart';
import 'package:cargo_setu/g6docs/screens/agreement_screens.dart';
import '../services/quotation_api.dart';
import '../widgets/quotation_widgets.dart';
import 'quotation_builder_screen.dart';

/// One saved quotation: totals, lines, revisions, and the actions its status allows.
class QuotationDetailScreen extends StatefulWidget {
  final String uuid;
  const QuotationDetailScreen({super.key, required this.uuid});

  @override
  State<QuotationDetailScreen> createState() => _QuotationDetailScreenState();
}

class _QuotationDetailScreenState extends State<QuotationDetailScreen> {
  final _api = QuotationApi();
  late String _uuid = widget.uuid;
  QuotationModel? _q;
  String? _error;
  bool _loading = true;
  bool _busy = false;
  /// "Modern" or "Company default (Modern)" for the Design line; null until loaded.
  String? _designLabel;

  @override
  void initState() {
    super.initState();
    OptionController.to.load(OptionLists.quotation);
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final q = await _api.get(_uuid);
      if (mounted) setState(() => _q = q);
      await _loadDesignLabel(q.templateId);
    } catch (e) {
      if (mounted) setState(() => _error = QuotationApi.messageOf(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Fills the "Design:" line of the PDF sheet. A failure only leaves the line out.
  Future<void> _loadDesignLabel(int? templateId) async {
    try {
      final label = await designLabelFor('QUOTATION', templateId);
      if (mounted) setState(() => _designLabel = label);
    } catch (_) {}
  }

  /// "Choose design": the eye previews this quotation in a design; a pick is saved on the quotation,
  /// so PDFs, WhatsApp and email all use it.
  Future<void> _chooseDesign() async {
    final q = _q;
    if (q == null) return;
    await _run(() async {
      QuotationModel? saved;
      await chooseDocumentDesign(
        context,
        docType: 'QUOTATION',
        currentId: q.templateId,
        fileName: 'Quotation_${q.displayNo.replaceAll(RegExp(r'[^A-Za-z0-9-]'), '-')}.pdf',
        pdfIn: (id) => _api.pdf(_uuid, templateId: id),
        save: (id) async => saved = await _api.setTemplate(_uuid, id),
      );
      return saved;
    });
  }

  /// Runs an action with a busy indicator, then shows the refreshed quotation.
  Future<void> _run(Future<QuotationModel?> Function() action, {String? done}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final q = await action();
      if (q != null && mounted) {
        _uuid = q.uuid ?? _uuid;
        await _load();
      }
      if (done != null) AppSnackbar.success(done);
    } catch (e) {
      AppSnackbar.error(QuotationApi.messageOf(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit() async {
    final saved = await Get.to<QuotationModel>(() => QuotationBuilderScreen(uuid: _uuid));
    if (saved != null) {
      _uuid = saved.uuid ?? _uuid;
      _load();
    }
  }

  Future<void> _revise() async {
    final ok = await _confirm('Revise quotation'.tr,
        'A new draft revision is made from this one. The customer keeps this version until you send the revision.');
    if (!ok) return;
    QuotationModel? draft;
    await _run(() async => draft = await _api.revise(_uuid));
    if (draft != null) await _edit();
  }

  Future<void> _accept() async {
    final ok = await _confirm('Mark accepted'.tr,
        'The customer accepted ${_q!.displayNo} for ${formatInr(_q!.grandTotal)}. Other open revisions are closed.');
    if (ok) await _run(() => _api.accept(_uuid), done: 'Quotation accepted'.tr);
  }

  Future<void> _delete() async {
    final ok = await _confirm('Delete draft'.tr, 'This draft will be deleted.');
    if (!ok) return;
    setState(() => _busy = true);
    try {
      await _api.delete(_uuid);
      AppSnackbar.success('Draft deleted'.tr);
      Get.back();
    } catch (e) {
      AppSnackbar.error(QuotationApi.messageOf(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reject() async {
    final reasons = OptionController.to.list(OptionLists.quoteRejectReason);
    String? reason = OptionController.to.defaultCode(OptionLists.quoteRejectReason);
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text('Mark rejected'.tr),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              OptionDropdown(
                label: 'Reason'.tr,
                options: reasons,
                value: reason,
                onChanged: (v) => setLocal(() => reason = v),
              ),
              const SizedBox(height: 10),
              TextField(controller: note, maxLines: 2, decoration: InputDecoration(labelText: 'Note (optional)'.tr)),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text('Cancel'.tr)),
            TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text('Reject'.tr)),
          ],
        ),
      ),
    );
    final text = note.text.trim();
    disposeLater(note.dispose);
    if (ok == true && reason != null) {
      await _run(() => _api.reject(_uuid, reason: reason!, note: text.isEmpty ? null : text), done: 'Marked rejected'.tr);
    }
  }

  Future<String?> _savePdf() async {
    final bytes = await _api.pdf(_uuid);
    final name = '${_q!.displayNo.replaceAll(RegExp(r'[^A-Za-z0-9-]'), '-')}.pdf';
    // App cache, not Downloads: this copy is only for opening or sharing.
    return TemplateService().savePdfToFile(
        bytes: bytes, fileName: 'Quotation_$name', targetDirectoryPath: '${Directory.systemTemp.path}/quotations');
  }

  /// "Download PDF": keeps a copy in the phone's Downloads folder and opens the PDF right
  /// away in a PDF app (Drive, Chrome, any viewer the phone has).
  Future<void> _downloadPdf() async {
    setState(() => _busy = true);
    try {
      final bytes = await _api.pdf(_uuid);
      final name = 'Quotation_${_q!.displayNo.replaceAll(RegExp(r'[^A-Za-z0-9-]'), '-')}.pdf';
      final saved = await saveToDownloads(bytes, name);
      final path = await TemplateService().savePdfToFile(
          bytes: bytes, fileName: name, targetDirectoryPath: '${Directory.systemTemp.path}/quotations');
      if (path == null) throw QuotationApiException('Could not save the PDF on this phone.'.tr);
      final opened = await openSavedFile(path);
      if (opened != OpenFileResult.opened) {
        AppSnackbar.info(openFileProblem(opened, saved ?? path), title: 'PDF downloaded'.tr);
      }
    } catch (e) {
      AppSnackbar.error(QuotationApi.messageOf(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openPdf() async {
    setState(() => _busy = true);
    try {
      final path = await _savePdf();
      if (path == null) throw QuotationApiException('Could not save the PDF on this phone.'.tr);
      final opened = await openSavedFile(path);
      if (opened != OpenFileResult.opened) AppSnackbar.info(openFileProblem(opened, path), title: 'PDF saved'.tr);
    } catch (e) {
      AppSnackbar.error(QuotationApi.messageOf(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Marks sent (numbering a draft), saves the PDF and opens the customer's WhatsApp chat.
  Future<void> _sendWhatsApp() async {
    await _run(() async {
      final lang = _q!.customerLanguage;
      final sent = _q!.status == QuotationStatus.draft ? await _api.send(_uuid) : _q!;
      _uuid = sent.uuid ?? _uuid;
      _q = sent;
      final path = await _savePdf();
      final phone = whatsAppNumber(sent.customerMobile);
      final message =
          'Quotation @displayNo for @formatInr, valid till @formatDay.'.trParamsIn(lang, {'displayNo': '${sent.displayNo}', 'formatInr': '${formatInr(sent.grandTotal, whole: true)}', 'formatDay': '${formatDay(sent.validTill)}'});
      // The PDF goes into the customer's chat with the message as its caption.
      final shared = path == null
          ? ShareFileResult.failed
          : await shareFileToWhatsApp(path, text: message, phone: phone.isEmpty ? null : phone);
      if (shared == ShareFileResult.failed) {
        // No way to attach here (not Android, or the share failed): fall back to text only.
        final url = Uri.parse('https://wa.me/$phone?text=${Uri.encodeComponent(message)}');
        if (await canLaunchUrl(url)) {
          await launchUrl(url, mode: LaunchMode.externalApplication);
          AppSnackbar.info('Could not attach the PDF. Use Download PDF and attach it in the chat.'.tr,
              title: 'WhatsApp opened'.tr);
        } else {
          AppSnackbar.error('Could not open WhatsApp'.tr);
        }
      }
      return sent;
    });
  }

  Future<void> _sendEmail() async {
    await _run(() => _api.send(_uuid, email: true), done: 'Quotation emailed to the customer'.tr);
  }

  Future<void> _markSent() async {
    await _run(() => _api.send(_uuid), done: 'Marked as sent'.tr);
  }

  Future<void> _share() async {
    final q = _q!;
    final draft = q.status == QuotationStatus.draft;
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(draft ? 'Send quotation'.tr : 'Share quotation'.tr,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            ),
            if (draft)
              Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text('Sending locks the quotation. Changes after that need a revision.'.tr,
                    style: TextStyle(fontSize: 12.5, color: AppColors.onSurfaceVariant)),
              ),
            DesignLine(
              name: _designLabel ?? '...',
              onChange: () => Navigator.of(ctx).pop('design'),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.chat_outlined, color: Color(0xFF16A34A)),
              title: Text('WhatsApp'.tr),
              onTap: () => Navigator.of(ctx).pop('whatsapp'),
            ),
            ListTile(
              leading: const Icon(Icons.email_outlined, color: AppColors.secondary),
              title: Text('Email PDF to customer'.tr),
              onTap: () => Navigator.of(ctx).pop('email'),
            ),
            if (draft)
              ListTile(
                leading: const Icon(Icons.done_all, color: AppColors.secondary),
                title: Text('Mark as sent (shared another way)'.tr),
                onTap: () => Navigator.of(ctx).pop('mark'),
              ),
            ListTile(
              leading: const Icon(Icons.download_outlined, color: Color(0xFFDC2626)),
              title: Text('Download PDF'.tr),
              onTap: () => Navigator.of(ctx).pop('download'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    switch (choice) {
      case 'design':
        await _chooseDesign();
        if (mounted) await _share(); // back to the sheet, now showing the new design
      case 'whatsapp':
        await _sendWhatsApp();
      case 'email':
        await _sendEmail();
      case 'mark':
        await _markSent();
      case 'download':
        await _downloadPdf();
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

  @override
  Widget build(BuildContext context) {
    final q = _q;
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.primary),
        title: Text(q?.displayNo ?? 'Quotation'.tr,
            style: const TextStyle(color: AppColors.primary, fontSize: 18, fontWeight: FontWeight.w700)),
        actions: [
          if (q != null && q.status == QuotationStatus.draft)
            IconButton(tooltip: 'Delete draft'.tr, icon: const Icon(Icons.delete_outline), onPressed: _busy ? null : _delete),
          if (q != null && (q.status == QuotationStatus.sent || q.status == QuotationStatus.accepted))
            IconButton(
                tooltip: 'Service agreement'.tr,
                icon: const Icon(Icons.handshake_outlined),
                onPressed: _busy ? null : () => openAgreementForQuotation(_uuid)),
          if (q != null)
            IconButton(
                tooltip: 'Choose design'.tr,
                icon: const Icon(Icons.palette_outlined),
                onPressed: _busy ? null : _chooseDesign),
          if (q != null)
            IconButton(tooltip: 'PDF', icon: const Icon(Icons.picture_as_pdf_outlined), onPressed: _busy ? null : _openPdf),
        ],
        bottom: _busy ? const PreferredSize(preferredSize: Size.fromHeight(2), child: LinearProgressIndicator(minHeight: 2)) : null,
      ),
      body: _body(),
      bottomNavigationBar: q == null ? null : _actions(q),
    );
  }

  Widget _body() {
    if (_loading && _q == null) return const Center(child: CircularProgressIndicator());
    if (_error != null && _q == null) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(padding: const EdgeInsets.all(16), child: Text(_error!, textAlign: TextAlign.center)),
          TextButton(onPressed: _load, child: Text('Try again'.tr)),
        ]),
      );
    }
    final q = _q!;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: [
          CustomerFormCard(
            icon: Icons.person_outline,
            title: q.customerName,
            trailing: QuotationStatusBadge(q.status),
            children: [
              if (q.customerCode != null || (q.customerMobile ?? '').isNotEmpty)
                Text([q.customerCode, q.customerMobile].where((s) => s != null && s.isNotEmpty).join(' · ')),
              if ((q.customerGstin ?? '').isNotEmpty) Text('GSTIN @customerGstin'.trParams({'customerGstin': '${q.customerGstin}'})),
              const SizedBox(height: 8),
              AmountRow('Type'.tr, OptionController.to.labelOf(OptionLists.quoteType, q.quoteType)),
              AmountRow('Date'.tr, formatDay(q.quoteDate)),
              AmountRow('Valid till'.tr, formatDay(q.validTill)),
              if (q.route.isNotEmpty) AmountRow('Route'.tr, q.route),
              if (q.moveDate != null) AmountRow(q.isMove ? 'Move date'.tr : 'Pickup date'.tr, formatDay(q.moveDate)),
              if ((q.declaredValue ?? 0) > 0) AmountRow('Declared value'.tr, formatInr(q.declaredValue, whole: true)),
              if ((q.itemCount ?? 0) > 0)
                AmountRow('Survey'.tr, '${q.itemCount} items · ${numText(q.totalCft ?? 0)} CFT'),
              if ((q.suggestedTruckLabel ?? '').isNotEmpty)
                AmountRow('Truck'.tr, '${q.suggestedTruckLabel}${(q.truckTrips ?? 1) > 1 ? ' × ${q.truckTrips}' : ''}'),
              if (q.status == QuotationStatus.rejected && q.rejectReason != null)
                AmountRow('Rejected'.tr,
                    '${OptionController.to.labelOf(OptionLists.quoteRejectReason, q.rejectReason)}${(q.rejectNote ?? '').isNotEmpty ? ': ${q.rejectNote}' : ''}',
                    color: const Color(0xFFDC2626)),
            ],
          ),
          const SizedBox(height: 12),
          CustomerFormCard(
            icon: Icons.receipt_long_outlined,
            title: 'Charges'.tr,
            children: [
              for (final l in q.lines)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(l.description, style: const TextStyle(fontWeight: FontWeight.w600)),
                          Text(
                            [
                              if ((l.sacCode ?? '').isNotEmpty) 'SAC ${l.sacCode}',
                              l.gstApplicable ? 'GST ${numText(l.gstRate)}%' : 'No GST',
                              if (l.reverseCharge) 'RCM',
                              if ((l.chargeTreatment ?? '').isNotEmpty && l.chargeTreatment != 'INCLUDED')
                                OptionController.to.labelOf(OptionLists.chargeTreatment, l.chargeTreatment),
                            ].join(' · '),
                            style: const TextStyle(fontSize: 11.5, color: AppColors.onSurfaceVariant),
                          ),
                        ]),
                      ),
                      Text(formatInr(l.amount),
                          style: l.counted
                              ? null
                              : const TextStyle(
                                  color: AppColors.onSurfaceVariant, fontStyle: FontStyle.italic)),
                    ],
                  ),
                ),
              const Divider(),
              AmountRow('Subtotal'.tr, formatInr(q.subtotal)),
              if (q.subtotal - q.taxableTotal > 0.004) AmountRow('Discount'.tr, '- ${formatInr(q.subtotal - q.taxableTotal)}'),
              if (q.cgst > 0) AmountRow('CGST', formatInr(q.cgst)),
              if (q.sgst > 0) AmountRow('SGST', formatInr(q.sgst)),
              if (q.igst > 0) AmountRow('IGST', formatInr(q.igst)),
              if (q.roundOff != 0) AmountRow('Round off'.tr, formatInr(q.roundOff)),
              AmountRow('Grand total'.tr, formatInr(q.grandTotal), bold: true),
              if ((q.advanceAmount ?? 0) > 0) AmountRow('Advance'.tr, formatInr(q.advanceAmount)),
              if (q.rcmTax > 0)
                Text('GST of @formatInr is payable by the customer under reverse charge.'.trParams({'formatInr': '${formatInr(q.rcmTax)}'}),
                    style: const TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant)),
            ],
          ),
          if (q.revisions.length > 1) ...[
            const SizedBox(height: 12),
            CustomerFormCard(
              icon: Icons.history,
              title: 'Revisions'.tr,
              children: [
                for (final r in q.revisions)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    selected: r.uuid == q.uuid,
                    title: Text(r.displayNo),
                    subtitle: Text(formatDay(r.createdAt)),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text(formatInr(r.grandTotal, whole: true)),
                      const SizedBox(width: 8),
                      QuotationStatusBadge(r.status),
                    ]),
                    onTap: r.uuid == q.uuid
                        ? null
                        : () {
                            _uuid = r.uuid;
                            _load();
                          },
                  ),
              ],
            ),
          ],
          if ((q.terms ?? '').isNotEmpty || (q.notes ?? '').isNotEmpty) ...[
            const SizedBox(height: 12),
            CustomerFormCard(
              icon: Icons.notes_outlined,
              title: 'Terms and notes'.tr,
              children: [
                if ((q.notes ?? '').isNotEmpty) Text(q.notes!),
                if ((q.terms ?? '').isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(q.terms!, style: const TextStyle(fontSize: 12.5, color: AppColors.onSurfaceVariant)),
                ],
              ],
            ),
          ],
          if (q.uuid != null) LinkedDocumentsCard(type: DocType.quotation, uuid: q.uuid!, refreshKey: q),
        ],
      ),
    );
  }

  /// Opens a new LR filled from this accepted quotation, then the saved LR.
  Future<void> _createLr() async {
    final saved = await Get.to<LrModel>(() => LrFormScreen(quotationUuid: _uuid));
    if (saved?.uuid != null) Get.to(() => LrDetailScreen(uuid: saved!.uuid!));
  }

  /// Opens a new invoice filled from this accepted quotation, then the saved invoice.
  /// Asks tax invoice or proforma (advance bill before the job), then opens the editor.
  Future<void> _createInvoice() async {
    final proforma = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.receipt_long_outlined, color: AppColors.secondary),
            title: Text('Tax invoice'.tr),
            subtitle: Text('Bill the customer now'.tr),
            onTap: () => Navigator.of(ctx).pop(false),
          ),
          ListTile(
            leading: const Icon(Icons.description_outlined, color: AppColors.secondary),
            title: Text('Proforma invoice'.tr),
            subtitle: Text('For an advance before the job; turns into a tax invoice later'.tr),
            onTap: () => Navigator.of(ctx).pop(true),
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (proforma == null) return;
    await openNewInvoiceEditor(InvoiceEditorScreen(quotationUuid: _uuid, proforma: proforma));
    _load();
  }

  Widget _actions(QuotationModel q) {
    final buttons = <Widget>[];
    void add(String label, IconData icon, VoidCallback onTap, {bool primary = false}) {
      buttons.add(Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: primary
              ? ElevatedButton.icon(
                  onPressed: _busy ? null : onTap,
                  icon: Icon(icon, size: 18),
                  label: Text(label.tr),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                )
              : OutlinedButton.icon(
                  onPressed: _busy ? null : onTap,
                  icon: Icon(icon, size: 18),
                  label: Text(label.tr),
                  style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 12)),
                ),
        ),
      ));
    }

    if (q.status == QuotationStatus.draft) {
      add('Edit', Icons.edit_outlined, _edit);
      add('Send', Icons.send_outlined, _share, primary: true);
    } else {
      if (q.canReject) add('Reject', Icons.thumb_down_alt_outlined, _reject);
      if (q.canRevise) add('Revise', Icons.edit_note, _revise);
      if (q.canAccept) add('Accept', Icons.check_circle_outline, _accept, primary: true);
      if (q.status == QuotationStatus.sent || q.status == QuotationStatus.accepted) {
        add('Share', Icons.share_outlined, _share, primary: !q.canAccept && q.status != QuotationStatus.accepted);
      }
      if (q.status == QuotationStatus.accepted) add('Create LR', Icons.description_outlined, _createLr, primary: true);
      if (q.status == QuotationStatus.accepted) add('Invoice', Icons.receipt_long_outlined, _createInvoice);
    }
    if (buttons.isEmpty) return const SizedBox.shrink();
    return SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(12, 8, 12, 12), child: Row(children: buttons)));
  }
}
