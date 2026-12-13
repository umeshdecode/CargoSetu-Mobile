import 'package:cargo_setu/l10n/language_service.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Languages from the APP_LANGUAGE option list; built-in English/Hindi only if the
/// server can't be reached (so the switch always works, even on the login screen).
Future<List<OptionItem>> appLanguages() async {
  final ctrl = OptionController.to;
  await ctrl.loadAppLanguages();
  final rows = ctrl.lists[OptionLists.appLanguage] ?? const <OptionItem>[];
  if (rows.isNotEmpty) return rows;
  return const [
    OptionItem(code: LanguageService.en, label: 'English', meta: {'native': 'English'}),
    OptionItem(code: LanguageService.hi, label: 'Hindi', meta: {'native': 'हिन्दी'}),
  ];
}

/// Name of a language in its own script ("हिन्दी"), falling back to the label.
String nativeName(OptionItem item) {
  final n = item.meta['native']?.toString().trim() ?? '';
  return n.isNotEmpty ? n : item.label;
}

/// Bottom sheet to pick the app language. Switches the whole app at once.
Future<void> showLanguagePicker(BuildContext context, {bool saveToProfile = true}) async {
  final languages = await appLanguages();
  if (!context.mounted) return;
  final service = LanguageService.to;
  final picked = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    backgroundColor: Colors.white,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
            child: Text('App language'.tr, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text('Choose the language for the whole app'.tr,
                style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
          ),
          for (final l in languages)
            RadioListTile<String>(
              value: l.code,
              groupValue: service.code.value,
              onChanged: (v) => Navigator.of(ctx).pop(v),
              title: Text(nativeName(l), style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: nativeName(l) != l.label ? Text(l.label) : null,
              activeColor: AppColors.primaryBlue,
            ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
  if (picked == null || picked == service.code.value) return;
  await service.change(picked, saveToProfile: saveToProfile);
  Get.snackbar('Language'.tr, 'Language changed'.tr,
      snackPosition: SnackPosition.BOTTOM, duration: const Duration(seconds: 2));
}

/// Card row "Language · हिन्दी" for profile and settings.
class LanguageTile extends StatelessWidget {
  final bool saveToProfile;
  const LanguageTile({super.key, this.saveToProfile = true});

  @override
  Widget build(BuildContext context) {
    final service = LanguageService.to;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => showLanguagePicker(context, saveToProfile: saveToProfile),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primaryBlueLight,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.translate_rounded, size: 20, color: AppColors.primaryBlue),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('App language'.tr, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text('Choose the language for the whole app'.tr,
                        style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                  ],
                ),
              ),
              Obx(() => Text(service.isHindi ? 'हिन्दी' : 'English',
                  style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.primaryBlue))),
              const Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}

/// Small "EN / हि" button for the login screen (not saved to a profile yet).
class LanguageSwitchButton extends StatelessWidget {
  const LanguageSwitchButton({super.key});

  @override
  Widget build(BuildContext context) {
    final service = LanguageService.to;
    return TextButton.icon(
      onPressed: () => showLanguagePicker(context, saveToProfile: false),
      icon: const Icon(Icons.translate_rounded, size: 18),
      label: Obx(() => Text(service.isHindi ? 'हिन्दी' : 'English')),
    );
  }
}
