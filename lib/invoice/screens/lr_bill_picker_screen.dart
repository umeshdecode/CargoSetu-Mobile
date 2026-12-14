import 'dart:async';

import 'package:cargo_setu/lr/models/lr_model.dart';
import 'package:cargo_setu/lr/screens/lr_list_screen.dart' show LrTile;
import 'package:cargo_setu/lr/services/lr_api.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/util/close_screen.dart';
import 'package:flutter/material.dart';

import '../widgets/invoice_widgets.dart';
import 'package:get/get.dart' show Trans;

/// Picks LRs to bill: booked, in-transit or delivered LRs that are on no invoice yet. Once
/// the first LR is ticked, only LRs of the same billing party can be added. Returns their uuids.
class LrBillPickerScreen extends StatefulWidget {
  final int? customerId;

  /// LRs already ticked (for example the LR the user came from).
  final List<String> preselected;
  const LrBillPickerScreen({super.key, this.customerId, this.preselected = const []});

  @override
  State<LrBillPickerScreen> createState() => _LrBillPickerScreenState();
}

class _LrBillPickerScreenState extends State<LrBillPickerScreen> {
  final _api = LrApi();
  final List<LrModel> _items = [];
  final Map<String, LrModel> _picked = {};
  late final Set<String> _pending = {...widget.preselected};
  String _query = '';
  bool _loading = false;
  String? _error;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await _api.list(forInvoice: true, customerId: widget.customerId, query: _query, size: 100);
      if (!mounted) return;
      setState(() {
        _items
          ..clear()
          ..addAll(page.items);
        for (final lr in page.items) {
          if (lr.uuid != null && _pending.remove(lr.uuid)) _picked[lr.uuid!] = lr;
        }
      });
    } catch (e) {
      if (mounted) setState(() => _error = LrApi.messageOf(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Who pays for the LR: its customer, else the payer's name.
  static String _payerKey(LrModel lr) => lr.customerId != null ? 'c${lr.customerId}' : 'n${(lr.payerName ?? '').trim().toLowerCase()}';

  bool _canPick(LrModel lr) => _picked.isEmpty || _picked.values.any((p) => _payerKey(p) == _payerKey(lr));

  @override
  Widget build(BuildContext context) {
    final total = _picked.values.fold<double>(0, (s, lr) => s + (lr.freightTotal ?? 0));
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.primary),
        title: Text('LRs to bill'.tr, style: TextStyle(color: AppColors.primary, fontSize: 18, fontWeight: FontWeight.w700)),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary, minimumSize: const Size.fromHeight(48)),
            onPressed: _picked.isEmpty ? null : () => closeScreen(_picked.keys.toList()),
            icon: const Icon(Icons.receipt_long_outlined),
            label: Text(_picked.isEmpty
                ? 'Tick the LRs to bill'.tr
                : 'Bill @length LR@s · @formatInr'.trParams({'length': '${_picked.length}', 's': '${_picked.length == 1 ? '' : 's'}', 'formatInr': '${formatInr(total, whole: true)}'})),
          ),
        ),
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
              hintText: 'Search LR no., party or vehicle'.tr,
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: AppColors.surfaceContainerLow,
              contentPadding: const EdgeInsets.symmetric(vertical: 10),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            ),
          ),
        ),
        if (_picked.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
            child: Text('Billing @party. LRs of other parties are greyed out.'.trParams({'party': '${_picked.values.first.payerName ?? 'the same party'}'}),
                style: const TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant)),
          ),
        Expanded(child: _list()),
      ]),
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
          padding: EdgeInsets.all(32),
          child: Text('No LRs waiting to be billed. Book an LR first.'.tr, textAlign: TextAlign.center),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: _items.length,
      itemBuilder: (_, i) {
        final lr = _items[i];
        final picked = _picked.containsKey(lr.uuid);
        final enabled = picked || _canPick(lr);
        void toggle() => setState(() => picked ? _picked.remove(lr.uuid) : _picked[lr.uuid!] = lr);
        return Opacity(
          opacity: enabled ? 1 : 0.45,
          child: LrTile(
            lr: lr,
            onTap: enabled ? toggle : null,
            trailing: Checkbox(value: picked, onChanged: enabled ? (_) => toggle() : null),
          ),
        );
      },
    );
  }
}
