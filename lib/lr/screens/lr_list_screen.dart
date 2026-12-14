import 'dart:async';

import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/quotation/models/quotation_model.dart';
import 'package:cargo_setu/quotation/models/shifting_list_model.dart';
import 'package:cargo_setu/quotation/screens/shifting_picker_screen.dart';
import 'package:cargo_setu/quotation/services/quotation_api.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../models/lr_model.dart';
import '../services/lr_api.dart';
import '../widgets/lr_widgets.dart';
import 'challan_list_screen.dart';
import 'lr_detail_screen.dart';
import 'lr_form_screen.dart';

/// LRs / consignment notes, newest first, with status chips and search.
class LrListScreen extends StatefulWidget {
  final String title;
  const LrListScreen({super.key, this.title = 'LR / Consignments'});

  @override
  State<LrListScreen> createState() => _LrListScreenState();
}

class _LrListScreenState extends State<LrListScreen> {
  final _api = LrApi();
  final _scroll = ScrollController();
  final List<LrModel> _items = [];
  String _status = '';
  String _query = '';
  int _page = 0;
  int _pages = 1;
  int _total = 0;
  bool _loading = false;
  String? _error;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    OptionController.to.load(OptionLists.lr).then((_) {
      if (mounted) setState(() {});
    });
    _scroll.addListener(() {
      if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 200) _load(more: true);
    });
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _load({bool more = false}) async {
    if (_loading || (more && _page + 1 >= _pages)) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await _api.list(status: _status, query: _query, page: more ? _page + 1 : 0);
      if (!mounted) return;
      setState(() {
        if (!more) _items.clear();
        _items.addAll(page.items);
        _page = more ? _page + 1 : 0;
        _pages = page.totalPages;
        _total = page.total;
      });
    } catch (e) {
      if (mounted) setState(() => _error = LrApi.messageOf(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _search(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      _query = v;
      _load();
    });
  }

  Future<void> _open(LrModel lr) async {
    await Get.to(() => LrDetailScreen(uuid: lr.uuid!));
    _load();
  }

  Future<void> _newLr() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: EdgeInsets.all(16),
            child: Text('New LR'.tr, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          ),
          ListTile(
            leading: const Icon(Icons.edit_note, color: AppColors.secondary),
            title: Text('Blank LR'.tr),
            subtitle: Text('Type in the consignor, consignee and goods'.tr),
            onTap: () => Navigator.of(ctx).pop('blank'),
          ),
          ListTile(
            leading: const Icon(Icons.request_quote_outlined, color: AppColors.secondary),
            title: Text('From an accepted quotation'.tr),
            subtitle: Text('Parties, route and freight copied'.tr),
            onTap: () => Navigator.of(ctx).pop('quotation'),
          ),
          ListTile(
            leading: const Icon(Icons.inventory_2_outlined, color: AppColors.secondary),
            title: Text('From a shifting'.tr),
            subtitle: Text('Household move: packages and value from the survey'.tr),
            onTap: () => Navigator.of(ctx).pop('shifting'),
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (choice == null || !mounted) return;
    String? quotationUuid;
    int? shiftingId;
    if (choice == 'quotation') {
      final q = await _pickAcceptedQuotation();
      if (q == null) return;
      quotationUuid = q.uuid;
    } else if (choice == 'shifting') {
      final s = await Get.to<ShiftingListItem>(() => const ShiftingPickerScreen());
      if (s == null) return;
      shiftingId = s.shiftingId;
    }
    final saved = await Get.to<LrModel>(() => LrFormScreen(quotationUuid: quotationUuid, shiftingId: shiftingId));
    if (saved != null) {
      _load();
      await _open(saved);
    }
  }

  Future<QuotationModel?> _pickAcceptedQuotation() async {
    try {
      final page = await QuotationApi().list(status: QuotationStatus.accepted, size: 50);
      if (!mounted) return null;
      if (page.items.isEmpty) {
        AppSnackbar.info('No accepted quotations yet. Mark a quotation accepted first.'.tr);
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
              Padding(
                padding: EdgeInsets.all(16),
                child: Text('Accepted quotations'.tr, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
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

  @override
  Widget build(BuildContext context) {
    final statuses = OptionController.to.list(OptionLists.lrStatus);
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.primary),
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.title, style: const TextStyle(color: AppColors.primary, fontSize: 19, fontWeight: FontWeight.w700)),
          Text('@total LRs'.trParams({'total': '$_total'}), style: const TextStyle(color: AppColors.onSurfaceVariant, fontSize: 12)),
        ]),
        actions: [
          IconButton(
            tooltip: 'Challans & POD'.tr,
            icon: const Icon(Icons.assignment_outlined),
            onPressed: () => Get.to(() => const ChallanListScreen()),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'new-lr',
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: _newLr,
        icon: const Icon(Icons.add),
        label: Text('New LR'.tr),
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
          child: TextField(
            onChanged: _search,
            decoration: InputDecoration(
              hintText: 'Search LR no., party, vehicle or e-way bill'.tr,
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
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              _chip('All'.tr, _status.isEmpty, ''),
              for (final s in statuses) _chip(s.label, _status == s.code, s.code),
            ],
          ),
        ),
        Expanded(child: _list()),
      ]),
    );
  }

  Widget _chip(String label, bool selected, String code) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        child: ChoiceChip(
          label: Text(label, style: TextStyle(fontSize: 12, color: selected ? Colors.white : AppColors.primary)),
          selected: selected,
          selectedColor: AppColors.primary,
          backgroundColor: AppColors.surfaceContainerLow,
          showCheckmark: false,
          side: BorderSide.none,
          onSelected: (_) {
            setState(() => _status = code);
            _load();
          },
        ),
      );

  Widget _list() {
    if (_items.isEmpty && _loading) return const Center(child: CircularProgressIndicator());
    if (_items.isEmpty && _error != null) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(_error!, textAlign: TextAlign.center),
          TextButton(onPressed: _load, child: Text('Try again'.tr)),
        ]),
      );
    }
    if (_items.isEmpty) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text('No LRs yet. Tap New LR to book a consignment.'.tr, textAlign: TextAlign.center),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
        itemCount: _items.length,
        itemBuilder: (_, i) => LrTile(lr: _items[i], onTap: () => _open(_items[i])),
      ),
    );
  }
}

/// One LR in a list: number, status, parties, route, packages and freight.
class LrTile extends StatelessWidget {
  final LrModel lr;
  final VoidCallback? onTap;
  final Widget? trailing;
  const LrTile({super.key, required this.lr, this.onTap, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Text(lr.displayNo,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppColors.primary)),
              ),
              OptionStatusBadge(OptionLists.lrStatus, lr.status),
              if (trailing != null) trailing!,
            ]),
            const SizedBox(height: 6),
            Text('${lr.consignor.name ?? '-'}  →  ${lr.consignee.name ?? '-'}',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text(
              [
                lr.route,
                if (lr.vehicleNo != null) lr.vehicleNo!,
                formatDay(lr.lrDate),
              ].join(' · '),
              style: const TextStyle(color: AppColors.onSurfaceVariant, fontSize: 12.5),
            ),
            const SizedBox(height: 6),
            Row(children: [
              Text('@v pkgs · @numText kg'.trParams({'v': '${lr.totalPackages ?? 0}', 'numText': '${numText(lr.totalChargedWeight)}'}),
                  style: const TextStyle(fontSize: 12.5)),
              const Spacer(),
              Text('${lr.paymentTermLabel ?? ''}  ${formatInr(lr.freightTotal, whole: true)}',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            ]),
          ]),
        ),
      ),
    );
  }
}
