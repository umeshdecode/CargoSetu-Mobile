import 'package:cargo_setu/documents/linked_documents.dart';
import 'package:cargo_setu/invoice/widgets/invoice_widgets.dart' show DateBox;
import 'package:cargo_setu/lr/widgets/lr_widgets.dart';
import 'package:cargo_setu/lr/widgets/signature_pad.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart' show OptionLists;
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/util/dispose_later.dart';
import 'package:cargo_setu/util/open_file.dart' show whatsAppNumber;
import 'package:cargo_setu/widgets/app_form.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../g6_api.dart';
import '../g6_models.dart';
import '../g6_widgets.dart';

/// New service agreement from a quotation or a move: scope and price from the quotation, terms
/// from AGREEMENT_CLAUSE (each can be edited or left out).
class AgreementFormScreen extends StatefulWidget {
  final String? quotationUuid;
  final int? shiftingId;
  const AgreementFormScreen({super.key, this.quotationUuid, this.shiftingId});

  @override
  State<AgreementFormScreen> createState() => _AgreementFormScreenState();
}

class _AgreementFormScreenState extends State<AgreementFormScreen> {
  final _api = G6Api();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _address = TextEditingController();
  final _total = TextEditingController();
  final _advance = TextEditingController();
  final _terms = TextEditingController();
  ServiceAgreement? _a;
  final Set<int> _dropped = {};
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    disposeLater(() {
      for (final c in [_name, _phone, _email, _address, _total, _advance, _terms]) {
        c.dispose();
      }
    });
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final a = await _api.agreementDraft(quotationUuid: widget.quotationUuid, shiftingId: widget.shiftingId);
      if (!mounted) return;
      _name.text = a.customerName ?? '';
      _phone.text = a.customerPhone ?? '';
      _email.text = a.customerEmail ?? '';
      _address.text = a.customerAddress ?? '';
      _total.text = a.totalAmount == null ? '' : numText(a.totalAmount);
      _advance.text = a.advanceAmount == null ? '' : numText(a.advanceAmount);
      _terms.text = a.paymentTerms ?? '';
      setState(() => _a = a);
    } catch (e) {
      if (mounted) setState(() => _error = G6Api.messageOf(e));
    }
  }

  Future<void> _editScope(int? i) async {
    final a = _a!;
    final line = i == null ? ScopeLine(description: '') : a.scope[i];
    final d = TextEditingController(text: line.description);
    final amt = TextEditingController(text: line.amount == null ? '' : numText(line.amount));
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Work'.tr),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: d, maxLines: 2, decoration: InputDecoration(labelText: 'Description'.tr)),
          TextField(controller: amt, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: 'Amount (₹)'.tr)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text('Back'.tr)),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text('Done'.tr)),
        ],
      ),
    );
    final text = d.text.trim();
    final amount = double.tryParse(amt.text.trim());
    Future<void>.delayed(const Duration(milliseconds: 800), () {
      d.dispose();
      amt.dispose();
    });
    if (ok != true || text.isEmpty) return;
    setState(() => i == null ? a.scope.add(ScopeLine(description: text, amount: amount)) : a.scope[i] = ScopeLine(description: text, amount: amount));
  }

  Future<void> _editClause(int i) async {
    final c = _a!.clauses[i];
    final t = TextEditingController(text: c.text);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(c.title),
        content: TextField(controller: t, maxLines: 6),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text('Back'.tr)),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text('Done'.tr)),
        ],
      ),
    );
    final text = t.text.trim();
    Future<void>.delayed(const Duration(milliseconds: 800), t.dispose);
    if (ok == true && text.isNotEmpty) setState(() => c.text = text);
  }

  Future<void> _save() async {
    final a = _a;
    if (a == null || _saving) return;
    if (_name.text.trim().isEmpty) return AppSnackbar.error('Enter the customer\'s name.'.tr);
    a.customerName = _name.text.trim();
    a.customerPhone = _phone.text.trim();
    a.customerEmail = _email.text.trim();
    a.customerAddress = _address.text.trim();
    a.totalAmount = double.tryParse(_total.text.trim());
    a.advanceAmount = double.tryParse(_advance.text.trim());
    a.paymentTerms = _terms.text.trim();
    a.clauses = [for (var i = 0; i < a.clauses.length; i++) if (!_dropped.contains(i)) a.clauses[i]];
    setState(() => _saving = true);
    try {
      final saved = await _api.createAgreement(a);
      AppSnackbar.success('Agreement saved'.tr);
      Get.off(() => ServiceAgreementScreen(uuid: saved.uuid!));
    } catch (e) {
      AppSnackbar.error(G6Api.messageOf(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = _a;
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: g6AppBar('Service agreement'.tr, subtitle: a == null ? null : [a.fromCity, a.toCity].whereType<String>().join(' → ')),
      bottomNavigationBar: a == null ? null : bottomButton(label: 'Save agreement'.tr, icon: Icons.check, busy: _saving, onPressed: _save),
      body: a == null
          ? loadingOrError(_error, _load)
          : ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
              AppFormSection(icon: Icons.person_outline, title: 'Customer'.tr, step: 1, children: [
                AppTextField(label: 'Customer name'.tr, controller: _name, required: true),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(child: AppTextField(label: 'Phone'.tr, controller: _phone, optional: true, keyboardType: TextInputType.phone)),
                  const SizedBox(width: 10),
                  Expanded(child: AppTextField(label: 'Email'.tr, controller: _email, optional: true, keyboardType: TextInputType.emailAddress)),
                ]),
                const SizedBox(height: 12),
                AppTextField(label: 'Address'.tr, controller: _address, optional: true, maxLines: 2),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(child: DateBox(label: 'Agreement date'.tr, value: a.agreementDate ?? DateTime.now(), onPicked: (d) => setState(() => a.agreementDate = d))),
                  const SizedBox(width: 10),
                  Expanded(
                      child: DateBox(
                          label: 'Service date'.tr,
                          value: a.serviceDate,
                          last: DateTime(DateTime.now().year + 2),
                          onPicked: (d) => setState(() => a.serviceDate = d))),
                ]),
              ]),
              const SizedBox(height: 12),
              AppFormSection(
                icon: Icons.checklist,
                title: 'Scope of work'.tr,
                step: 2,
                trailing: TextButton.icon(onPressed: () => _editScope(null), icon: const Icon(Icons.add, size: 18), label: Text('Add'.tr)),
                children: [
                  for (var i = 0; i < a.scope.length; i++)
                    Dismissible(
                      key: ObjectKey(a.scope[i]),
                      direction: DismissDirection.endToStart,
                      onDismissed: (_) => setState(() => a.scope.removeAt(i)),
                      background: Container(color: const Color(0xFFFEE2E2)),
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        onTap: () => _editScope(i),
                        title: Text(a.scope[i].description),
                        trailing: a.scope[i].amount == null ? null : Text(formatInr(a.scope[i].amount)),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Row(children: [
                    Expanded(child: AppTextField(label: 'Total price (₹)'.tr, controller: _total, decimal: true, optional: true)),
                    const SizedBox(width: 10),
                    Expanded(child: AppTextField(label: 'Advance (₹)'.tr, controller: _advance, decimal: true, optional: true)),
                  ]),
                  const SizedBox(height: 12),
                  AppTextField(label: 'Payment terms'.tr, controller: _terms, optional: true, maxLines: 2),
                ],
              ),
              const SizedBox(height: 12),
              AppFormSection(
                icon: Icons.gavel_outlined,
                title: 'Terms and conditions'.tr,
                subtitle: 'Untick a term to leave it out. Tap to change its words.'.tr,
                step: 3,
                children: [
                  for (var i = 0; i < a.clauses.length; i++)
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: !_dropped.contains(i),
                      onChanged: (v) => setState(() => v == true ? _dropped.remove(i) : _dropped.add(i)),
                      title: Text(a.clauses[i].title, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: GestureDetector(
                        onTap: () => _editClause(i),
                        child: Text(a.clauses[i].text, maxLines: 4, overflow: TextOverflow.ellipsis),
                      ),
                    ),
                ],
              ),
            ]),
    );
  }
}

/// One agreement: scope, terms, signature state; send the signing link or sign on this phone; PDF.
class ServiceAgreementScreen extends StatefulWidget {
  final String uuid;
  const ServiceAgreementScreen({super.key, required this.uuid});

  @override
  State<ServiceAgreementScreen> createState() => _ServiceAgreementScreenState();
}

class _ServiceAgreementScreenState extends State<ServiceAgreementScreen> {
  final _api = G6Api();
  final _opt = OptionController.to;
  ServiceAgreement? _a;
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
      final a = await _api.agreement(widget.uuid);
      if (mounted) setState(() => _a = a);
    } catch (e) {
      if (mounted) setState(() => _error = G6Api.messageOf(e));
    }
  }

  Future<void> _sendLink() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final a = await _api.sendSignLink(widget.uuid);
      if (!mounted) return;
      setState(() => _a = a);
      await _share(a);
    } catch (e) {
      AppSnackbar.error(G6Api.messageOf(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share(ServiceAgreement a) async {
    final url = a.signUrl;
    if (url == null) return;
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            title: Text('Signing link'.tr, style: const TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Text(url, maxLines: 2, overflow: TextOverflow.ellipsis),
          ),
          ListTile(
              leading: const Icon(Icons.chat_outlined, color: Color(0xFF16A34A)),
              title: Text('Send on WhatsApp'.tr),
              onTap: () => Navigator.of(ctx).pop('whatsapp')),
          ListTile(leading: const Icon(Icons.copy_outlined), title: Text('Copy link'.tr), onTap: () => Navigator.of(ctx).pop('copy')),
        ]),
      ),
    );
    if (action == 'copy') {
      await Clipboard.setData(ClipboardData(text: url));
      AppSnackbar.success('Link copied'.tr);
    } else if (action == 'whatsapp') {
      final text = 'Please read and sign our service agreement @no here: @url'.trParams({'no': a.displayNo, 'url': url});
      final uri = Uri.parse('https://wa.me/${whatsAppNumber(a.customerPhone)}?text=${Uri.encodeComponent(text)}');
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) AppSnackbar.error('Could not open WhatsApp'.tr);
    }
  }

  Future<void> _signHere() async {
    final a = _a!;
    final res = await showModalBottomSheet<(String, dynamic)>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (_) => _SignSheet(name: a.customerName ?? ''),
    );
    if (res == null) return;
    setState(() => _busy = true);
    try {
      final signed = await _api.signInPerson(widget.uuid, res.$1, res.$2);
      if (mounted) setState(() => _a = signed);
      AppSnackbar.success('Agreement signed'.tr);
    } catch (e) {
      AppSnackbar.error(G6Api.messageOf(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancel() async {
    final note = await askNote(context, title: 'Cancel agreement'.tr, okLabel: 'Cancel it'.tr);
    if (note == null) return;
    try {
      final a = await _api.cancelAgreement(widget.uuid, note);
      if (mounted) setState(() => _a = a);
    } catch (e) {
      AppSnackbar.error(G6Api.messageOf(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = _a;
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: g6AppBar(a?.displayNo ?? 'Service agreement'.tr, subtitle: a?.customerName, actions: [
        if (a != null)
          IconButton(
            tooltip: 'PDF'.tr,
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: () => pdfFlow(context,
                title: 'Agreement PDF'.tr,
                fetch: () => _api.agreementPdf(widget.uuid),
                fileName: 'Agreement_${a.displayNo}',
                phone: a.customerPhone,
                text: 'Service agreement @no'.trParams({'no': a.displayNo})),
          ),
        if (a != null && a.isPending) IconButton(tooltip: 'Cancel agreement'.tr, onPressed: _cancel, icon: const Icon(Icons.block)),
      ]),
      bottomNavigationBar: a != null && a.isPending
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Row(children: [
                  Expanded(
                    child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                        onPressed: _busy ? null : (a.signUrl != null ? () => _share(a) : _sendLink),
                        icon: const Icon(Icons.link),
                        label: Text(a.signUrl != null ? 'Share link'.tr : 'Send link'.tr)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: AppColors.primary, minimumSize: const Size.fromHeight(50)),
                        onPressed: _busy ? null : _signHere,
                        icon: const Icon(Icons.draw_outlined),
                        label: Text('Sign here'.tr)),
                  ),
                ]),
              ),
            )
          : null,
      body: a == null
          ? loadingOrError(_error, _load)
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
                LrCard(
                  title: 'Agreement'.tr,
                  icon: Icons.handshake_outlined,
                  trailing: StatusChip(a.statusLabel ?? _opt.labelOf(OptionLists.agreementStatus, a.status), optionColor(OptionLists.agreementStatus, a.status)),
                  children: [
                    InfoLine('Customer'.tr, a.customerName, bold: true),
                    InfoLine('Phone'.tr, a.customerPhone),
                    InfoLine('Route'.tr, [a.fromCity, a.toCity].whereType<String>().join(' → ')),
                    InfoLine('Service date'.tr, formatDay(a.serviceDate)),
                    if (a.quotationNo != null) InfoLine('Quotation'.tr, a.quotationNo),
                    InfoLine('Total price'.tr, formatInr(a.totalAmount), bold: true),
                    InfoLine('Advance'.tr, formatInr(a.advanceAmount)),
                  ],
                ),
                if (a.signed)
                  LrCard(title: 'Signed'.tr, icon: Icons.verified_outlined, children: [
                    InfoLine('Signed by'.tr, a.signerName, bold: true),
                    InfoLine('Signed on'.tr, a.signedAt == null ? '-' : '${formatDay(a.signedAt)} ${TimeOfDay.fromDateTime(a.signedAt!).format(context)}'),
                    InfoLine('How'.tr, a.signMethod == 'LINK' ? 'On the link'.tr : 'In person'.tr),
                    if (a.contentHash != null)
                      Text('${'Fingerprint'.tr}: ${a.contentHash!.length > 16 ? a.contentHash!.substring(0, 16) : a.contentHash!}…',
                          style: const TextStyle(fontSize: 11.5, color: AppColors.onSurfaceVariant)),
                  ]),
                if (a.isPending && a.signUrl != null)
                  LrCard(title: 'Signing link'.tr, icon: Icons.link, children: [
                    Text(a.signUrl!, style: const TextStyle(fontSize: 12.5)),
                    InfoLine('Open till'.tr, formatDay(a.signUrlExpiresAt)),
                  ]),
                if (a.status == 'CANCELLED')
                  LrCard(title: 'Cancelled'.tr, icon: Icons.block, children: [if (a.cancelNote != null) Text(a.cancelNote!)]),
                LrCard(title: 'Scope of work'.tr, icon: Icons.checklist, children: [
                  for (final s in a.scope)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(children: [
                        Expanded(child: Text(s.description)),
                        if (s.amount != null) Text(formatInr(s.amount)),
                      ]),
                    ),
                  if (a.paymentTerms != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(a.paymentTerms!)),
                ]),
                LrCard(title: 'Terms and conditions'.tr, icon: Icons.gavel_outlined, children: [
                  for (final (i, c) in a.clauses.indexed)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Text.rich(TextSpan(children: [
                        TextSpan(text: '${i + 1}. ${c.title}\n', style: const TextStyle(fontWeight: FontWeight.w700)),
                        TextSpan(text: c.text, style: const TextStyle(fontSize: 12.5)),
                      ])),
                    ),
                ]),
                LinkedDocumentsCard(type: DocType.serviceAgreement, uuid: widget.uuid, refreshKey: a),
              ]),
            ),
    );
  }
}

/// The customer signs on this phone: name and finger signature. Pops (name, PNG bytes).
class _SignSheet extends StatefulWidget {
  final String name;
  const _SignSheet({required this.name});

  @override
  State<_SignSheet> createState() => _SignSheetState();
}

class _SignSheetState extends State<_SignSheet> {
  late final _name = TextEditingController(text: widget.name);
  final _sig = SignatureController();
  bool _agree = false;

  @override
  void dispose() {
    _sig.dispose();
    disposeLater(_name.dispose);
    super.dispose();
  }

  Future<void> _done() async {
    if (_name.text.trim().isEmpty) return AppSnackbar.error('Enter the name of the person signing.'.tr);
    if (!_agree) return AppSnackbar.error('The customer must agree to the terms.'.tr);
    if (_sig.isEmpty) return AppSnackbar.error('Please sign in the box.'.tr);
    final png = await _sig.toPng();
    if (png == null || !mounted) return;
    Navigator.of(context).pop((_name.text.trim(), png));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 16),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Customer signs the agreement'.tr, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 12),
          AppTextField(label: 'Name of the person signing'.tr, controller: _name, required: true),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _agree,
            onChanged: (v) => setState(() => _agree = v ?? false),
            title: Text('I have read and agree to the scope, price and terms above.'.tr, style: const TextStyle(fontSize: 13.5)),
          ),
          Row(children: [
            Expanded(child: Text('Signature'.tr, style: const TextStyle(fontWeight: FontWeight.w700))),
            TextButton(onPressed: _sig.clear, child: Text('Clear'.tr)),
          ]),
          SignaturePad(controller: _sig),
          const SizedBox(height: 16),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary, minimumSize: const Size.fromHeight(48)),
            onPressed: _done,
            child: Text('Sign agreement'.tr),
          ),
        ]),
      ),
    );
  }
}

/// Opens the latest live agreement of a quotation, or a new one made from it.
Future<void> openAgreementForQuotation(String quotationUuid) async {
  try {
    final page = await G6Api().agreements(quotationUuid: quotationUuid);
    final live = page.items.where((a) => a.status != 'CANCELLED').toList();
    if (live.isNotEmpty) {
      await Get.to(() => ServiceAgreementScreen(uuid: live.first.uuid!));
    } else {
      await Get.to(() => AgreementFormScreen(quotationUuid: quotationUuid));
    }
  } catch (e) {
    AppSnackbar.error(G6Api.messageOf(e));
  }
}
