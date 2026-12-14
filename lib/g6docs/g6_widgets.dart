import 'package:cargo_setu/invoice/widgets/invoice_widgets.dart' show PdfAction, showPdfSheet;
import 'package:cargo_setu/lr/widgets/lr_widgets.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'g6_api.dart';

/// Colour from an option's meta "color" (#rrggbb), or [fallback].
Color hexColor(String? hex, {Color fallback = const Color(0xFF6B7280)}) {
  final h = (hex ?? '').replaceAll('#', '');
  final v = int.tryParse(h, radix: 16);
  if (h.length != 6 || v == null) return fallback;
  return Color(0xFF000000 | v);
}

/// Colour of an option code from its meta "color".
Color optionColor(String list, String? code) => hexColor(OptionController.to.find(list, code)?.metaString('color'));

class StatusChip extends StatelessWidget {
  final String label;
  final Color color;
  const StatusChip(this.label, this.color, {super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
        child: Text(label, style: TextStyle(color: color, fontSize: 11.5, fontWeight: FontWeight.w700)),
      );
}

/// The usual app bar of these screens.
PreferredSizeWidget g6AppBar(String title, {String? subtitle, List<Widget> actions = const []}) => AppBar(
      backgroundColor: AppColors.surface,
      elevation: 0,
      iconTheme: const IconThemeData(color: AppColors.primary),
      title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(color: AppColors.primary, fontSize: 18, fontWeight: FontWeight.w700)),
        if ((subtitle ?? '').isNotEmpty) Text(subtitle!, style: const TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant)),
      ]),
      actions: actions,
    );

/// Spinner, or the error with Try again.
Widget loadingOrError(String? error, VoidCallback retry) => Center(
      child: error == null
          ? const CircularProgressIndicator()
          : Padding(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(error, textAlign: TextAlign.center),
                TextButton(onPressed: retry, child: Text('Try again'.tr)),
              ]),
            ),
    );

/// A wide filled button for the bottom of a form.
Widget bottomButton({required String label, required IconData icon, required bool busy, required VoidCallback? onPressed}) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: AppColors.primary, minimumSize: const Size.fromHeight(50)),
          onPressed: busy ? null : onPressed,
          icon: busy
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : Icon(icon),
          label: Text(label),
        ),
      ),
    );

/// Asks Preview / Download / WhatsApp, fetches the PDF and does it.
Future<void> pdfFlow(BuildContext context,
    {required String title, required Future<List<int>> Function() fetch, required String fileName, String? phone, required String text}) async {
  final picked = await showPdfSheet(context, title: title);
  if (picked == null) return;
  try {
    final bytes = await fetch();
    final name = '${safeFileName(fileName)}.pdf';
    switch (picked.$1) {
      case PdfAction.preview:
        await openPdfBytes(bytes, name);
      case PdfAction.download:
        await downloadPdfBytes(bytes, name);
      case PdfAction.whatsapp:
        await sharePdfOnWhatsApp(bytes, name, phone: phone, text: text);
    }
  } catch (e) {
    AppSnackbar.error(G6Api.messageOf(e));
  }
}

/// Asks for a note. [required] keeps OK disabled until something is typed. Null when backed out.
Future<String?> askNote(BuildContext context, {required String title, required String okLabel, String? hint, bool required = false}) async {
  final c = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: c,
          autofocus: true,
          maxLines: 3,
          onChanged: (_) => set(() {}),
          decoration: InputDecoration(hintText: hint ?? (required ? 'Reason'.tr : 'Reason (optional)'.tr)),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text('Back'.tr)),
          TextButton(
            onPressed: required && c.text.trim().isEmpty ? null : () => Navigator.of(ctx).pop(true),
            child: Text(okLabel),
          ),
        ],
      ),
    ),
  );
  final text = c.text.trim();
  Future<void>.delayed(const Duration(milliseconds: 800), c.dispose);
  return ok == true ? text : null;
}

/// One tappable row of a list card.
class DocRow extends StatelessWidget {
  final String title;
  final String subtitle;
  final String? amount;
  final Widget? badge;
  final bool struck;
  final VoidCallback onTap;
  const DocRow({super.key, required this.title, required this.subtitle, this.amount, this.badge, this.struck = false, required this.onTap});

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: TextStyle(fontWeight: FontWeight.w700, decoration: struck ? TextDecoration.lineThrough : null)),
                Text(subtitle, style: const TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant)),
              ]),
            ),
            if (badge != null) ...[badge!, const SizedBox(width: 6)],
            if (amount != null) Text(amount!, style: const TextStyle(fontWeight: FontWeight.w700)),
            const Icon(Icons.chevron_right, size: 18),
          ]),
        ),
      );
}
