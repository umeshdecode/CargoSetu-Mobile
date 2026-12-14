import 'dart:io';

import 'package:cargo_setu/customer/services/template_service.dart';
import 'package:cargo_setu/util/close_screen.dart';
import 'package:cargo_setu/util/open_file.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:cargo_setu/customer/widgets/customer_form_fields.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/widgets/app_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../controllers/quotation_builder_controller.dart';
import '../models/quotation_model.dart';
import '../services/quotation_api.dart';
import '../widgets/quotation_widgets.dart';

/// Builds a new quotation or edits a draft. Pops with the saved [QuotationModel].
class QuotationBuilderScreen extends StatefulWidget {
  final String? uuid;
  final int? shiftingId;
  final int? customerId;
  final String? quoteType;
  /// Tests pass a fake server.
  final QuotationApi? api;

  const QuotationBuilderScreen({super.key, this.uuid, this.shiftingId, this.customerId, this.quoteType, this.api});

  @override
  State<QuotationBuilderScreen> createState() => _QuotationBuilderScreenState();
}

class _QuotationBuilderScreenState extends State<QuotationBuilderScreen> {
  late final String _tag = 'qb-${identityHashCode(this)}';
  late final QuotationBuilderController _ctrl = Get.put(
    QuotationBuilderController(
      uuid: widget.uuid,
      shiftingId: widget.shiftingId,
      customerId: widget.customerId,
      quoteType: widget.quoteType,
      api: widget.api,
    ),
    tag: _tag,
  );

  /// Bumped when the server changes fields the user can also type in (survey refresh),
  /// so those fields pick up the new values.
  int _surveyVersion = 0;

  /// Sections the user has folded away or opened. Address, discount and terms start
  /// folded once they have something in them, so the charges sit near the top.
  final Map<String, bool> _open = {};

  /// The last version saved from this screen (Preview saves first), handed back on Back.
  QuotationModel? _saved;

  late final QuotationApi _api = widget.api ?? QuotationApi();
  bool _previewing = false;

  @override
  void dispose() {
    Get.delete<QuotationBuilderController>(tag: _tag);
    super.dispose();
  }

  Future<void> _save() async {
    final saved = await _ctrl.save();
    if (saved != null) closeScreen(saved);
  }

  /// Saves the draft (a PDF needs a saved quotation) and opens its PDF; stays on the screen.
  Future<void> _preview() async {
    final saved = await _ctrl.save();
    if (saved == null || saved.uuid == null) return;
    _saved = saved;
    setState(() => _previewing = true);
    try {
      final bytes = await _api.pdf(saved.uuid!);
      final name = 'Quotation_${saved.displayNo.replaceAll(RegExp(r'[^A-Za-z0-9-]'), '-')}.pdf';
      final path = await TemplateService().savePdfToFile(
          bytes: bytes, fileName: name, targetDirectoryPath: '${Directory.systemTemp.path}/quotations');
      if (path == null) throw QuotationApiException('Could not save the PDF on this phone.'.tr);
      final opened = await openSavedFile(path);
      if (opened != OpenFileResult.opened) AppSnackbar.info(openFileProblem(opened, path), title: 'PDF saved'.tr);
    } catch (e) {
      AppSnackbar.error(QuotationApi.messageOf(e));
    } finally {
      if (mounted) setState(() => _previewing = false);
    }
  }

  /// Decided once per section (when first shown), so typing never folds it away.
  bool _isOpen(String id, {required bool hasData}) => _open.putIfAbsent(id, () => !hasData);

  void _toggle(String id, bool open) => setState(() => _open[id] = !open);

  /// A section that folds to its header and a one-line summary; tap to open, chevron to fold.
  Widget _fold({
    required String id,
    required IconData icon,
    required String title,
    required String summary,
    required bool hasData,
    required List<Widget> children,
  }) {
    final open = _isOpen(id, hasData: hasData);
    final card = CustomerFormCard(
      icon: icon,
      title: title,
      subtitle: open ? null : summary,
      showBody: open,
      trailing: IconButton(
        tooltip: open ? 'Fold @title'.trParams({'title': '$title'}) : 'Open @title'.trParams({'title': '$title'}),
        icon: Icon(open ? Icons.expand_less : Icons.expand_more, color: AppColors.textSecondary),
        onPressed: () => _toggle(id, open),
      ),
      children: children,
    );
    if (open) return card;
    return GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => _toggle(id, open), child: card);
  }

  /// Removes a charge (delete button or swipe) with an Undo in the snackbar.
  void _removeLine(int index) {
    final lines = _ctrl.quotation.value?.lines;
    if (lines == null || index < 0 || index >= lines.length) return;
    final line = lines[index];
    _ctrl.removeLine(index);
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(
      content: Text('@description removed'.trParams({'description': '${line.description.isEmpty ? 'Charge' : line.description}'})),
      duration: const Duration(seconds: 4),
      behavior: SnackBarBehavior.floating,
      action: SnackBarAction(label: 'Undo'.tr, onPressed: () => _ctrl.insertLine(index, line)),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_saved);
      },
      child: _scaffold(context),
    );
  }

  Widget _scaffold(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.primary),
        title: Obx(() {
          final q = _ctrl.quotation.value;
          return Text(
            q == null ? 'Quotation'.tr : (q.isSaved ? 'Edit @displayNo'.trParams({'displayNo': '${q.displayNo}'}) : 'New quotation'.tr),
            style: const TextStyle(color: AppColors.primary, fontSize: 18, fontWeight: FontWeight.w700),
          );
        }),
      ),
      body: Obx(() {
        if (_ctrl.isLoading.value) return const Center(child: CircularProgressIndicator());
        final q = _ctrl.quotation.value;
        if (_ctrl.loadError.value != null || q == null) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(_ctrl.loadError.value ?? 'Could not open the quotation.'.tr, textAlign: TextAlign.center),
                const SizedBox(height: 8),
                TextButton(onPressed: _ctrl.load, child: Text('Try again'.tr)),
              ]),
            ),
          );
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
          children: [
            _headerCard(q),
            const SizedBox(height: 12),
            _routeCard(q),
            if (q.shiftingId != null) ...[
              const SizedBox(height: 12),
              _surveyCard(q),
            ],
            const SizedBox(height: 12),
            _chargesCard(q),
            const SizedBox(height: 12),
            _discountCard(q),
            const SizedBox(height: 12),
            _termsCard(q),
            const SizedBox(height: 12),
            _totalsCard(q),
          ],
        );
      }),
      bottomNavigationBar: Obx(() {
        final ready = !_ctrl.isLoading.value && _ctrl.loadError.value == null && _ctrl.quotation.value != null;
        if (!ready) return const SizedBox.shrink();
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Grand total'.tr, style: TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant)),
                      Text(formatInr(_ctrl.quotation.value!.grandTotal),
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.primary)),
                    ],
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _ctrl.isSaving.value || _previewing ? null : _preview,
                  icon: _previewing
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.picture_as_pdf_outlined, size: 18),
                  label: Text('Preview'.tr),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    side: const BorderSide(color: AppColors.primary),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  onPressed: _ctrl.isSaving.value ? null : _save,
                  icon: _ctrl.isSaving.value
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.save_outlined),
                  label: Text('Save draft'.tr),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }

  // ── Cards ─────────────────────────────────────────────────────

  Widget _headerCard(QuotationModel q) {
    final typeLabel = OptionController.to.labelOf(OptionLists.quoteType, q.quoteType);
    return CustomerFormCard(
      icon: Icons.person_outline,
      title: q.customerName.isNotEmpty ? q.customerName : 'Customer',
      trailing: Text(typeLabel, style: const TextStyle(fontSize: 12, color: AppColors.secondary)),
      children: [
        if (q.customerCode != null || (q.customerMobile ?? '').isNotEmpty)
          Text([q.customerCode, q.customerMobile].where((s) => s != null && s.isNotEmpty).join(' · '),
              style: const TextStyle(fontSize: 13, color: AppColors.onSurfaceVariant)),
        if ((q.customerGstin ?? '').isNotEmpty)
          Text('GSTIN @customerGstin'.trParams({'customerGstin': '${q.customerGstin}'}), style: const TextStyle(fontSize: 13, color: AppColors.onSurfaceVariant)),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: _dateField('Quotation date'.tr, q.quoteDate, (d) => _ctrl.edit((q) => q.quoteDate = d))),
            const SizedBox(width: 12),
            Expanded(child: _dateField('Valid till'.tr, q.validTill, (d) => _ctrl.edit((q) => q.validTill = d))),
          ],
        ),
      ],
    );
  }

  Widget _routeCard(QuotationModel q) {
    final route = [q.fromCity, q.toCity].where((c) => (c ?? '').isNotEmpty).join(' to ');
    return _fold(
      id: 'route',
      icon: Icons.route_outlined,
      title: q.isMove ? 'Move details'.tr : 'Route and load'.tr,
      hasData: (q.fromCity ?? '').isNotEmpty && (q.toCity ?? '').isNotEmpty,
      summary: [
        if (route.isNotEmpty) route,
        if (q.moveDate != null) formatDay(q.moveDate),
        if ((q.declaredValue ?? 0) > 0) 'Declared ${formatInr(q.declaredValue, whole: true)}',
      ].join(' · '),
      children: [
        Row(children: [
          Expanded(child: _text('From city'.tr, q.fromCity, (v) => _ctrl.edit((q) => q.fromCity = v))),
          const SizedBox(width: 12),
          Expanded(child: _text('To city'.tr, q.toCity, (v) => _ctrl.edit((q) => q.toCity = v))),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: OptionDropdown(
              label: 'From state'.tr,
              options: _ctrl.states,
              value: q.fromStateCode,
              onChanged: (v) => _ctrl.edit((q) => q.fromStateCode = v),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: OptionDropdown(
              label: 'To state'.tr,
              options: _ctrl.states,
              value: q.toStateCode,
              onChanged: (v) => _ctrl.edit((q) => q.toStateCode = v, recalc: false),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        _text('From address'.tr, q.fromAddress, (v) => _ctrl.edit((q) => q.fromAddress = v, recalc: false), maxLines: 2),
        const SizedBox(height: 10),
        _text('To address'.tr, q.toAddress, (v) => _ctrl.edit((q) => q.toAddress = v, recalc: false), maxLines: 2),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: _text('From pincode'.tr, q.fromPincode, (v) => _ctrl.edit((q) => q.fromPincode = v, recalc: false),
                digits: true, maxLength: 6),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _text('To pincode'.tr, q.toPincode, (v) => _ctrl.edit((q) => q.toPincode = v, recalc: false),
                digits: true, maxLength: 6),
          ),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: _dateField(q.isMove ? 'Move date'.tr : 'Pickup date'.tr, q.moveDate, (d) => _ctrl.edit((q) => q.moveDate = d, recalc: false))),
          const SizedBox(width: 12),
          Expanded(
            child: _number('Declared value (₹)'.tr, q.declaredValue, (v) => _ctrl.edit((q) => q.declaredValue = v),
                key: 'declared-$_surveyVersion'),
          ),
        ]),
        if (!q.isMove) ...[
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: _text('Vehicle type'.tr, q.vehicleType, (v) => _ctrl.edit((q) => q.vehicleType = v, recalc: false))),
            const SizedBox(width: 12),
            Expanded(child: _number('Weight (kg)'.tr, q.weightKg, (v) => _ctrl.edit((q) => q.weightKg = v))),
          ]),
          const SizedBox(height: 10),
          _text('Material'.tr, q.material, (v) => _ctrl.edit((q) => q.material = v, recalc: false)),
          const SizedBox(height: 10),
          OptionDropdown(
            label: 'Freight payment'.tr,
            options: _ctrl.paymentTerms,
            value: q.lrPaymentTerm,
            onChanged: (v) => _ctrl.edit((q) => q.lrPaymentTerm = v, recalc: false),
          ),
        ],
      ],
    );
  }

  Widget _surveyCard(QuotationModel q) {
    Widget stat(String label, String value) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: const TextStyle(fontSize: 11.5, color: AppColors.onSurfaceVariant)),
            const SizedBox(height: 2),
            Text(value, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.primary)),
          ]),
        );
    return CustomerFormCard(
      icon: Icons.inventory_2_outlined,
      title: 'Survey'.tr,
      trailing: IconButton(
        tooltip: 'Refresh from packing list'.tr,
        icon: const Icon(Icons.refresh, size: 20),
        onPressed: () async {
          await _ctrl.refreshSurvey();
          setState(() => _surveyVersion++);
        },
      ),
      children: [
        Row(children: [
          stat('Items'.tr, '${q.itemCount ?? 0}'),
          stat('Rooms'.tr, '${q.roomCount ?? 0}'),
          stat('Volume'.tr, '${numText(q.totalCft ?? 0)} CFT'),
        ]),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              flex: 3,
              child: OptionDropdown(
                label: 'Truck'.tr,
                options: _ctrl.truckSizes,
                value: q.suggestedTruck,
                onChanged: (v) => _ctrl.edit((q) {
                  q.suggestedTruck = v;
                  q.suggestedTruckLabel = OptionController.to.find(OptionLists.truckSize, v)?.label;
                }, recalc: false),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: _number('Trips'.tr, q.truckTrips?.toDouble(),
                  (v) => _ctrl.edit((q) => q.truckTrips = v?.round(), recalc: false),
                  key: 'trips-$_surveyVersion', whole: true),
            ),
          ],
        ),
        if ((q.itemCount ?? 0) == 0)
          Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('Add items with their type in the packing list to get a volume and truck suggestion.'.tr,
                style: TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant)),
          ),
      ],
    );
  }

  /// Keys of the charge rows, so a new row can be scrolled into view.
  final Expando<GlobalKey> _lineKeys = Expando<GlobalKey>();

  GlobalKey _keyOf(QuotationLine line) => _lineKeys[line] ??= GlobalKey();

  /// Adds a charge and brings its row into view, so nobody scrolls looking for it.
  void _addAndReveal(void Function() add) {
    add();
    final lines = _ctrl.quotation.value?.lines;
    if (lines == null || lines.isEmpty) return;
    final key = _keyOf(lines.last);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = key.currentContext;
      if (ctx != null && ctx.mounted) {
        Scrollable.ensureVisible(ctx,
            alignment: 0.2, duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);
      }
    });
  }

  Future<void> _addCustomCharge() async {
    final name = await _askText('Other charge'.tr, 'What is this charge for?'.tr);
    if (name != null && name.isNotEmpty) _addAndReveal(() => _ctrl.addCustomLine(name));
  }

  Widget _chargesCard(QuotationModel q) {
    final total = q.lines
        .where(_LineEditor.isCounted)
        .fold<double>(0, (sum, l) => sum + _LineEditor.amountOf(l));
    final count = q.lines.length;
    return CustomerFormCard(
      icon: Icons.receipt_long_outlined,
      title: 'Charges'.tr,
      subtitle: count == 0 ? 'Add what you will charge the customer'.tr : '$count ${count == 1 ? 'charge' : 'charges'} · ${formatInr(total)}',
      children: [
        if (q.taxMode != 'NONE' && _ctrl.gstModes.isNotEmpty) ...[
          _gstChoice(q),
          const SizedBox(height: 14),
        ],
        if (q.lines.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: AppColors.primaryBlueLight,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text('No charges yet. Pick one below to start.'.tr,
                textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
          ),
        for (var i = 0; i < q.lines.length; i++)
          KeyedSubtree(
            key: _keyOf(q.lines[i]),
            child: Dismissible(
              key: ObjectKey(q.lines[i]),
              direction: DismissDirection.endToStart,
              onDismissed: (_) => _removeLine(i),
              background: Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.only(right: 20),
                alignment: Alignment.centerRight,
                decoration: BoxDecoration(color: const Color(0xFFDC2626), borderRadius: BorderRadius.circular(12)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.delete_outline, color: Colors.white),
                  SizedBox(width: 6),
                  Text('Remove'.tr, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                ]),
              ),
              child: _LineEditor(
              key: ObjectKey(q.lines[i]),
              index: i + 1,
              line: q.lines[i],
              rateBases: _ctrl.rateBases,
              gstRates: _ctrl.gstRates,
              treatments: OptionController.to.list(OptionLists.chargeTreatment),
              noGst: q.taxMode == 'NONE',
              commonGst: _ctrl.commonGst,
              onChanged: (change) => _ctrl.updateLine(i, change),
              onGstApplicable: (v) => _ctrl.setGstApplicable(i, v),
              onRemove: () => _removeLine(i),
            ),
            ),
          ),
        _addChargeBar(),
      ],
    );
  }

  /// Under the list: one tap adds a charge head the quotation doesn't have yet, or an
  /// "Other charge" with its own name. Sits right where the next charge will appear.
  Widget _addChargeBar() {
    final heads = _ctrl.addableHeads;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      decoration: BoxDecoration(
        color: AppFormStyle.fill,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppFormStyle.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Add another charge'.tr,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final h in heads)
                ActionChip(
                  avatar: const Icon(Icons.add, size: 16, color: AppColors.primaryBlue),
                  label: Text(h.label),
                  labelStyle: const TextStyle(fontSize: 13, color: AppColors.textPrimary, fontWeight: FontWeight.w500),
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: AppFormStyle.border),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  onPressed: () => _addAndReveal(() => _ctrl.addLine(h)),
                ),
              ActionChip(
                avatar: const Icon(Icons.edit_note, size: 18, color: Colors.white),
                label: Text('Other charge'.tr),
                labelStyle: const TextStyle(fontSize: 13, color: Colors.white, fontWeight: FontWeight.w600),
                backgroundColor: AppColors.primaryBlue,
                side: BorderSide.none,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                onPressed: _addCustomCharge,
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// How GST is added: a rate per charge, or one rate for all charges.
  Widget _gstChoice(QuotationModel q) {
    final mode = _ctrl.gstModeCode;
    final selected = _ctrl.gstModes.firstWhereOrNull((m) => m.code == mode);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.primaryBlueLight,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('How should GST be added?'.tr,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final m in _ctrl.gstModes)
                ChoiceChip(
                  label: Text(m.label),
                  selected: m.code == mode,
                  showCheckmark: false,
                  labelStyle: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: m.code == mode ? Colors.white : AppColors.textPrimary,
                  ),
                  selectedColor: AppColors.primaryBlue,
                  backgroundColor: Colors.white,
                  side: BorderSide(color: m.code == mode ? AppColors.primaryBlue : AppFormStyle.border),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  onSelected: (_) => _ctrl.setGstMode(m.code),
                ),
            ],
          ),
          if ((selected?.description ?? '').isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(selected!.description!,
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            ),
          if (_ctrl.commonGst) ...[
            const SizedBox(height: 10),
            OptionDropdown(
              label: 'GST rate for all charges'.tr,
              options: _ctrl.gstRates,
              value: numText(q.commonGstRate ?? 0),
              onChanged: (v) => _ctrl.setCommonGstRate(double.tryParse(v ?? '') ?? 0),
            ),
          ],
        ],
      ),
    );
  }

  Widget _discountCard(QuotationModel q) {
    final discount = (q.discountPercent ?? 0) > 0
        ? '${numText(q.discountPercent)}% discount'
        : ((q.discountAmount ?? 0) > 0 ? '${formatInr(q.discountAmount, whole: true)} discount' : 'No discount');
    return _fold(
      id: 'discount',
      icon: Icons.percent,
      title: 'Discount and advance'.tr,
      hasData: true, // starts folded
      summary: [
        discount,
        (q.advanceAmount ?? 0) > 0 ? 'Advance @formatInr'.trParams({'formatInr': '${formatInr(q.advanceAmount, whole: true)}'}) : 'No advance'.tr,
      ].join(' · '),
      children: [
        Row(children: [
          Expanded(
            child: _number('Discount %'.tr, q.discountPercent,
                (v) => _ctrl.setDiscount(percent: v, amount: q.discountAmount)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _number('or discount ₹'.tr, q.discountAmount,
                (v) => _ctrl.setDiscount(percent: q.discountPercent, amount: v)),
          ),
        ]),
        if ((q.discountPercent ?? 0) > 0 && (q.discountAmount ?? 0) > 0)
          Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text('The percent is used; clear it to use an amount.'.tr,
                style: TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant)),
          ),
        const SizedBox(height: 10),
        _number('Advance (₹)'.tr, q.advanceAmount, (v) => _ctrl.edit((q) => q.advanceAmount = v, recalc: false)),
      ],
    );
  }

  Widget _termsCard(QuotationModel q) {
    final hasTerms = (q.terms ?? '').trim().isNotEmpty;
    final hasNote = (q.notes ?? '').trim().isNotEmpty;
    return _fold(
      id: 'terms',
      icon: Icons.notes_outlined,
      title: 'Terms and notes'.tr,
      hasData: true, // starts folded
      summary: [
        hasTerms ? 'Terms added'.tr : 'No terms'.tr,
        if (hasNote) 'note added',
      ].join(' · '),
      children: [
        _text('Terms and conditions'.tr, q.terms, (v) => _ctrl.edit((q) => q.terms = v, recalc: false), maxLines: 5),
        const SizedBox(height: 10),
        _text('Note to customer'.tr, q.notes, (v) => _ctrl.edit((q) => q.notes = v, recalc: false), maxLines: 3),
      ],
    );
  }

  Widget _totalsCard(QuotationModel q) {
    final discount = q.subtotal - q.taxableTotal;
    return CustomerFormCard(
      icon: Icons.calculate_outlined,
      title: 'Totals'.tr,
      trailing: _ctrl.isCalculating.value
          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
          : null,
      children: [
        AmountRow('Subtotal'.tr, formatInr(q.subtotal)),
        if (discount > 0.004) AmountRow('Discount'.tr, '- ${formatInr(discount)}'),
        AmountRow('Taxable value'.tr, formatInr(q.taxableTotal)),
        if (q.cgst > 0) AmountRow('CGST', formatInr(q.cgst)),
        if (q.sgst > 0) AmountRow('SGST', formatInr(q.sgst)),
        if (q.igst > 0) AmountRow('IGST', formatInr(q.igst)),
        if (q.roundOff != 0) AmountRow('Round off'.tr, formatInr(q.roundOff)),
        const Divider(),
        AmountRow('Grand total'.tr, formatInr(q.grandTotal), bold: true),
        if (q.rcmTax > 0)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('GST of @formatInr on transport is payable by the customer under reverse charge.'.trParams({'formatInr': '${formatInr(q.rcmTax)}'}),
                style: const TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant)),
          ),
        if ((q.placeOfSupplyName ?? '').isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('Place of supply: @placeOfSupplyName'.trParams({'placeOfSupplyName': '${q.placeOfSupplyName}'}),
                style: const TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant)),
          ),
        if (_ctrl.calcError.value != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(_ctrl.calcError.value!,
                style: const TextStyle(color: Color(0xFFDC2626), fontSize: 12.5, fontWeight: FontWeight.w600)),
          ),
      ],
    );
  }

  // ── Field helpers ─────────────────────────────────────────────

  Widget _text(String label, String? value, ValueChanged<String?> onChanged,
      {int maxLines = 1, bool digits = false, int? maxLength}) {
    return _BoundField(
      key: ValueKey('t-$label'),
      label: label,
      initial: value ?? '',
      maxLines: maxLines,
      digits: digits,
      maxLength: maxLength,
      onChanged: (v) => onChanged(v.trim().isEmpty ? null : v),
    );
  }

  Widget _number(String label, double? value, ValueChanged<double?> onChanged, {String? key, bool whole = false}) {
    return _BoundField(
      key: ValueKey(key ?? 'n-$label'),
      label: label,
      initial: numText(value),
      number: true,
      whole: whole,
      onChanged: (v) => onChanged(double.tryParse(v.trim())),
    );
  }

  Widget _dateField(String label, DateTime? value, ValueChanged<DateTime> onPicked) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: AppColors.onSurfaceVariant, fontSize: 12, fontWeight: FontWeight.w500)),
        const SizedBox(height: 4),
        InkWell(
          onTap: () async {
            final now = DateTime.now();
            final picked = await showDatePicker(
              context: context,
              initialDate: value ?? now,
              firstDate: DateTime(now.year - 1),
              lastDate: DateTime(now.year + 2),
            );
            if (picked != null) onPicked(picked);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.surfaceContainerHigh),
            ),
            child: Row(children: [
              const Icon(Icons.event, size: 16, color: AppColors.secondary),
              const SizedBox(width: 8),
              Text(formatDay(value), style: const TextStyle(fontSize: 14)),
            ]),
          ),
        ),
      ],
    );
  }

  Future<String?> _askText(String title, String label) =>
      showDialog<String>(context: context, builder: (_) => _TextPromptDialog(title: title, label: label));
}

/// Asks for one line of text. The dialog owns its controller, so it is disposed only
/// after the closing animation (disposing it right after showDialog returned crashed
/// with "TextEditingController was used after being disposed").
class _TextPromptDialog extends StatefulWidget {
  final String title;
  final String label;
  const _TextPromptDialog({required this.title, required this.label});

  @override
  State<_TextPromptDialog> createState() => _TextPromptDialogState();
}

class _TextPromptDialogState extends State<_TextPromptDialog> {
  final TextEditingController _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _c,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(labelText: widget.label),
        onSubmitted: (v) => Navigator.of(context).pop(v.trim()),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text('Cancel'.tr)),
        TextButton(onPressed: () => Navigator.of(context).pop(_c.text.trim()), child: Text('Add'.tr)),
      ],
    );
  }
}

/// A text field that owns its controller and starts from [initial], so rebuilds
/// of the screen don't move the cursor.
class _BoundField extends StatefulWidget {
  final String label;
  final String initial;
  final ValueChanged<String> onChanged;
  final int maxLines;
  final bool number;
  final bool whole;
  final bool digits;
  final int? maxLength;

  const _BoundField({
    super.key,
    required this.label,
    required this.initial,
    required this.onChanged,
    this.maxLines = 1,
    this.number = false,
    this.whole = false,
    this.digits = false,
    this.maxLength,
  });

  @override
  State<_BoundField> createState() => _BoundFieldState();
}

class _BoundFieldState extends State<_BoundField> {
  /// A number field shows an empty box with a grey "0" instead of a real 0, so typing
  /// 500 gives 500 and not 0500.
  bool get _zero => widget.number && (double.tryParse(widget.initial.trim()) ?? -1) == 0;
  late final TextEditingController _c = TextEditingController(text: _zero ? '' : widget.initial);
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocus);
  }

  /// Tapping into a number field that holds 0 clears it; any other number gets selected
  /// so typing replaces it.
  void _onFocus() {
    if (!widget.number || !_focus.hasFocus) return;
    final t = _c.text.trim();
    if (t.isNotEmpty && (double.tryParse(t) ?? -1) == 0) {
      _c.clear();
    } else if (t.isNotEmpty) {
      _c.selection = TextSelection(baseOffset: 0, extentOffset: _c.text.length);
    }
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocus);
    _focus.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.label,
            style: const TextStyle(color: AppColors.onSurfaceVariant, fontSize: 12, fontWeight: FontWeight.w500),
            maxLines: 1,
            overflow: TextOverflow.ellipsis),
        const SizedBox(height: 4),
        TextField(
          controller: _c,
          focusNode: _focus,
          maxLines: widget.maxLines,
          onChanged: widget.onChanged,
          keyboardType: widget.number
              ? TextInputType.numberWithOptions(decimal: !widget.whole)
              : (widget.digits ? TextInputType.number : TextInputType.text),
          inputFormatters: [
            if (widget.number && !widget.whole) FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
            if (widget.whole || widget.digits) FilteringTextInputFormatter.digitsOnly,
            if (widget.maxLength != null) LengthLimitingTextInputFormatter(widget.maxLength),
          ],
          style: const TextStyle(fontSize: 14),
          decoration: InputDecoration(
            isDense: true,
            hintText: widget.number ? '0' : null,
            hintStyle: const TextStyle(color: AppColors.onSurfaceVariant),
            filled: true,
            fillColor: AppColors.surfaceContainerLow,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: AppColors.surfaceContainerHigh),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }
}

/// One charge line as a compact card: number and name, then Qty × Rate = Amount, then
/// basis and GST.
class _LineEditor extends StatelessWidget {
  final int index;
  final QuotationLine line;
  final List<OptionItem> rateBases;
  final List<OptionItem> gstRates;
  /// CHARGE_TREATMENT options: included, extra at actuals, optional, not included.
  final List<OptionItem> treatments;
  /// The company does not charge GST: no GST controls at all.
  final bool noGst;
  /// One GST rate is set for the whole quotation, so the line has no rate of its own.
  final bool commonGst;
  final void Function(void Function(QuotationLine l)) onChanged;
  final ValueChanged<bool> onGstApplicable;
  final VoidCallback onRemove;

  const _LineEditor({
    super.key,
    required this.index,
    required this.line,
    required this.rateBases,
    required this.gstRates,
    this.treatments = const [],
    required this.noGst,
    required this.commonGst,
    required this.onChanged,
    required this.onGstApplicable,
    required this.onRemove,
  });

  static bool isPercent(QuotationLine l) =>
      l.percentOfDeclared ||
      (OptionController.to.find(OptionLists.rateBasis, l.rateBasis)?.metaBool('percentOfDeclared') ?? false);

  /// False for charges the customer pays outside the total (optional, at actuals, not included).
  static bool isCounted(QuotationLine l) {
    final code = l.chargeTreatment;
    if (code == null || code.isEmpty) return true;
    return OptionController.to.find(OptionLists.chargeTreatment, code)?.metaBool('counted') ?? l.counted;
  }

  /// The server's amount, or Qty × Rate while the recalculation is on its way.
  static double amountOf(QuotationLine l) {
    if (l.amount != 0 || isPercent(l)) return l.amount;
    return l.quantity * l.rate;
  }

  @override
  Widget build(BuildContext context) {
    final percent = isPercent(line);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(12, 10, 4, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppFormStyle.border),
        boxShadow: const [BoxShadow(color: Color(0x080F172A), blurRadius: 6, offset: Offset(0, 2))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                width: 26,
                height: 26,
                margin: const EdgeInsets.only(right: 10, bottom: 9),
                alignment: Alignment.center,
                decoration: const BoxDecoration(color: AppColors.primaryBlueLight, shape: BoxShape.circle),
                child: Text('$index',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.primaryBlue)),
              ),
              Expanded(
                child: _BoundField(
                  key: const ValueKey('desc'),
                  label: 'Charge'.tr,
                  initial: line.description,
                  onChanged: (v) => onChanged((l) => l.description = v),
                ),
              ),
              IconButton(
                tooltip: 'Remove'.tr,
                icon: const Icon(Icons.delete_outline, color: Color(0xFFDC2626), size: 22),
                onPressed: onRemove,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (!percent) ...[
                  SizedBox(
                    width: 64,
                    child: _BoundField(
                      key: const ValueKey('qty'),
                      label: 'Qty'.tr,
                      initial: numText(line.quantity),
                      number: true,
                      onChanged: (v) => onChanged((l) => l.quantity = double.tryParse(v) ?? 0),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(6, 0, 6, 12),
                    child: Text('×', style: TextStyle(fontSize: 16, color: AppColors.textSecondary)),
                  ),
                ],
                Expanded(
                  child: _BoundField(
                    key: const ValueKey('rate'),
                    label: percent ? 'Rate (% of declared)'.tr : 'Rate (₹)'.tr,
                    initial: numText(line.rate),
                    number: true,
                    onChanged: (v) => onChanged((l) => l.rate = double.tryParse(v) ?? 0),
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  constraints: const BoxConstraints(minWidth: 96),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                  decoration: BoxDecoration(
                    color: AppColors.primaryBlueLight,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('Amount'.tr, style: TextStyle(fontSize: 10.5, color: AppColors.textSecondary)),
                      Text(formatInr(amountOf(line)),
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: AppColors.textPrimary)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: OptionDropdown(
                    label: 'Basis'.tr,
                    options: rateBases,
                    value: line.rateBasis,
                    onChanged: (v) => onChanged((l) {
                      l.rateBasis = v;
                      l.percentOfDeclared =
                          OptionController.to.find(OptionLists.rateBasis, v)?.metaBool('percentOfDeclared') ?? false;
                    }),
                  ),
                ),
                if (!noGst && !commonGst && line.gstApplicable) ...[
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 96,
                    child: OptionDropdown(
                      label: 'GST',
                      options: gstRates,
                      value: numText(line.gstRate),
                      onChanged: (v) => onChanged((l) => l.gstRate = double.tryParse(v ?? '') ?? 0),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (treatments.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10, right: 8),
              child: OptionDropdown(
                label: 'In the total?'.tr,
                options: treatments,
                value: line.chargeTreatment ??
                    treatments.firstWhereOrNull((o) => o.isDefault)?.code ??
                    treatments.first.code,
                onChanged: (v) => onChanged((l) => l.chargeTreatment = v),
              ),
            ),
          if (!isCounted(line))
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('Shown on the quotation but not added to the total.'.tr,
                  style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
            ),
          if (!noGst)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(children: [
                SizedBox(
                  height: 32,
                  child: Transform.scale(
                    scale: 0.8,
                    child: Switch(
                      value: line.gstApplicable,
                      onChanged: onGstApplicable,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    [
                      line.gstApplicable ? 'Add GST'.tr : 'No GST on this charge'.tr,
                      if ((line.sacCode ?? '').isNotEmpty) 'SAC ${line.sacCode}',
                      if (line.reverseCharge) 'reverse charge',
                    ].join(' · '),
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                ),
              ]),
            )
          else if ((line.sacCode ?? '').isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('SAC @sacCode'.trParams({'sacCode': '${line.sacCode}'}), style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
            ),
        ],
      ),
    );
  }
}
