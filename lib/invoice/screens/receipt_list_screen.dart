import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../models/invoice_model.dart';
import '../services/invoice_api.dart';
import '../widgets/invoice_widgets.dart';
import 'receipt_detail_screen.dart';
import 'record_payment_screen.dart';

/// Money receipts, newest first.
class ReceiptListScreen extends StatefulWidget {
  final int? customerId;
  const ReceiptListScreen({super.key, this.customerId});

  @override
  State<ReceiptListScreen> createState() => _ReceiptListScreenState();
}

class _ReceiptListScreenState extends State<ReceiptListScreen> {
  final _api = InvoiceApi();
  final _scroll = ScrollController();
  final List<PaymentModel> _items = [];
  String _status = '';
  int _page = 0;
  int _pages = 1;
  int _total = 0;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    OptionController.to.load(OptionLists.invoice).then((_) {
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
    super.dispose();
  }

  Future<void> _load({bool more = false}) async {
    if (_loading || (more && _page + 1 >= _pages)) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await _api.payments(customerId: widget.customerId, status: _status, page: more ? _page + 1 : 0);
      if (!mounted) return;
      setState(() {
        if (!more) _items.clear();
        _items.addAll(page.items);
        _page = more ? _page + 1 : 0;
        _pages = page.totalPages;
        _total = page.total;
      });
    } catch (e) {
      if (mounted) setState(() => _error = InvoiceApi.messageOf(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final statuses = OptionController.to.list(OptionLists.receiptStatus);
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.primary),
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Receipts'.tr, style: TextStyle(color: AppColors.primary, fontSize: 19, fontWeight: FontWeight.w700)),
          Text('@total receipts'.trParams({'total': '$_total'}), style: const TextStyle(color: AppColors.onSurfaceVariant, fontSize: 12)),
        ]),
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'new-receipt',
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: () async {
          await Get.to<PaymentModel>(() => RecordPaymentScreen(customerId: widget.customerId));
          _load();
        },
        icon: const Icon(Icons.add),
        label: Text('Record payment'.tr),
      ),
      body: Column(children: [
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              _chip('All'.tr, ''),
              for (final s in statuses) _chip(s.label, s.code),
            ],
          ),
        ),
        Expanded(child: _list()),
      ]),
    );
  }

  Widget _chip(String label, String code) {
    final selected = _status == code;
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
          setState(() => _status = code);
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
        child: Padding(padding: EdgeInsets.all(32), child: Text('No receipts yet.'.tr, textAlign: TextAlign.center)),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
        itemCount: _items.length,
        itemBuilder: (_, i) => ReceiptTile(
          payment: _items[i],
          onTap: () async {
            await Get.to(() => ReceiptDetailScreen(uuid: _items[i].uuid!));
            _load();
          },
        ),
      ),
    );
  }
}
