import 'dart:async';

import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../models/lr_model.dart';
import '../services/lr_api.dart';
import '../widgets/lr_widgets.dart';
import 'challan_detail_screen.dart';
import 'challan_form_screen.dart';

/// Truck hire challans (loading memos), newest first. Each one carries one or more LRs.
class ChallanListScreen extends StatefulWidget {
  final String title;
  const ChallanListScreen({super.key, this.title = 'Challans & POD'});

  @override
  State<ChallanListScreen> createState() => _ChallanListScreenState();
}

class _ChallanListScreenState extends State<ChallanListScreen> {
  final _api = LrApi();
  final _scroll = ScrollController();
  final List<ChallanModel> _items = [];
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
      final page = await _api.challans(status: _status, query: _query, page: more ? _page + 1 : 0);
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

  Future<void> _open(ChallanModel c) async {
    await Get.to(() => ChallanDetailScreen(uuid: c.uuid!));
    _load();
  }

  Future<void> _new() async {
    final saved = await Get.to<ChallanModel>(() => const ChallanFormScreen());
    if (saved != null) {
      await Get.to(() => ChallanDetailScreen(uuid: saved.uuid!));
    }
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final statuses = OptionController.to.list(OptionLists.challanStatus);
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.primary),
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.title, style: const TextStyle(color: AppColors.primary, fontSize: 19, fontWeight: FontWeight.w700)),
          Text('@total challans'.trParams({'total': '$_total'}), style: const TextStyle(color: AppColors.onSurfaceVariant, fontSize: 12)),
        ]),
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'new-challan',
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: _new,
        icon: const Icon(Icons.add),
        label: Text('New challan'.tr),
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
          child: TextField(
            onChanged: _search,
            decoration: InputDecoration(
              hintText: 'Search challan no., vehicle or owner'.tr,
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
          child: Text('No challans yet. Book LRs first, then put them on a truck with New challan.'.tr,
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
        itemBuilder: (_, i) => _ChallanTile(c: _items[i], onTap: () => _open(_items[i])),
      ),
    );
  }
}

class _ChallanTile extends StatelessWidget {
  final ChallanModel c;
  final VoidCallback onTap;
  const _ChallanTile({required this.c, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final hired = c.vehicleSource == 'HIRED';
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
                child: Text(c.displayNo,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppColors.primary)),
              ),
              OptionStatusBadge(OptionLists.challanStatus, c.status),
            ]),
            const SizedBox(height: 6),
            Row(children: [
              const Icon(Icons.local_shipping_outlined, size: 16, color: AppColors.secondary),
              const SizedBox(width: 6),
              Text(c.vehicleNo ?? 'No vehicle yet'.tr, style: const TextStyle(fontWeight: FontWeight.w600)),
              if (hired && c.ownerName != null)
                Expanded(
                  child: Text('  ·  ${c.ownerName}',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.onSurfaceVariant)),
                ),
            ]),
            const SizedBox(height: 4),
            Text(
              [c.route, formatDay(c.challanDate)].join(' · '),
              style: const TextStyle(color: AppColors.onSurfaceVariant, fontSize: 12.5),
            ),
            const SizedBox(height: 6),
            Row(children: [
              Text('@length LRs · @v pkgs · @numText kg'.trParams({'length': '${c.lrUuids.length}', 'v': '${c.totalPackages ?? 0}', 'numText': '${numText(c.totalWeight)}'}),
                  style: const TextStyle(fontSize: 12.5)),
              const Spacer(),
              if (hired)
                Text('Hire @formatInr'.trParams({'formatInr': '${formatInr(c.hireAmount, whole: true)}'}),
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            ]),
          ]),
        ),
      ),
    );
  }
}
