import 'package:cargo_setu/company/company_controller.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

final NumberFormat _inr = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 2);
final NumberFormat _inr0 = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
final DateFormat _day = DateFormat('d MMM yyyy');

String formatInr(num? v, {bool whole = false}) => (whole ? _inr0 : _inr).format(v ?? 0);
String formatDay(DateTime? d) => d == null ? '-' : _day.format(d);

/// Plain number for a text field: "1500" rather than "1500.0".
String numText(num? v) {
  if (v == null) return '';
  if (v == v.roundToDouble()) return v.toInt().toString();
  return v.toString();
}

/// Colour names a status option can carry in its meta ("color").
Color statusColor(String? name) {
  switch (name) {
    case 'blue':
      return const Color(0xFF2563EB);
    case 'green':
      return const Color(0xFF16A34A);
    case 'red':
      return const Color(0xFFDC2626);
    case 'orange':
      return const Color(0xFFEA580C);
    default:
      return const Color(0xFF64748B);
  }
}

/// The status label and colour from the QUOTATION_STATUS list.
class QuotationStatusBadge extends StatelessWidget {
  final String status;
  const QuotationStatusBadge(this.status, {super.key});

  @override
  Widget build(BuildContext context) {
    final opt = OptionController.to.find(OptionLists.quotationStatus, status);
    final color = statusColor(opt?.metaString('color'));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        opt?.label ?? status,
        style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// Quote types the company can use: a QUOTE_TYPE option shows when its meta "module"
/// is enabled for the company (the server checks again).
List<OptionItem> allowedQuoteTypes() {
  final company =
      Get.isRegistered<CompanyController>() ? Get.find<CompanyController>().currentCompany.value : null;
  return OptionController.to.list(OptionLists.quoteType).where((o) {
    final m = o.metaString('module');
    return m == null || company == null || company.hasModule(m);
  }).toList();
}

/// Label/value row used in totals and details.
class AmountRow extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;
  final Color? color;
  const AmountRow(this.label, this.value, {super.key, this.bold = false, this.color});

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: bold ? 15 : 13,
      fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
      color: color ?? (bold ? AppColors.primary : AppColors.onSurfaceVariant),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(value, style: style),
        ],
      ),
    );
  }
}
