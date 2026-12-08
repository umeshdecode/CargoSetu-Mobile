import 'package:cargo_setu/customer/services/template_service.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/quotation/widgets/quotation_widgets.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

export 'package:cargo_setu/quotation/widgets/quotation_widgets.dart' show formatInr, formatDay, numText, statusColor;

/// A status label and colour from an option list (LR_STATUS, CHALLAN_STATUS, POD_CONDITION).
class OptionStatusBadge extends StatelessWidget {
  final String listCode;
  final String status;
  const OptionStatusBadge(this.listCode, this.status, {super.key});

  @override
  Widget build(BuildContext context) {
    final opt = OptionController.to.find(listCode, status);
    final color = statusColor(opt?.metaString('color'));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(opt?.label ?? status, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700)),
    );
  }
}

/// A white rounded card with a title, used on the detail screens.
class LrCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<Widget> children;
  final Widget? trailing;
  const LrCard({super.key, required this.title, required this.icon, required this.children, this.trailing});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(icon, size: 18, color: AppColors.secondary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: AppColors.primary)),
              ),
              if (trailing != null) trailing!,
            ]),
            const SizedBox(height: 10),
            ...children,
          ],
        ),
      );
}

/// A label / value line on a detail card. Hidden when [value] is empty.
class InfoLine extends StatelessWidget {
  final String label;
  final String? value;
  final bool bold;
  const InfoLine(this.label, this.value, {super.key, this.bold = false});

  @override
  Widget build(BuildContext context) {
    if ((value ?? '').trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          width: 120,
          child: Text(label, style: const TextStyle(color: AppColors.onSurfaceVariant, fontSize: 12.5)),
        ),
        Expanded(
          child: Text(value!, style: TextStyle(fontSize: 13, fontWeight: bold ? FontWeight.w700 : FontWeight.w500)),
        ),
      ]),
    );
  }
}

/// Saves PDF bytes on the phone and opens them in the PDF viewer.
Future<void> openPdfBytes(List<int> bytes, String fileName) async {
  final path = await TemplateService().savePdfToFile(bytes: bytes, fileName: fileName);
  if (path == null) {
    AppSnackbar.error('Could not save the PDF on this phone.');
    return;
  }
  final uri = Uri.file(path);
  if (await canLaunchUrl(uri)) {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } else {
    AppSnackbar.info('Saved to $path', title: 'PDF saved');
  }
}

/// Opens WhatsApp to [phone] with [text]; the saved PDF is attached by the user.
Future<void> openWhatsApp(String? phone, String text) async {
  final digits = (phone ?? '').replaceAll(RegExp(r'[^\d]'), '');
  final to = digits.length == 10 ? '91$digits' : digits;
  final url = Uri.parse('https://wa.me/$to?text=${Uri.encodeComponent(text)}');
  if (await canLaunchUrl(url)) {
    await launchUrl(url, mode: LaunchMode.externalApplication);
  } else {
    AppSnackbar.error('Could not open WhatsApp');
  }
}

String safeFileName(String s) => s.replaceAll(RegExp(r'[^A-Za-z0-9-]'), '-');
