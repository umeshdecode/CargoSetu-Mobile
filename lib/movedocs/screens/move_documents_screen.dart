import 'package:cargo_setu/lr/widgets/lr_widgets.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/util/open_file.dart' show whatsAppNumber;
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:cargo_setu/g6docs/g6_api.dart';
import 'package:cargo_setu/g6docs/g6_models.dart';
import 'package:cargo_setu/g6docs/screens/agreement_screens.dart';
import 'package:cargo_setu/g6docs/screens/claim_pack_screen.dart';
import 'package:cargo_setu/g6docs/screens/damage_claim_screens.dart';
import 'package:cargo_setu/g6docs/screens/transit_insurance_screens.dart';

import '../move_docs_api.dart';
import '../move_docs_model.dart';
import 'goods_declaration_form_screen.dart';
import 'goods_declaration_screen.dart';
import 'vehicle_report_form_screen.dart';
import 'vehicle_report_screen.dart';

/// The documents of one move (Phase G4c): customer survey links, household goods declarations and
/// vehicle condition reports. Pops with true when a survey was filled, so the packing list reloads.
class MoveDocumentsScreen extends StatefulWidget {
  final int shiftingId;
  final String? customerName;
  final String? customerPhone;
  final String? route;
  const MoveDocumentsScreen({super.key, required this.shiftingId, this.customerName, this.customerPhone, this.route});

  @override
  State<MoveDocumentsScreen> createState() => _MoveDocumentsScreenState();
}

class _MoveDocumentsScreenState extends State<MoveDocumentsScreen> {
  final _api = MoveDocsApi();
  List<SurveyLink>? _links;
  List<GoodsDeclaration>? _declarations;
  List<VehicleReport>? _vehicles;
  List<ServiceAgreement> _agreements = const [];
  List<TransitInsurance> _insurances = const [];
  List<DamageClaim> _claims = const [];
  String? _error;
  bool _busy = false;
  int _submittedAtStart = -1;

  @override
  void initState() {
    super.initState();
    _load();
  }

  int get _submitted => (_links ?? const []).where((l) => l.state == 'SUBMITTED').length;

  Future<void> _load() async {
    try {
      final r = await Future.wait([
        _api.surveyLinks(widget.shiftingId),
        _api.declarations(widget.shiftingId),
        _api.vehicleReports(shiftId: widget.shiftingId),
      ]);
      if (!mounted) return;
      setState(() {
        _links = r[0] as List<SurveyLink>;
        _declarations = r[1] as List<GoodsDeclaration>;
        _vehicles = r[2] as List<VehicleReport>;
        _error = null;
        if (_submittedAtStart < 0) _submittedAtStart = _submitted;
      });
      _loadG6();
    } catch (e) {
      if (mounted) setState(() => _error = MoveDocsApi.messageOf(e));
    }
  }

  /// Agreements, insurance and claims (Phase G6). A failure here (e.g. no permission) leaves
  /// those cards empty instead of hiding the move's other documents.
  Future<void> _loadG6() async {
    final g6 = G6Api();
    final id = widget.shiftingId;
    final results = await Future.wait<Object?>([
      g6.agreements(shiftingId: id).then<Object?>((p) => p.items).catchError((_) => null),
      g6.insurances(id).then<Object?>((l) => l).catchError((_) => null),
      g6.claims(shiftingId: id).then<Object?>((p) => p.items).catchError((_) => null),
    ]);
    if (!mounted) return;
    setState(() {
      _agreements = (results[0] as List<ServiceAgreement>?) ?? const [];
      _insurances = (results[1] as List<TransitInsurance>?) ?? const [];
      _claims = (results[2] as List<DamageClaim>?) ?? const [];
    });
  }

  Future<void> _newSurveyLink() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final link = await _api.createSurveyLink(widget.shiftingId);
      await _load();
      if (mounted) await _shareLink(link);
    } catch (e) {
      AppSnackbar.error(MoveDocsApi.messageOf(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _linkText(SurveyLink l) => 'Please list the goods you want moved, room by room, on this page: @url'.trParams({'url': l.url});

  Future<void> _shareLink(SurveyLink l) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            title: Text('Send survey link'.tr, style: const TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Text(l.url, maxLines: 2, overflow: TextOverflow.ellipsis),
          ),
          ListTile(
            leading: const Icon(Icons.chat_outlined, color: Color(0xFF16A34A)),
            title: Text('Send on WhatsApp'.tr),
            onTap: () => Navigator.of(ctx).pop('whatsapp'),
          ),
          ListTile(
            leading: const Icon(Icons.copy_outlined),
            title: Text('Copy link'.tr),
            onTap: () => Navigator.of(ctx).pop('copy'),
          ),
        ]),
      ),
    );
    if (action == 'copy') {
      await Clipboard.setData(ClipboardData(text: l.url));
      AppSnackbar.success('Link copied'.tr);
    } else if (action == 'whatsapp') {
      final url = Uri.parse('https://wa.me/${whatsAppNumber(widget.customerPhone)}?text=${Uri.encodeComponent(_linkText(l))}');
      if (!await launchUrl(url, mode: LaunchMode.externalApplication)) AppSnackbar.error('Could not open WhatsApp'.tr);
    }
  }

  Future<void> _revoke(SurveyLink l) async {
    try {
      await _api.revokeSurveyLink(l.token);
      AppSnackbar.success('Link stopped'.tr);
      _load();
    } catch (e) {
      AppSnackbar.error(MoveDocsApi.messageOf(e));
    }
  }

  Future<void> _open(Widget screen) async {
    await Get.to(() => screen);
    _load();
  }

  void _close() => Navigator.of(context).pop(_submitted > _submittedAtStart);

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Scaffold(
        backgroundColor: AppColors.surface,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          elevation: 0,
          iconTheme: const IconThemeData(color: AppColors.primary),
          leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: _close),
          title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Move documents'.tr, style: const TextStyle(color: AppColors.primary, fontSize: 18, fontWeight: FontWeight.w700)),
            if ((widget.customerName ?? '').isNotEmpty || (widget.route ?? '').isNotEmpty)
              Text([widget.customerName, widget.route].where((e) => (e ?? '').isNotEmpty).join(' · '),
                  style: const TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant)),
          ]),
        ),
        body: _links == null
            ? Center(
                child: _error == null
                    ? const CircularProgressIndicator()
                    : Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(_error!, textAlign: TextAlign.center),
                        TextButton(onPressed: _load, child: Text('Try again'.tr)),
                      ]),
              )
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
                  _surveyCard(),
                  _declarationCard(),
                  _vehicleCard(),
                  _agreementCard(),
                  _insuranceCard(),
                  _claimCard(),
                  _packCard(),
                ]),
              ),
      ),
    );
  }

  Widget _addButton(String label, VoidCallback onTap) => TextButton.icon(
        onPressed: _busy ? null : onTap,
        icon: const Icon(Icons.add, size: 18),
        label: Text(label),
      );

  Widget _surveyCard() {
    final links = _links!;
    return LrCard(
      title: 'Customer survey link'.tr,
      icon: Icons.link,
      trailing: _addButton('New link'.tr, _newSurveyLink),
      children: [
        Text('The customer lists their goods on a web page, no app needed. The items come into this packing list.'.tr,
            style: const TextStyle(fontSize: 12.5, color: AppColors.onSurfaceVariant)),
        for (final l in links.take(5))
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(children: [
              _stateChip(l.state),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  switch (l.state) {
                    'SUBMITTED' => '@n items sent on @date'.trParams({'n': '${l.itemCount ?? 0}', 'date': formatDay(l.submittedAt)}),
                    'ACTIVE' => 'Open till @date'.trParams({'date': formatDay(l.expiresAt)}),
                    _ => 'Made on @date'.trParams({'date': formatDay(l.createdAt)}),
                  },
                  style: const TextStyle(fontSize: 12.5),
                ),
              ),
              if (l.isOpen) ...[
                IconButton(tooltip: 'Share'.tr, visualDensity: VisualDensity.compact, onPressed: () => _shareLink(l), icon: const Icon(Icons.share_outlined, size: 20)),
                IconButton(tooltip: 'Stop link'.tr, visualDensity: VisualDensity.compact, onPressed: () => _revoke(l), icon: const Icon(Icons.link_off, size: 20)),
              ],
            ]),
          ),
        for (final l in links.where((l) => (l.customerNote ?? '').isNotEmpty).take(2))
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('“${l.customerNote}”', style: const TextStyle(fontSize: 12.5, fontStyle: FontStyle.italic)),
          ),
      ],
    );
  }

  Widget _stateChip(String state) {
    final (label, color) = switch (state) {
      'ACTIVE' => ('Open'.tr, const Color(0xFF2563EB)),
      'SUBMITTED' => ('Filled'.tr, const Color(0xFF16A34A)),
      'EXPIRED' => ('Expired'.tr, const Color(0xFF6B7280)),
      _ => ('Stopped'.tr, const Color(0xFF6B7280)),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
      child: Text(label, style: TextStyle(color: color, fontSize: 11.5, fontWeight: FontWeight.w700)),
    );
  }

  Widget _declarationCard() {
    final list = _declarations!;
    return LrCard(
      title: 'Goods declarations'.tr,
      icon: Icons.assignment_outlined,
      trailing: _addButton('New'.tr, () => _open(GoodsDeclarationFormScreen(shiftingId: widget.shiftingId))),
      children: [
        if (list.isEmpty)
          Text('The customer declares the goods and their value, and signs. Made from the packing list.'.tr,
              style: const TextStyle(fontSize: 12.5, color: AppColors.onSurfaceVariant)),
        for (final d in list)
          _row(
            title: d.displayNo,
            subtitle: '${formatDay(d.declarationDate)} · ${'@n pieces'.trParams({'n': '${d.totalPieces}'})}',
            amount: formatInr(d.totalValue),
            cancelled: d.isCancelled,
            onTap: () => _open(GoodsDeclarationScreen(uuid: d.uuid!)),
          ),
      ],
    );
  }

  Widget _vehicleCard() {
    final list = _vehicles!;
    return LrCard(
      title: 'Vehicle condition reports'.tr,
      icon: Icons.directions_car_outlined,
      trailing: _addButton('New'.tr, () => _open(VehicleReportFormScreen(shiftingId: widget.shiftingId))),
      children: [
        if (list.isEmpty)
          Text('For a car or bike in the move: checklist, damage marks, photos and signatures, at pickup and at delivery.'.tr,
              style: const TextStyle(fontSize: 12.5, color: AppColors.onSurfaceVariant)),
        for (final v in list)
          _row(
            title: '${v.displayNo} · ${v.registrationNo ?? ''}',
            subtitle: [v.stageLabel, v.vehicleTypeLabel, formatDay(v.inspectedAt)].whereType<String>().join(' · '),
            amount: v.marks.isEmpty ? null : '@n marks'.trParams({'n': '${v.marks.length}'}),
            cancelled: v.isCancelled,
            onTap: () => _open(VehicleReportScreen(uuid: v.uuid!)),
          ),
      ],
    );
  }

  Widget _agreementCard() => LrCard(
        title: 'Service agreements'.tr,
        icon: Icons.handshake_outlined,
        trailing: _addButton('New'.tr, () => _open(AgreementFormScreen(shiftingId: widget.shiftingId))),
        children: [
          if (_agreements.isEmpty)
            Text('Scope, price and terms the customer signs on this phone or on a link.'.tr,
                style: const TextStyle(fontSize: 12.5, color: AppColors.onSurfaceVariant)),
          for (final a in _agreements)
            _row(
              title: a.displayNo,
              subtitle: [formatDay(a.agreementDate), a.statusLabel].whereType<String>().join(' · '),
              amount: a.totalAmount == null ? null : formatInr(a.totalAmount),
              cancelled: a.status == 'CANCELLED',
              onTap: () => _open(ServiceAgreementScreen(uuid: a.uuid!)),
            ),
        ],
      );

  Widget _insuranceCard() => LrCard(
        title: 'Transit insurance'.tr,
        icon: Icons.verified_user_outlined,
        trailing: _addButton('New'.tr, () => _open(TransitInsuranceFormScreen(shiftingId: widget.shiftingId))),
        children: [
          if (_insurances.isEmpty)
            Text('Certificate for the goods in transit, with the declared value and premium.'.tr,
                style: const TextStyle(fontSize: 12.5, color: AppColors.onSurfaceVariant)),
          for (final t in _insurances)
            _row(
              title: t.displayNo,
              subtitle: [t.insurerName, formatDay(t.validTill)].whereType<String>().join(' · '),
              amount: formatInr(t.declaredValue),
              cancelled: t.isCancelled,
              onTap: () => _open(TransitInsuranceScreen(uuid: t.uuid!)),
            ),
        ],
      );

  Widget _claimCard() => LrCard(
        title: 'Damage claims'.tr,
        icon: Icons.report_outlined,
        trailing: _addButton('New'.tr, () => _open(DamageClaimFormScreen(shiftingId: widget.shiftingId))),
        children: [
          if (_claims.isEmpty)
            Text('If goods were damaged or lost: the claim, its settlement and a letter for the customer.'.tr,
                style: const TextStyle(fontSize: 12.5, color: AppColors.onSurfaceVariant)),
          for (final c in _claims)
            _row(
              title: c.displayNo,
              subtitle: [formatDay(c.claimDate), c.statusLabel].whereType<String>().join(' · '),
              amount: formatInr(c.settledAmount ?? c.claimedTotal),
              cancelled: c.status == 'CANCELLED',
              onTap: () => _open(DamageClaimScreen(uuid: c.uuid!)),
            ),
        ],
      );

  Widget _packCard() => LrCard(
        title: 'Bill-for-claim pack'.tr,
        icon: Icons.folder_copy_outlined,
        trailing: TextButton.icon(
          onPressed: () => _open(ClaimPackScreen(shiftingId: widget.shiftingId, customerPhone: widget.customerPhone)),
          icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
          label: Text('Open'.tr),
        ),
        children: [
          Text('Agreement, quotation, packing list, LR, insurance, invoices and receipts in one PDF for the customer\'s employer.'.tr,
              style: const TextStyle(fontSize: 12.5, color: AppColors.onSurfaceVariant)),
        ],
      );

  Widget _row({required String title, required String subtitle, String? amount, bool cancelled = false, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title,
                  style: TextStyle(
                      fontWeight: FontWeight.w700, decoration: cancelled ? TextDecoration.lineThrough : null)),
              Text(subtitle, style: const TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant)),
            ]),
          ),
          if (cancelled) Text('Cancelled'.tr, style: const TextStyle(fontSize: 12, color: Color(0xFFB91C1C))),
          if (!cancelled && amount != null) Text(amount, style: const TextStyle(fontWeight: FontWeight.w700)),
          const Icon(Icons.chevron_right, size: 18),
        ]),
      ),
    );
  }
}
