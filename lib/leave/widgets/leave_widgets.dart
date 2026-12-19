import 'package:cargo_setu/attendance/models/attendance_models.dart' show hexColor;
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../models/leave_models.dart';

/// "21 Dec" or "21 - 23 Dec 2026".
String dateRangeText(DateTime? from, DateTime? to) {
  if (from == null) return '-';
  final lang = Get.locale?.languageCode;
  if (to == null || to == from) return DateFormat('EEE, d MMM yyyy', lang).format(from);
  if (from.year == to.year && from.month == to.month) {
    return '${DateFormat('d', lang).format(from)} - ${DateFormat('d MMM yyyy', lang).format(to)}';
  }
  return '${DateFormat('d MMM', lang).format(from)} - ${DateFormat('d MMM yyyy', lang).format(to)}';
}

/// "3 days", "1 day", "0.5 day".
String daysLabel(double d) => d == 1 || d == 0.5 ? '@n day'.trParams({'n': daysText(d)}) : '@n days'.trParams({'n': daysText(d)});

/// Small balance card: big "available" number and the type name.
class BalanceCard extends StatelessWidget {
  final LeaveBalance balance;
  final VoidCallback? onTap;
  const BalanceCard(this.balance, {super.key, this.onTap});

  @override
  Widget build(BuildContext context) {
    final b = balance;
    final c = b.colour;
    final big = b.unlimited ? daysText(b.taken) : daysText(b.available ?? 0);
    final sub = b.unlimited
        ? 'taken this year'.tr
        : b.pending > 0
            ? '@n waiting'.trParams({'n': daysText(b.pending)})
            : b.compOff
                ? (b.nextExpiry == null
                    ? 'available'.tr
                    : 'expires @date'.trParams({'date': DateFormat('d MMM', Get.locale?.languageCode).format(b.nextExpiry!)}))
                : 'of @n'.trParams({'n': daysText((b.accrued + b.carriedForward + b.adjusted))});
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(color: c.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(6)),
                child: Text(b.short, style: TextStyle(color: c, fontWeight: FontWeight.w800, fontSize: 11)),
              ),
              const Spacer(),
              if (!b.paid) const Icon(Icons.money_off, size: 14, color: AppColors.textHint),
            ]),
            const SizedBox(height: 8),
            Text(big, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: c)),
            Text(b.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: AppColors.textPrimary)),
            Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
          ]),
        ),
      ),
    );
  }
}

/// Coloured status text.
class LeaveStatusText extends StatelessWidget {
  final String label;
  final String? color;
  const LeaveStatusText(this.label, this.color, {super.key});

  @override
  Widget build(BuildContext context) {
    final c = hexColor(color);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
      child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
          style: TextStyle(color: c, fontWeight: FontWeight.w700, fontSize: 11)),
    );
  }
}

/// One leave request: type, dates, days (paid / unpaid), status; [footer] for buttons.
class LeaveRequestCard extends StatelessWidget {
  final LeaveRequestItem request;
  final bool showName;
  final VoidCallback? onTap;
  final Widget? footer;
  const LeaveRequestCard(this.request, {super.key, this.showName = false, this.onTap, this.footer});

  @override
  Widget build(BuildContext context) {
    final r = request;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.border)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 4,
                height: 38,
                decoration: BoxDecoration(color: r.typeColour, borderRadius: BorderRadius.circular(4)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (showName && r.staffName != null)
                    Text(r.staffName!, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  Text(r.typeName,
                      style: TextStyle(
                          fontWeight: showName ? FontWeight.w500 : FontWeight.w700,
                          color: showName ? AppColors.textSecondary : AppColors.textPrimary)),
                  const SizedBox(height: 2),
                  Text(
                    r.half ? '${dateRangeText(r.fromDate, null)} · ${r.dayPartLabel ?? ''}' : dateRangeText(r.fromDate, r.toDate),
                    style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
                  ),
                ]),
              ),
              const SizedBox(width: 8),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 140),
                  child: LeaveStatusText(r.statusLabel, r.statusColor),
                ),
                const SizedBox(height: 6),
                Text(daysLabel(r.days), style: const TextStyle(fontWeight: FontWeight.w700)),
              ]),
            ]),
            if (r.unpaidDays > 0) ...[
              const SizedBox(height: 6),
              Text('@paid paid, @unpaid unpaid'.trParams({'paid': daysText(r.paidDays), 'unpaid': daysText(r.unpaidDays)}),
                  style: const TextStyle(fontSize: 12, color: AppColors.error, fontWeight: FontWeight.w600)),
            ],
            if (r.reason != null) ...[
              const SizedBox(height: 6),
              Text(r.reason!, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.textSecondary)),
            ],
            if (r.cancelWaiting && r.cancelReason != null) ...[
              const SizedBox(height: 4),
              Text('Why cancel: @reason'.trParams({'reason': r.cancelReason!}),
                  style: const TextStyle(fontSize: 12, color: AppColors.accentOrange)),
            ],
            if (r.decisionNote != null) ...[
              const SizedBox(height: 4),
              Text('Note: @note'.trParams({'note': r.decisionNote!}), style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            ],
            if (footer != null) ...[const SizedBox(height: 10), footer!],
          ]),
        ),
      ),
    );
  }
}

/// Asks for a note. [required] keeps the button off until something is written. Null = closed.
Future<String?> askLeaveNote(
  BuildContext context, {
  required String title,
  required String action,
  required Color color,
  bool required = false,
  String? hint,
}) {
  final c = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: c,
          maxLines: 3,
          onChanged: (_) => setLocal(() {}),
          decoration: InputDecoration(
            hintText: hint ?? (required ? 'Write the reason'.tr : 'Note (optional)'.tr),
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text('Cancel'.tr)),
          ElevatedButton(
            onPressed: required && c.text.trim().isEmpty ? null : () => Navigator.pop(ctx, c.text.trim()),
            style: ElevatedButton.styleFrom(backgroundColor: color, foregroundColor: Colors.white),
            child: Text(action),
          ),
        ],
      ),
    ),
  ).whenComplete(() => Future.delayed(const Duration(milliseconds: 300), c.dispose));
}
