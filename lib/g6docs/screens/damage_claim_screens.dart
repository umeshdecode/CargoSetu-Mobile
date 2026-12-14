import 'package:cargo_setu/documents/linked_documents.dart';
import 'package:cargo_setu/invoice/widgets/invoice_widgets.dart' show DateBox;
import 'package:cargo_setu/lr/widgets/lr_widgets.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/util/dispose_later.dart';
import 'package:cargo_setu/widgets/app_dropdown.dart';
import 'package:cargo_setu/widgets/app_form.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../g6_api.dart';
import '../g6_models.dart';
import '../g6_widgets.dart';

/// Damage claims, newest first. For an LR or a move when [lrUuid] / [shiftingId] is given.
class DamageClaimListScreen extends StatefulWidget {
  final String? lrUuid;
  final int? shiftingId;
  final String? subtitle;
  const DamageClaimListScreen({super.key, this.lrUuid, this.shiftingId, this.subtitle});

  @override
  State<DamageClaimListScreen> createState() => _DamageClaimListScreenState();
}

class _DamageClaimListScreenState extends State<DamageClaimListScreen> {
  final _api = G6Api();
  final _opt = OptionController.to;
  final List<DamageClaim> _items = [];
  String _status = '';
  int _page = 0;
  int _pages = 1;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _opt.load(OptionLists.g6).then((_) {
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
      final p = await _api.claims(status: _status, lrUuid: widget.lrUuid, shiftingId: widget.shiftingId, page: more ? _page + 1 : 0);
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
    final scoped = widget.lrUuid != null || widget.shiftingId != null;
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: g6AppBar('Damage claims'.tr, subtitle: widget.subtitle),
      floatingActionButton: scoped
          ? FloatingActionButton.extended(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              onPressed: () => _open(DamageClaimFormScreen(lrUuid: widget.lrUuid, shiftingId: widget.shiftingId)),
              icon: const Icon(Icons.add),
              label: Text('New claim'.tr),
            )
          : null,
      body: Column(children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Row(children: [
            for (final f in [('', 'All'.tr), for (final o in _opt.list(OptionLists.claimStatus)) (o.code, o.label)])
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text(f.$2),
                  selected: _status == f.$1,
                  onSelected: (_) {
                    setState(() => _status = f.$1);
                    _load();
                  },
                ),
              ),
          ]),
        ),
        if (!scoped)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text('Start a claim from an LR or from a move\'s documents.'.tr,
                style: const TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant)),
          ),
        Expanded(
          child: _items.isEmpty
              ? (_loading || _error != null
                  ? loadingOrError(_error, _load)
                  : Center(child: Text('No claims.'.tr, style: const TextStyle(color: AppColors.onSurfaceVariant))))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: NotificationListener<ScrollNotification>(
                    onNotification: (n) {
                      if (n.metrics.pixels >= n.metrics.maxScrollExtent - 200) _load(more: true);
                      return false;
                    },
                    child: ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
                      itemCount: _items.length,
                      itemBuilder: (_, i) {
                        final c = _items[i];
                        return Card(
                          color: Colors.white,
                          elevation: 0,
                          margin: const EdgeInsets.only(bottom: 8),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                            child: DocRow(
                              title: '${c.displayNo} · ${c.claimantName ?? ''}',
                              subtitle: [formatDay(c.claimDate), c.lrNo == null ? null : 'LR ${c.lrNo}'].whereType<String>().join(' · '),
                              amount: formatInr(c.settledAmount ?? c.claimedTotal),
                              badge: StatusChip(c.statusLabel ?? _opt.labelOf(OptionLists.claimStatus, c.status), optionColor(OptionLists.claimStatus, c.status)),
                              struck: c.status == 'CANCELLED',
                              onTap: () => _open(DamageClaimScreen(uuid: c.uuid!)),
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

/// New claim from an LR (damaged items from its delivery receipt) or a move, or edit an open one.
class DamageClaimFormScreen extends StatefulWidget {
  final String? uuid;
  final String? lrUuid;
  final int? shiftingId;
  const DamageClaimFormScreen({super.key, this.uuid, this.lrUuid, this.shiftingId});

  @override
  State<DamageClaimFormScreen> createState() => _DamageClaimFormScreenState();
}

class _DamageClaimFormScreenState extends State<DamageClaimFormScreen> {
  final _api = G6Api();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _place = TextEditingController();
  final _description = TextEditingController();
  DamageClaim? _c;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    OptionController.to.load(OptionLists.g6).then((_) {
      if (mounted) setState(() {});
    });
    _load();
  }

  @override
  void dispose() {
    disposeLater(() {
      _name.dispose();
      _phone.dispose();
      _address.dispose();
      _place.dispose();
      _description.dispose();
    });
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final c = widget.uuid != null
          ? await _api.claim(widget.uuid!)
          : await _api.claimDraft(lrUuid: widget.lrUuid, shiftingId: widget.shiftingId);
      if (!mounted) return;
      _name.text = c.claimantName ?? '';
      _phone.text = c.claimantPhone ?? '';
      _address.text = c.claimantAddress ?? '';
      _place.text = c.incidentPlace ?? '';
      _description.text = c.description ?? '';
      setState(() => _c = c);
    } catch (e) {
      if (mounted) setState(() => _error = G6Api.messageOf(e));
    }
  }

  Future<void> _editItem(int? index) async {
    final c = _c!;
    final saved = await showModalBottomSheet<ClaimItem>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (_) => _ClaimItemSheet(item: index == null ? ClaimItem(description: '') : c.items[index]),
    );
    if (saved == null) return;
    setState(() => index == null ? c.items.add(saved) : c.items[index] = saved);
  }

  Future<void> _save() async {
    final c = _c;
    if (c == null || _saving) return;
    if (_name.text.trim().isEmpty) return AppSnackbar.error('Enter the claimant\'s name.'.tr);
    if (c.items.isEmpty) return AppSnackbar.error('List at least one damaged item.'.tr);
    c.claimantName = _name.text.trim();
    c.claimantPhone = _phone.text.trim();
    c.claimantAddress = _address.text.trim();
    c.incidentPlace = _place.text.trim();
    c.description = _description.text.trim();
    setState(() => _saving = true);
    try {
      final saved = await _api.saveClaim(c);
      AppSnackbar.success('Claim saved'.tr);
      if (widget.uuid != null) {
        if (mounted) Navigator.of(context).pop(true);
      } else {
        Get.off(() => DamageClaimScreen(uuid: saved.uuid!));
      }
    } catch (e) {
      AppSnackbar.error(G6Api.messageOf(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: g6AppBar(widget.uuid == null ? 'New damage claim'.tr : 'Edit claim'.tr, subtitle: c?.lrNo == null ? null : 'LR ${c!.lrNo}'),
      bottomNavigationBar: c == null ? null : bottomButton(label: 'Save claim'.tr, icon: Icons.check, busy: _saving, onPressed: _save),
      body: c == null
          ? loadingOrError(_error, _load)
          : ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
              AppFormSection(icon: Icons.person_outline, title: 'Claimant'.tr, step: 1, children: [
                AppTextField(label: 'Name'.tr, controller: _name, required: true),
                const SizedBox(height: 12),
                AppTextField(label: 'Phone'.tr, controller: _phone, optional: true, keyboardType: TextInputType.phone),
                const SizedBox(height: 12),
                AppTextField(label: 'Address'.tr, controller: _address, optional: true, maxLines: 2),
              ]),
              const SizedBox(height: 12),
              AppFormSection(icon: Icons.report_outlined, title: 'What happened'.tr, step: 2, children: [
                Row(children: [
                  Expanded(child: DateBox(label: 'Claim date'.tr, value: c.claimDate ?? DateTime.now(), onPicked: (d) => setState(() => c.claimDate = d))),
                  const SizedBox(width: 10),
                  Expanded(
                      child: DateBox(
                          label: 'Incident date'.tr,
                          value: c.incidentDate,
                          last: DateTime.now(),
                          onPicked: (d) => setState(() => c.incidentDate = d))),
                ]),
                const SizedBox(height: 12),
                AppTextField(label: 'Place'.tr, controller: _place, optional: true),
                const SizedBox(height: 12),
                AppTextField(label: 'Description'.tr, controller: _description, optional: true, maxLines: 3),
              ]),
              const SizedBox(height: 12),
              AppFormSection(
                icon: Icons.inventory_2_outlined,
                title: 'Damaged items'.tr,
                subtitle: '${'Claimed'.tr} ${formatInr(c.itemsTotal)}',
                step: 3,
                trailing: TextButton.icon(onPressed: () => _editItem(null), icon: const Icon(Icons.add, size: 18), label: Text('Add'.tr)),
                children: [
                  if (c.items.isEmpty)
                    Text('Add each damaged or missing item with the amount claimed.'.tr,
                        style: const TextStyle(fontSize: 12.5, color: AppColors.onSurfaceVariant)),
                  for (var i = 0; i < c.items.length; i++)
                    Dismissible(
                      key: ObjectKey(c.items[i]),
                      direction: DismissDirection.endToStart,
                      background: Container(
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 16),
                          color: const Color(0xFFFEE2E2),
                          child: const Icon(Icons.delete_outline, color: Color(0xFFB91C1C))),
                      onDismissed: (_) => setState(() => c.items.removeAt(i)),
                      child: InkWell(
                        onTap: () => _editItem(i),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: Row(children: [
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(c.items[i].description, style: const TextStyle(fontWeight: FontWeight.w600)),
                                Text(
                                  ['× ${c.items[i].quantity}', OptionController.to.find(OptionLists.damageType, c.items[i].damageType)?.label, c.items[i].note]
                                      .whereType<String>()
                                      .join(' · '),
                                  style: const TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant),
                                ),
                              ]),
                            ),
                            Text(formatInr(c.items[i].claimedAmount), style: const TextStyle(fontWeight: FontWeight.w700)),
                          ]),
                        ),
                      ),
                    ),
                ],
              ),
            ]),
    );
  }
}

class _ClaimItemSheet extends StatefulWidget {
  final ClaimItem item;
  const _ClaimItemSheet({required this.item});

  @override
  State<_ClaimItemSheet> createState() => _ClaimItemSheetState();
}

class _ClaimItemSheetState extends State<_ClaimItemSheet> {
  late final _desc = TextEditingController(text: widget.item.description);
  late final _qty = TextEditingController(text: '${widget.item.quantity}');
  late final _amount = TextEditingController(text: widget.item.claimedAmount > 0 ? numText(widget.item.claimedAmount) : '');
  late final _note = TextEditingController(text: widget.item.note ?? '');
  late String? _type = widget.item.damageType;

  @override
  void dispose() {
    disposeLater(() {
      _desc.dispose();
      _qty.dispose();
      _amount.dispose();
      _note.dispose();
    });
    super.dispose();
  }

  void _done() {
    if (_desc.text.trim().isEmpty) return AppSnackbar.error('Enter the item name'.tr);
    final amount = double.tryParse(_amount.text.trim()) ?? 0;
    if (amount <= 0) return AppSnackbar.error('Enter the amount claimed.'.tr);
    Navigator.of(context).pop(ClaimItem(
      description: _desc.text.trim(),
      damageType: _type,
      quantity: int.tryParse(_qty.text.trim()) ?? 1,
      claimedAmount: amount,
      note: _note.text.trim().isEmpty ? null : _note.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 16),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          AppTextField(label: 'Item'.tr, controller: _desc, required: true),
          const SizedBox(height: 12),
          AppDropdown<String>(
            label: 'Damage'.tr,
            optional: true,
            clearable: true,
            items: [for (final o in OptionController.to.list(OptionLists.damageType)) AppDropdownItem(value: o.code, label: o.label)],
            value: _type,
            onChanged: (v) => setState(() => _type = v),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: AppTextField(label: 'Quantity'.tr, controller: _qty, digitsOnly: true, optional: true)),
            const SizedBox(width: 10),
            Expanded(child: AppTextField(label: 'Amount claimed (₹)'.tr, controller: _amount, decimal: true, required: true)),
          ]),
          const SizedBox(height: 12),
          AppTextField(label: 'Note'.tr, controller: _note, optional: true),
          const SizedBox(height: 16),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary, minimumSize: const Size.fromHeight(48)),
            onPressed: _done,
            child: Text('Done'.tr),
          ),
        ]),
      ),
    );
  }
}

/// One claim: items, settle (approved per item, payment, voucher), reject, cancel, claim PDF and letter.
class DamageClaimScreen extends StatefulWidget {
  final String uuid;
  const DamageClaimScreen({super.key, required this.uuid});

  @override
  State<DamageClaimScreen> createState() => _DamageClaimScreenState();
}

class _DamageClaimScreenState extends State<DamageClaimScreen> {
  final _api = G6Api();
  final _opt = OptionController.to;
  DamageClaim? _c;
  String? _error;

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
      final c = await _api.claim(widget.uuid);
      if (mounted) setState(() => _c = c);
    } catch (e) {
      if (mounted) setState(() => _error = G6Api.messageOf(e));
    }
  }

  Future<void> _settle() async {
    final body = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (_) => _SettleSheet(claim: _c!),
    );
    if (body == null) return;
    try {
      final c = await _api.settleClaim(widget.uuid, body);
      if (mounted) setState(() => _c = c);
      AppSnackbar.success('Claim settled'.tr);
    } catch (e) {
      AppSnackbar.error(G6Api.messageOf(e));
    }
  }

  Future<void> _reject() async {
    final reason = await askNote(context, title: 'Reject claim'.tr, okLabel: 'Reject'.tr, required: true);
    if (reason == null) return;
    try {
      final c = await _api.rejectClaim(widget.uuid, reason);
      if (mounted) setState(() => _c = c);
    } catch (e) {
      AppSnackbar.error(G6Api.messageOf(e));
    }
  }

  Future<void> _cancel() async {
    final note = await askNote(context, title: 'Cancel claim'.tr, okLabel: 'Cancel it'.tr);
    if (note == null) return;
    try {
      final c = await _api.cancelClaim(widget.uuid, note);
      if (mounted) setState(() => _c = c);
    } catch (e) {
      AppSnackbar.error(G6Api.messageOf(e));
    }
  }

  Future<void> _edit() async {
    final saved = await Get.to<bool>(() => DamageClaimFormScreen(uuid: widget.uuid));
    if (saved == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: g6AppBar(c?.displayNo ?? 'Damage claim'.tr, subtitle: c?.claimantName, actions: [
        if (c != null)
          PopupMenuButton<String>(
            onSelected: (v) => switch (v) {
              'pdf' => pdfFlow(context,
                  title: 'Claim form PDF'.tr,
                  fetch: () => _api.claimPdf(widget.uuid),
                  fileName: 'Claim_${c.displayNo}',
                  phone: c.claimantPhone,
                  text: 'Damage claim @no for @amount'.trParams({'no': c.displayNo, 'amount': formatInr(c.claimedTotal)})),
              'letter' => pdfFlow(context,
                  title: 'Settlement letter PDF'.tr,
                  fetch: () => _api.settlementLetterPdf(widget.uuid),
                  fileName: 'Claim_letter_${c.displayNo}',
                  phone: c.claimantPhone,
                  text: 'Letter about your claim @no'.trParams({'no': c.displayNo})),
              'edit' => _edit(),
              'cancel' => _cancel(),
              _ => null,
            },
            itemBuilder: (_) => [
              PopupMenuItem(value: 'pdf', child: Text('Claim form PDF'.tr)),
              if (c.hasLetter) PopupMenuItem(value: 'letter', child: Text('Settlement letter PDF'.tr)),
              if (c.isFiled) PopupMenuItem(value: 'edit', child: Text('Edit claim'.tr)),
              if (c.isFiled) PopupMenuItem(value: 'cancel', child: Text('Cancel claim'.tr)),
            ],
          ),
      ]),
      bottomNavigationBar: c != null && c.isFiled
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Row(children: [
                  Expanded(
                    child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                        onPressed: _reject,
                        icon: const Icon(Icons.close),
                        label: Text('Reject'.tr)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: AppColors.primary, minimumSize: const Size.fromHeight(50)),
                        onPressed: _settle,
                        icon: const Icon(Icons.handshake_outlined),
                        label: Text('Settle'.tr)),
                  ),
                ]),
              ),
            )
          : null,
      body: c == null
          ? loadingOrError(_error, _load)
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
                LrCard(
                  title: 'Claim'.tr,
                  icon: Icons.report_outlined,
                  trailing: StatusChip(c.statusLabel ?? _opt.labelOf(OptionLists.claimStatus, c.status), optionColor(OptionLists.claimStatus, c.status)),
                  children: [
                    InfoLine('Claimant'.tr, c.claimantName, bold: true),
                    InfoLine('Phone'.tr, c.claimantPhone),
                    InfoLine('Claim date'.tr, formatDay(c.claimDate)),
                    InfoLine('Incident'.tr, [formatDay(c.incidentDate), c.incidentPlace].whereType<String>().join(' · ')),
                    if (c.lrNo != null) InfoLine('LR'.tr, c.lrNo),
                    if (c.insuranceNo != null) InfoLine('Insurance'.tr, c.insuranceNo),
                    if (c.description != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(c.description!)),
                  ],
                ),
                LrCard(
                  title: 'Items'.tr,
                  icon: Icons.inventory_2_outlined,
                  trailing: Text(formatInr(c.claimedTotal), style: const TextStyle(fontWeight: FontWeight.w800)),
                  children: [
                    for (final i in c.items)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(children: [
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(i.description, style: const TextStyle(fontWeight: FontWeight.w600)),
                              Text(['× ${i.quantity}', i.damageTypeLabel, i.note].whereType<String>().join(' · '),
                                  style: const TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant)),
                            ]),
                          ),
                          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                            Text(formatInr(i.claimedAmount)),
                            if (i.approvedAmount != null)
                              Text('${'Approved'.tr} ${formatInr(i.approvedAmount)}',
                                  style: const TextStyle(fontSize: 12, color: Color(0xFF15803D), fontWeight: FontWeight.w700)),
                          ]),
                        ]),
                      ),
                  ],
                ),
                if (c.status == 'SETTLED')
                  LrCard(title: 'Settlement'.tr, icon: Icons.handshake_outlined, children: [
                    InfoLine('Approved'.tr, formatInr(c.approvedTotal)),
                    InfoLine('Paid'.tr, formatInr(c.settledAmount), bold: true),
                    InfoLine('Paid on'.tr, formatDay(c.settledOn)),
                    InfoLine('Mode'.tr, [c.settlementModeLabel, c.settlementRef].whereType<String>().join(' · ')),
                    if (c.voucherNo != null) InfoLine('Voucher'.tr, c.voucherNo),
                    if (c.settlementNote != null) Text(c.settlementNote!),
                  ]),
                if (c.status == 'REJECTED')
                  LrCard(title: 'Rejected'.tr, icon: Icons.close, children: [Text(c.rejectReason ?? '')]),
                if (c.status == 'CANCELLED')
                  LrCard(title: 'Cancelled'.tr, icon: Icons.block, children: [if (c.cancelNote != null) Text(c.cancelNote!)]),
                LinkedDocumentsCard(type: DocType.damageClaim, uuid: widget.uuid, refreshKey: c),
              ]),
            ),
    );
  }
}

/// Settle: approved amount per item (defaults to claimed), amount paid, mode, reference, voucher.
class _SettleSheet extends StatefulWidget {
  final DamageClaim claim;
  const _SettleSheet({required this.claim});

  @override
  State<_SettleSheet> createState() => _SettleSheetState();
}

class _SettleSheetState extends State<_SettleSheet> {
  late final List<TextEditingController> _approved =
      [for (final i in widget.claim.items) TextEditingController(text: numText(i.approvedAmount ?? i.claimedAmount))];
  late final _paid = TextEditingController(text: numText(widget.claim.claimedTotal));
  final _ref = TextEditingController();
  final _note = TextEditingController();
  String? _mode = OptionController.to.defaultCode(OptionLists.paymentMode);
  DateTime _on = DateTime.now();
  bool _voucher = true;
  bool _paidTouched = false;

  @override
  void dispose() {
    disposeLater(() {
      for (final c in _approved) {
        c.dispose();
      }
      _paid.dispose();
      _ref.dispose();
      _note.dispose();
    });
    super.dispose();
  }

  double get _approvedTotal => _approved.fold(0, (s, c) => s + (double.tryParse(c.text.trim()) ?? 0));

  void _done() {
    final paid = double.tryParse(_paid.text.trim());
    if (paid == null || paid < 0) return AppSnackbar.error('Enter the amount paid.'.tr);
    Navigator.of(context).pop({
      'approvedAmounts': [for (final c in _approved) double.tryParse(c.text.trim()) ?? 0],
      'settledAmount': paid,
      'paymentMode': _mode,
      'referenceNo': _ref.text.trim(),
      'settledOn': apiDay(_on),
      'note': _note.text.trim(),
      'createVoucher': _voucher && paid > 0,
    });
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.claim.items;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 16),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Settle claim'.tr, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 8),
          for (var i = 0; i < items.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(children: [
                Expanded(
                    child: Text('${items[i].description}\n${'Claimed'.tr} ${formatInr(items[i].claimedAmount)}',
                        style: const TextStyle(fontSize: 13))),
                SizedBox(
                  width: 130,
                  child: AppTextField(
                    label: 'Approved (₹)'.tr,
                    controller: _approved[i],
                    decimal: true,
                    onChanged: (_) => setState(() {
                      if (!_paidTouched) _paid.text = numText(_approvedTotal);
                    }),
                  ),
                ),
              ]),
            ),
          Text('${'Approved'.tr}: ${formatInr(_approvedTotal)}', style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
                child: AppTextField(
                    label: 'Amount paid (₹)'.tr, controller: _paid, decimal: true, required: true, onChanged: (_) => _paidTouched = true)),
            const SizedBox(width: 10),
            Expanded(child: DateBox(label: 'Paid on'.tr, value: _on, last: DateTime.now(), onPicked: (d) => setState(() => _on = d))),
          ]),
          const SizedBox(height: 12),
          AppDropdown<String>(
            label: 'Payment mode'.tr,
            items: [for (final o in OptionController.to.list(OptionLists.paymentMode)) AppDropdownItem(value: o.code, label: o.label)],
            value: _mode,
            onChanged: (v) => setState(() => _mode = v),
          ),
          const SizedBox(height: 12),
          AppTextField(label: 'Reference number'.tr, controller: _ref, optional: true),
          const SizedBox(height: 12),
          AppTextField(label: 'Note'.tr, controller: _note, optional: true, maxLines: 2),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _voucher,
            onChanged: (v) => setState(() => _voucher = v),
            title: Text('Make a payment voucher'.tr),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary, minimumSize: const Size.fromHeight(48)),
            onPressed: _done,
            child: Text('Settle'.tr),
          ),
        ]),
      ),
    );
  }
}
