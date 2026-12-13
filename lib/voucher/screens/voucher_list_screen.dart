import 'dart:async';

import 'package:cargo_setu/lr/widgets/lr_widgets.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../models/voucher_model.dart';
import '../services/voucher_api.dart';
import 'voucher_detail_screen.dart';
import 'voucher_form_screen.dart';

/// Payment vouchers, newest first, with head (VOUCHER_TYPE) chips and search. When opened for an
/// LR or challan, shows only its vouchers and New voucher is linked to it.
class VoucherListScreen extends StatefulWidget {
  final String? lrUuid;
  final String? lrNo;
  final String? challanUuid;
  final String? challanNo;
  final String? vehicleNo;
  const VoucherListScreen({super.key, this.lrUuid, this.lrNo, this.challanUuid, this.challanNo, this.vehicleNo});

  @override
  State<VoucherListScreen> createState() => _VoucherListScreenState();
}

class _VoucherListScreenState extends State<VoucherListScreen> {
  final _api = VoucherApi();
  final _scroll = ScrollController();
  final List<VoucherModel> _items = [];
  String _type = '';
  bool _showCancelled = false;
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
    OptionController.to.load(OptionLists.voucher).then((_) {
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
      final page = await _api.list(
        type: _type,
        status: _showCancelled ? VoucherModel.cancelled : null,
        lrUuid: widget.lrUuid,
        challanUuid: widget.challanUuid,
        query: _query,
        page: more ? _page + 1 : 0,
      );
      if (!mounted) return;
      setState(() {
        if (!more) _items.clear();
        _items.addAll(page.items);
        _page = more ? _page + 1 : 0;
        _pages = page.totalPages;
        _total = page.total;
      });
    } catch (e) {
      if (mounted) setState(() => _error = VoucherApi.messageOf(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _new() async {
    final saved = await Get.to<VoucherModel>(() => VoucherFormScreen(
          lrUuid: widget.lrUuid,
          lrNo: widget.lrNo,
          challanUuid: widget.challanUuid,
          challanNo: widget.challanNo,
          vehicleNo: widget.vehicleNo,
        ));
    if (saved?.uuid != null) await Get.to(() => VoucherDetailScreen(uuid: saved!.uuid!));
    _load();
  }

  double get _sum => _items.fold(0, (s, v) => s + v.amount);

  @override
  Widget build(BuildContext context) {
    final types = OptionController.to.list(OptionLists.voucherType);
    final scope = widget.lrNo ?? widget.challanNo;
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.primary),
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(scope == null ? 'Payment vouchers'.tr : 'Vouchers for @no'.trParams({'no': scope}),
              style: const TextStyle(color: AppColors.primary, fontSize: 19, fontWeight: FontWeight.w700)),
          Text('@n vouchers'.trParams({'n': '$_total'}),
              style: const TextStyle(color: AppColors.onSurfaceVariant, fontSize: 12)),
        ]),
        actions: [
          IconButton(
            tooltip: _showCancelled ? 'Show active'.tr : 'Show cancelled'.tr,
            icon: Icon(_showCancelled ? Icons.restore_page_outlined : Icons.block),
            onPressed: () {
              setState(() => _showCancelled = !_showCancelled);
              _load();
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'new-voucher',
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: _new,
        icon: const Icon(Icons.add),
        label: Text('New voucher'.tr),
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
          child: TextField(
            onChanged: (v) {
              _debounce?.cancel();
              _debounce = Timer(const Duration(milliseconds: 400), () {
                _query = v;
                _load();
              });
            },
            decoration: InputDecoration(
              hintText: 'Search voucher no., paid to or vehicle'.tr,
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
              _chip('All'.tr, ''),
              for (final t in types) _chip(t.label, t.code),
            ],
          ),
        ),
        if (_items.isNotEmpty && !_showCancelled)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 2, 20, 4),
            child: Row(children: [
              Expanded(child: Text('Total shown'.tr, style: const TextStyle(color: AppColors.onSurfaceVariant))),
              Text(formatInr(_sum), style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.primary)),
            ]),
          ),
        Expanded(child: _list()),
      ]),
    );
  }

  Widget _chip(String label, String code) {
    final selected = _type == code;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      child: ChoiceChip(
        label: Text(label, style: TextStyle(fontSize: 12, color: selected ? Colors.white : AppColors.primary)),
        selected: selected,
        selectedColor: AppColors.primary,
        backgroundColor: AppColors.surfaceContainerLow,
        showCheckmark: false,
        side: BorderSide.none,
        onSelected: (_) {
          setState(() => _type = code);
          _load();
        },
      ),
    );
  }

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
          padding: const EdgeInsets.all(32),
          child: Text('No vouchers yet. Tap New voucher for a driver advance, diesel, toll or other payment.'.tr,
              textAlign: TextAlign.center),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
        itemCount: _items.length,
        itemBuilder: (_, i) => VoucherTile(
          voucher: _items[i],
          onTap: () async {
            await Get.to(() => VoucherDetailScreen(uuid: _items[i].uuid!));
            _load();
          },
        ),
      ),
    );
  }
}

/// One voucher in a list: head, paid to, amount, date, linked LR / vehicle.
class VoucherTile extends StatelessWidget {
  final VoucherModel voucher;
  final VoidCallback? onTap;
  const VoucherTile({super.key, required this.voucher, this.onTap});

  @override
  Widget build(BuildContext context) {
    final v = voucher;
    final head = v.voucherTypeLabel ?? OptionController.to.labelOf(OptionLists.voucherType, v.voucherType);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Color(0xFFE2E8F0))),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${v.displayNo} · $head', style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(v.paidTo, maxLines: 1, overflow: TextOverflow.ellipsis),
                Text(
                  [formatDay(v.voucherDate), if (v.lrNo != null) 'LR ${v.lrNo}', if (v.vehicleNo != null) v.vehicleNo!].join(' · '),
                  style: const TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant),
                ),
              ]),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(formatInr(v.amount),
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: v.isCancelled ? AppColors.onSurfaceVariant : AppColors.primary,
                      decoration: v.isCancelled ? TextDecoration.lineThrough : null)),
              if (v.isCancelled) Text('Cancelled'.tr, style: const TextStyle(fontSize: 11, color: Color(0xFFDC2626))),
            ]),
          ]),
        ),
      ),
    );
  }
}
