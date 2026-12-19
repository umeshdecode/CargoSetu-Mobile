import 'package:cargo_setu/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../models/price_breakup_model.dart';

final NumberFormat _inr = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);

String inr(num v) => _inr.format(v);

/// Freight, advance, balance, platform fee and the net amount, with when each part is due.
/// [asTransporter] picks the last line: what the transporter receives, or what the shipper pays.
class PriceBreakupCard extends StatelessWidget {
  final PriceBreakupModel? breakup;
  final bool asTransporter;
  final bool loading;

  const PriceBreakupCard({super.key, required this.breakup, this.asTransporter = true, this.loading = false});

  @override
  Widget build(BuildContext context) {
    final b = breakup;
    return Container(
      key: const ValueKey('price-breakup-card'),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(8)),
                child: const Icon(Icons.currency_rupee, size: 16, color: Color(0xFFB45309)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Payment breakup'.tr,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
              ),
              if (loading) const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
            ],
          ),
          const SizedBox(height: 6),
          if (b == null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(loading ? 'Working out the amounts…'.tr : 'Amounts are not available right now.'.tr,
                  style: const TextStyle(color: Color(0xFF64748B))),
            )
          else ...[
            _row('Total freight'.tr, inr(b.freight)),
            _row(
              b.advancePercent > 0
                  ? 'Advance (@pct%)'.trParams({'pct': '${b.advancePercent}'})
                  : 'Advance'.tr,
              b.advancePercent > 0 ? inr(b.advanceAmount) : 'None'.tr,
              hint: b.advancePercent > 0 && b.advanceDueHours > 0
                  ? 'Within @hours hours of loading'.trParams({'hours': '${b.advanceDueHours}'})
                  : null,
            ),
            _row(
              'Balance'.tr,
              inr(b.balanceAmount),
              hint: b.balanceDueHours > 0
                  ? 'Within @hours hours of POD upload'.trParams({'hours': '${b.balanceDueHours}'})
                  : 'After delivery'.tr,
            ),
            if (b.platformFee > 0)
              _row(
                'Platform fee'.tr,
                (b.transporterPaysFee == asTransporter ? '- ' : '') + inr(b.platformFee),
                hint: b.transporterPaysFee ? 'CargoSetu fee, paid by the transporter'.tr : 'CargoSetu fee, paid by the shipper'.tr,
                valueColor: b.transporterPaysFee == asTransporter ? const Color(0xFFDC2626) : null,
              ),
            const Divider(height: 22),
            Row(
              children: [
                Expanded(
                  child: Text(
                    asTransporter ? 'You will receive'.tr : 'You will pay'.tr,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                  ),
                ),
                Text(
                  inr(asTransporter ? b.transporterReceives : b.shipperPays),
                  key: const ValueKey('breakup-net'),
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFF15803D)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Freight is paid directly between shipper and transporter.'.tr,
              style: const TextStyle(fontSize: 11.5, color: Color(0xFF94A3B8)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _row(String label, String value, {String? hint, Color? valueColor}) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 9),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontSize: 14.5, color: Color(0xFF1E293B), fontWeight: FontWeight.w600)),
                if (hint != null) ...[
                  const SizedBox(height: 2),
                  Text(hint, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                ],
              ],
            ),
          ),
          Text(value,
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: valueColor ?? AppColors.textPrimary)),
        ],
      ),
    );
  }
}
