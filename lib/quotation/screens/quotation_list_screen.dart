import 'package:cargo_setu/customer/models/customer_model.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/quotation_list_controller.dart';
import '../models/quotation_model.dart';
import '../models/shifting_list_model.dart';
import '../widgets/customer_picker_sheet.dart';
import '../widgets/quotation_widgets.dart';
import 'charge_heads_screen.dart';
import 'quotation_builder_screen.dart';
import 'quotation_detail_screen.dart';
import 'shifting_picker_screen.dart';

/// Saved quotations: drafts, sent, accepted and so on, newest first.
class QuotationListScreen extends StatefulWidget {
  /// Limits the list to one customer (and, for a new move quote, one shifting).
  final int? customerId;
  final int? shiftingId;
  final String? title;

  const QuotationListScreen({super.key, this.customerId, this.shiftingId, this.title});

  @override
  State<QuotationListScreen> createState() => _QuotationListScreenState();
}

class _QuotationListScreenState extends State<QuotationListScreen> {
  late final String _tag = 'quotations-${widget.customerId}-${widget.shiftingId}';
  late final QuotationListController _ctrl = Get.put(
    QuotationListController(customerId: widget.customerId, shiftingId: widget.shiftingId),
    tag: _tag,
  );
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 200) _ctrl.loadMore();
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    Get.delete<QuotationListController>(tag: _tag);
    super.dispose();
  }

  Future<void> _openDetail(QuotationModel q) async {
    await Get.to(() => QuotationDetailScreen(uuid: q.uuid!));
    _ctrl.refreshList();
  }

  Future<void> _openBuilder({int? shiftingId, int? customerId, String? type}) async {
    final saved = await Get.to<QuotationModel>(
      () => QuotationBuilderScreen(shiftingId: shiftingId, customerId: customerId, quoteType: type),
    );
    if (saved != null) {
      _ctrl.upsert(saved);
      await _openDetail(saved);
    }
  }

  Future<void> _newQuotation() async {
    final types = allowedQuoteTypes();
    if (types.isEmpty) {
      AppSnackbar.info('Quotation types are still loading. Try again in a moment.'.tr);
      return;
    }
    final type = types.length == 1
        ? types.first
        : await showModalBottomSheet<OptionItem>(
            context: context,
            backgroundColor: Colors.white,
            shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
            builder: (ctx) => SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('New quotation'.tr, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                  ),
                  for (final t in types)
                    ListTile(
                      leading: Icon(t.code == 'MOVE' ? Icons.inventory_2_outlined : Icons.local_shipping_outlined,
                          color: AppColors.secondary),
                      title: Text(t.label),
                      subtitle: Text(t.code == 'MOVE' ? 'From a shifting and its survey'.tr : 'For a customer, by route and load'.tr),
                      onTap: () => Navigator.of(ctx).pop(t),
                    ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          );
    if (type == null || !mounted) return;

    if (type.code == 'MOVE') {
      int? shiftingId = widget.shiftingId;
      if (shiftingId == null) {
        final picked = await Get.to<ShiftingListItem>(() => const ShiftingPickerScreen());
        shiftingId = picked?.shiftingId;
      }
      if (shiftingId != null) await _openBuilder(shiftingId: shiftingId, type: type.code);
    } else {
      int? customerId = widget.customerId;
      if (customerId == null) {
        final CustomerModel? c = await CustomerPickerSheet.show(context);
        customerId = c?.customerId;
      }
      if (customerId != null) await _openBuilder(customerId: customerId, type: type.code);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.primary),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.title ?? 'Quotations'.tr,
                style: const TextStyle(color: AppColors.primary, fontSize: 19, fontWeight: FontWeight.w700)),
            Obx(() => Text('@value quotations'.trParams({'value': '${_ctrl.total.value}'}),
                style: const TextStyle(color: AppColors.onSurfaceVariant, fontSize: 12))),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Charge heads and GST'.tr,
            icon: const Icon(Icons.tune),
            onPressed: () => Get.to(() => const ChargeHeadsScreen()),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'new-quotation',
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: _newQuotation,
        icon: const Icon(Icons.add),
        label: Text('New quotation'.tr),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
            child: TextField(
              onChanged: (v) => _ctrl.query.value = v,
              decoration: InputDecoration(
                hintText: 'Search number, customer or phone'.tr,
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: AppColors.surfaceContainerLow,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
          ),
          SizedBox(
            height: 44,
            child: Obx(() {
              final statuses = _ctrl.statuses;
              final current = _ctrl.status.value;
              return ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  _chip('All'.tr, current.isEmpty, () => _ctrl.setStatus('')),
                  for (final s in statuses) _chip(s.label, current == s.code, () => _ctrl.setStatus(s.code)),
                ],
              );
            }),
          ),
          Expanded(child: Obx(_list)),
        ],
      ),
    );
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        child: ChoiceChip(
          label: Text(label, style: TextStyle(fontSize: 12, color: selected ? Colors.white : AppColors.primary)),
          selected: selected,
          selectedColor: AppColors.primary,
          backgroundColor: AppColors.surfaceContainerLow,
          showCheckmark: false,
          side: BorderSide.none,
          onSelected: (_) => onTap(),
        ),
      );

  Widget _list() {
    final items = _ctrl.items;
    if (_ctrl.isLoading.value && items.isEmpty) return const Center(child: CircularProgressIndicator());
    if (_ctrl.error.value != null && items.isEmpty) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(padding: const EdgeInsets.all(16), child: Text(_ctrl.error.value!, textAlign: TextAlign.center)),
          TextButton(onPressed: _ctrl.refreshList, child: Text('Try again'.tr)),
        ]),
      );
    }
    if (items.isEmpty) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('No quotations yet. Tap "New quotation" to make one.'.tr, textAlign: TextAlign.center),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _ctrl.refreshList,
      child: ListView.builder(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
        itemCount: items.length + (_ctrl.hasMore.value ? 1 : 0),
        itemBuilder: (_, i) {
          if (i >= items.length) {
            return const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()));
          }
          return _card(items[i]);
        },
      ),
    );
  }

  Widget _card(QuotationModel q) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      color: AppColors.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: AppColors.surfaceContainerHigh.withValues(alpha: 0.7)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _openDetail(q),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(q.displayNo,
                        style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.primary, fontSize: 14)),
                  ),
                  QuotationStatusBadge(q.status),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                [q.customerName, if (q.customerCode != null) q.customerCode!].join(' · '),
                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (q.route.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(q.route, style: const TextStyle(fontSize: 12.5, color: AppColors.onSurfaceVariant)),
              ],
              const SizedBox(height: 8),
              Row(
                children: [
                  Text(formatDay(q.quoteDate), style: const TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant)),
                  if (q.validTill != null)
                    Text('  ·  valid till @formatDay'.trParams({'formatDay': '${formatDay(q.validTill)}'}),
                        style: const TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant)),
                  const Spacer(),
                  Text(formatInr(q.grandTotal, whole: true),
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppColors.primary)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
