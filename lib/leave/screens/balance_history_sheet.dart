import 'package:cargo_setu/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../models/leave_models.dart';
import '../services/leave_service.dart';

/// How a balance is made up (credits, carry forward, taken, HR changes) and its ledger lines.
Future<void> showBalanceHistorySheet(
  BuildContext context, {
  required LeaveService api,
  required LeaveBalance balance,
  int? staffId,
  VoidCallback? onApply,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => _BalanceSheet(api: api, balance: balance, staffId: staffId, onApply: onApply),
  );
}

class _BalanceSheet extends StatefulWidget {
  final LeaveService api;
  final LeaveBalance balance;
  final int? staffId;
  final VoidCallback? onApply;
  const _BalanceSheet({required this.api, required this.balance, this.staffId, this.onApply});

  @override
  State<_BalanceSheet> createState() => _BalanceSheetState();
}

class _BalanceSheetState extends State<_BalanceSheet> {
  BalanceHistory? _history;
  String? _error;

  @override
  void initState() {
    super.initState();
    widget.api.history(widget.balance.leaveTypeId, staffId: widget.staffId).then((h) {
      if (mounted) setState(() => _history = h);
    }).catchError((Object e) {
      if (mounted) setState(() => _error = LeaveService.messageOf(e));
    });
  }

  @override
  Widget build(BuildContext context) {
    final b = _history?.balance ?? widget.balance;
    final lang = Get.locale?.languageCode;
    final rows = <(String, String)>[
      if (!b.unlimited && !b.compOff) ...[
        if (b.carriedForward != 0) ('Carried from last year'.tr, '+${daysText(b.carriedForward)}'),
        ('Added this year'.tr, '+${daysText(b.accrued)}'),
      ],
      if (b.compOff) ...[
        ('Earned'.tr, '+${daysText(b.earned)}'),
        if (b.expired > 0) ('Lapsed (not used in time)'.tr, '-${daysText(b.expired)}'),
      ],
      if (b.adjusted != 0) ('Changed by HR'.tr, '${b.adjusted > 0 ? '+' : ''}${daysText(b.adjusted)}'),
      ('Taken'.tr, b.taken == 0 ? '0' : '-${daysText(b.taken)}'),
      if (b.pending > 0) ('Waiting for approval'.tr, '-${daysText(b.pending)}'),
    ];
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(
              child: Container(width: 40, height: 4, decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(2))),
            ),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: Text(b.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
              if (!b.unlimited)
                Text(daysText(b.available ?? 0), style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: b.colour)),
            ]),
            if (!b.unlimited) Text('available'.tr, style: const TextStyle(color: AppColors.textSecondary)),
            const SizedBox(height: 14),
            for (final (label, value) in rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [
                  Expanded(child: Text(label, style: const TextStyle(color: AppColors.textSecondary))),
                  Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
                ]),
              ),
            if (b.compOff && b.nextExpiry != null) ...[
              const SizedBox(height: 6),
              Text('@n day(s) expire on @date'.trParams({
                'n': daysText(b.nextExpiryDays),
                'date': DateFormat('d MMM yyyy', lang).format(b.nextExpiry!),
              }), style: const TextStyle(color: AppColors.accentOrange, fontWeight: FontWeight.w600)),
            ],
            const Divider(height: 28),
            Text('History'.tr, style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            if (_error != null)
              Text(_error!, style: const TextStyle(color: AppColors.error))
            else if (_history == null)
              const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()))
            else if (_history!.entries.isEmpty)
              Text('Nothing taken or changed yet'.tr, style: const TextStyle(color: AppColors.textSecondary))
            else
              for (final e in _history!.entries.reversed)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    SizedBox(
                      width: 64,
                      child: Text(e.date == null ? '-' : DateFormat('d MMM', lang).format(e.date!),
                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                    ),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(e.kindLabel, style: const TextStyle(fontWeight: FontWeight.w600)),
                        if (e.note != null || e.by != null)
                          Text([if (e.note != null) e.note!, if (e.by != null) e.by!].join(' · '),
                              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                        if (e.expiresOn != null)
                          Text('Valid till @date'.trParams({'date': DateFormat('d MMM yyyy', lang).format(e.expiresOn!)}),
                              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                      ]),
                    ),
                    Text('${e.days > 0 ? '+' : ''}${daysText(e.days)}',
                        style: TextStyle(fontWeight: FontWeight.w700, color: e.days < 0 ? AppColors.error : AppColors.success)),
                  ]),
                ),
            if (widget.onApply != null) ...[
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    widget.onApply!();
                  },
                  icon: const Icon(Icons.add),
                  label: Text('Apply @name'.trParams({'name': b.name})),
                ),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}
