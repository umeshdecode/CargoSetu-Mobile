import 'dart:async';

import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../models/invoice_model.dart';
import '../services/invoice_api.dart';
import '../widgets/invoice_widgets.dart';
import 'invoice_detail_screen.dart';
import 'new_invoice.dart';
import 'receipt_list_screen.dart';

/// GST invoices, newest first: what customers owe, status chips (including Overdue) and search.
class InvoiceListScreen extends StatefulWidget {
  final int? customerId;
  final String title;

  /// Shows proforma invoices instead of tax invoices.
  final bool proforma;
  const InvoiceListScreen({super.key, this.customerId, this.title = 'Invoices', this.proforma = false});

  @override
  State<InvoiceListScreen> createState() => _InvoiceListScreenState();
}

class _InvoiceListScreenState extends State<InvoiceListScreen> {
  final _api = InvoiceApi();
  final _scroll = ScrollController();
  final List<InvoiceModel> _items = [];
  InvoiceSummary? _summary;

  /// An INVOICE_STATUS code, or "OVERDUE" (a payment status), or empty for all.
  String _filter = '';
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
      final overdue = _filter == InvoiceStatus.overdue;
      final page = await _api.list(
        status: overdue ? null : _filter,
        paymentStatus: overdue ? InvoiceStatus.overdue : null,
        query: _query,
        customerId: widget.customerId,
        proforma: widget.proforma,
        page: more ? _page + 1 : 0,
      );
      if (!more && widget.customerId == null && !widget.proforma) {
        _api.summary().then((s) {
          if (mounted) setState(() => _summary = s);
        }).catchError((_) {});
      }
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

  void _search(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      _query = v;
      _load();
    });
  }

  Future<void> _open(InvoiceModel inv) async {
    await Get.to(() => InvoiceDetailScreen(uuid: inv.uuid!));
    _load();
  }

  Future<void> _new() async {
    await startNewInvoice(context, customerId: widget.customerId, proformaOnly: widget.proforma);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    // Proformas use PROFORMA / CONVERTED / DRAFT / CANCELLED; tax invoices never show the proforma ones.
    const proformaOnly = {InvoiceStatus.proforma, InvoiceStatus.converted};
    final statuses = OptionController.to.list(OptionLists.invoiceStatus).where((s) => widget.proforma
        ? (proformaOnly.contains(s.code) || s.code == InvoiceStatus.draft || s.code == InvoiceStatus.cancelled)
        : !proformaOnly.contains(s.code));
    final overdueLabel = OptionController.to.labelOf(OptionLists.paymentStatus, InvoiceStatus.overdue);
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.primary),
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.proforma ? 'Proforma invoices'.tr : widget.title, style: const TextStyle(color: AppColors.primary, fontSize: 19, fontWeight: FontWeight.w700)),
          Text('@total invoices'.trParams({'total': '$_total'}), style: const TextStyle(color: AppColors.onSurfaceVariant, fontSize: 12)),
        ]),
        actions: [
          if (!widget.proforma)
            IconButton(
              tooltip: 'Proforma invoices'.tr,
              icon: const Icon(Icons.description_outlined),
              onPressed: () async {
                await Get.to(() => InvoiceListScreen(customerId: widget.customerId, proforma: true));
                _load();
              },
            ),
          if (!widget.proforma)
          TextButton.icon(
            icon: const Icon(Icons.payments_outlined, size: 18),
            label: Text('Receipts'.tr),
            onPressed: () async {
              await Get.to(() => ReceiptListScreen(customerId: widget.customerId));
              _load();
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'new-invoice',
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: _new,
        icon: const Icon(Icons.add),
        label: Text(widget.proforma ? 'New proforma'.tr : 'New invoice'.tr),
      ),
      body: Column(children: [
        if (_summary != null) _summaryStrip(_summary!),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
          child: TextField(
            onChanged: _search,
            decoration: InputDecoration(
              hintText: 'Search invoice no. or party'.tr,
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
              if (!widget.proforma) _chip(overdueLabel.isEmpty ? 'Overdue'.tr : overdueLabel, InvoiceStatus.overdue),
              for (final s in statuses) _chip(s.label, s.code),
            ],
          ),
        ),
        Expanded(child: _list()),
      ]),
    );
  }

  Widget _summaryStrip(InvoiceSummary s) {
    Widget cell(String label, String value, {Color? color, VoidCallback? onTap}) => Expanded(
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: const TextStyle(fontSize: 11.5, color: AppColors.onSurfaceVariant)),
                const SizedBox(height: 2),
                Text(value,
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: color ?? AppColors.primary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
              ]),
            ),
          ),
        );
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(children: [
        cell('Customers owe'.tr, formatInr(s.outstanding, whole: true), onTap: () => _setFilter('')),
        cell('Overdue (@overdueCount)'.trParams({'overdueCount': '${s.overdueCount}'}), formatInr(s.overdue, whole: true),
            color: s.overdue > 0 ? const Color(0xFFDC2626) : null, onTap: () => _setFilter(InvoiceStatus.overdue)),
        cell('Received this month'.tr, formatInr(s.receivedThisMonth, whole: true), color: const Color(0xFF16A34A)),
      ]),
    );
  }

  void _setFilter(String code) {
    setState(() => _filter = code);
    _load();
  }

  Widget _chip(String label, String code) {
    final selected = _filter == code;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      child: ChoiceChip(
        label: Text(label, style: TextStyle(fontSize: 12, color: selected ? Colors.white : AppColors.primary)),
        selected: selected,
        selectedColor: AppColors.primary,
        backgroundColor: AppColors.surfaceContainerLow,
        showCheckmark: false,
        side: BorderSide.none,
        onSelected: (_) => _setFilter(code),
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
          child: Text(
              widget.proforma
                  ? 'No proforma invoices yet. Tap New proforma to make one from an accepted quotation.'.tr
                  : 'No invoices here. Tap New invoice to bill LRs, a quotation or a shifting.'.tr,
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
        itemBuilder: (_, i) => InvoiceTile(invoice: _items[i], onTap: () => _open(_items[i])),
      ),
    );
  }
}
