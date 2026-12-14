import 'package:cargo_setu/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart' show Trans;

/// Shared look for form screens: section cards, field labels, text fields and hints.
/// Use these (and [AppDropdown]) so every form in the app reads the same way.
class AppFormStyle {
  AppFormStyle._();

  static const Color error = Color(0xFFDC2626);
  static const Color errorFill = Color(0xFFFEF2F2);
  static const Color fill = Color(0xFFF8FAFC);
  static const Color border = AppColors.border;
  static const Color label = AppColors.textPrimary;
  static const Color helper = AppColors.textSecondary;
  static const Color hint = AppColors.textHint;
  static const Color accent = AppColors.primaryBlue;
  static const double radius = 12;

  static InputDecoration decoration({
    String? hint,
    IconData? icon,
    bool hasError = false,
    Widget? suffix,
    String? prefixText,
    bool enabled = true,
  }) {
    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius),
          borderSide: BorderSide(color: c, width: w),
        );
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: AppFormStyle.hint, fontSize: 13.5),
      prefixIcon: icon == null
          ? null
          : Icon(icon, size: 20, color: hasError ? error : AppColors.secondary),
      prefixText: prefixText,
      prefixStyle: const TextStyle(color: AppColors.textPrimary, fontSize: 14.5, fontWeight: FontWeight.w600),
      suffixIcon: suffix,
      isDense: true,
      filled: true,
      fillColor: !enabled ? AppColors.surfaceContainer : (hasError ? errorFill : fill),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: border(hasError ? error : AppFormStyle.border),
      enabledBorder: border(hasError ? error : AppFormStyle.border),
      disabledBorder: border(AppFormStyle.border),
      focusedBorder: border(hasError ? error : accent, 1.6),
    );
  }
}

/// Field label with an optional red "*" and an optional helper line under it.
class AppFieldLabel extends StatelessWidget {
  final String label;
  final bool required;
  final bool optional;
  final bool hasError;

  const AppFieldLabel(this.label, {super.key, this.required = false, this.optional = false, this.hasError = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text.rich(
        TextSpan(
          text: label,
          style: TextStyle(
            color: hasError ? AppFormStyle.error : AppFormStyle.label,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
          children: [
            if (required)
              const TextSpan(text: ' *', style: TextStyle(color: AppFormStyle.error, fontWeight: FontWeight.w700)),
            if (optional)
              TextSpan(
                text: '  (optional)'.tr,
                style: TextStyle(color: AppFormStyle.hint, fontSize: 11.5, fontWeight: FontWeight.w400),
              ),
          ],
        ),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

/// Error text (red, with icon) or helper text (grey) shown under a field.
class AppFieldFooter extends StatelessWidget {
  final String? helperText;
  final String? errorText;
  const AppFieldFooter({super.key, this.helperText, this.errorText});

  @override
  Widget build(BuildContext context) {
    final err = errorText ?? '';
    if (err.isNotEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 5),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 1),
              child: Icon(Icons.error_outline_rounded, size: 14, color: AppFormStyle.error),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Text(err,
                  style: const TextStyle(color: AppFormStyle.error, fontSize: 11.5, fontWeight: FontWeight.w500)),
            ),
          ],
        ),
      );
    }
    final help = helperText ?? '';
    if (help.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Text(help, style: const TextStyle(color: AppFormStyle.helper, fontSize: 11.5, height: 1.3)),
    );
  }
}

/// Labelled text field: label (with * when required), hint inside, helper or error underneath.
class AppTextField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final String? hintText;
  final String? helperText;
  final String? errorText;
  final IconData? icon;
  final bool required;
  final bool optional;
  final TextInputType? keyboardType;
  final bool digitsOnly;
  final bool decimal;
  final bool upperCase;
  final int? maxLength;
  final int maxLines;
  final String? prefixText;
  final bool enabled;
  final ValueChanged<String>? onChanged;
  final Widget? suffix;
  final TextCapitalization? textCapitalization;

  const AppTextField({
    super.key,
    required this.label,
    required this.controller,
    this.hintText,
    this.helperText,
    this.errorText,
    this.icon,
    this.required = false,
    this.optional = false,
    this.keyboardType,
    this.digitsOnly = false,
    this.decimal = false,
    this.upperCase = false,
    this.maxLength,
    this.maxLines = 1,
    this.prefixText,
    this.enabled = true,
    this.onChanged,
    this.suffix,
    this.textCapitalization,
  });

  @override
  Widget build(BuildContext context) {
    final hasError = (errorText ?? '').isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label.isNotEmpty) AppFieldLabel(label, required: required, optional: optional, hasError: hasError),
        TextField(
          controller: controller,
          onChanged: onChanged,
          enabled: enabled,
          maxLines: maxLines,
          minLines: 1,
          keyboardType: keyboardType ??
              (decimal
                  ? const TextInputType.numberWithOptions(decimal: true)
                  : (digitsOnly ? TextInputType.number : (maxLines > 1 ? TextInputType.multiline : TextInputType.text))),
          textCapitalization: textCapitalization ??
              (upperCase ? TextCapitalization.characters : TextCapitalization.sentences),
          inputFormatters: [
            if (digitsOnly) FilteringTextInputFormatter.digitsOnly,
            if (decimal) FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
            if (maxLength != null) LengthLimitingTextInputFormatter(maxLength),
            if (upperCase) _UpperCaseFormatter(),
          ],
          style: const TextStyle(fontSize: 14.5, color: AppColors.textPrimary),
          decoration: AppFormStyle.decoration(
            hint: hintText,
            icon: icon,
            hasError: hasError,
            suffix: suffix,
            prefixText: prefixText,
            enabled: enabled,
          ),
        ),
        AppFieldFooter(helperText: helperText, errorText: errorText),
      ],
    );
  }
}

/// Tappable field that looks like [AppTextField] (date pickers and similar).
class AppTapField extends StatelessWidget {
  final String label;
  final String? value;
  final String placeholder;
  final IconData icon;
  final VoidCallback onTap;
  final bool required;
  final bool optional;
  final String? helperText;
  final String? errorText;
  final VoidCallback? onClear;

  const AppTapField({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
    this.placeholder = 'Select',
    this.required = false,
    this.optional = false,
    this.helperText,
    this.errorText,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final hasError = (errorText ?? '').isNotEmpty;
    final hasValue = (value ?? '').isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label.isNotEmpty) AppFieldLabel(label, required: required, optional: optional, hasError: hasError),
        Material(
          color: hasError ? AppFormStyle.errorFill : AppFormStyle.fill,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppFormStyle.radius),
            side: BorderSide(color: hasError ? AppFormStyle.error : AppFormStyle.border),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppFormStyle.radius),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
              child: Row(
                children: [
                  Icon(icon, size: 20, color: hasError ? AppFormStyle.error : AppColors.secondary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      hasValue ? value! : placeholder,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        color: hasValue ? AppColors.textPrimary : AppFormStyle.hint,
                        fontWeight: hasValue ? FontWeight.w500 : FontWeight.w400,
                      ),
                    ),
                  ),
                  if (hasValue && onClear != null)
                    InkWell(
                      onTap: onClear,
                      child: const Icon(Icons.close_rounded, size: 18, color: AppFormStyle.hint),
                    )
                  else
                    const Icon(Icons.expand_more_rounded, size: 22, color: AppColors.textSecondary),
                ],
              ),
            ),
          ),
        ),
        AppFieldFooter(helperText: helperText, errorText: errorText),
      ],
    );
  }
}

/// White card with an icon, title and one-line description, holding a group of fields.
class AppFormSection extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final List<Widget> children;
  final Color? accent;
  final int? step;
  /// False shows only the header (a folded section).
  final bool showBody;

  const AppFormSection({
    super.key,
    required this.icon,
    required this.title,
    required this.children,
    this.subtitle,
    this.trailing,
    this.accent,
    this.step,
    this.showBody = true,
  });

  @override
  Widget build(BuildContext context) {
    final color = accent ?? AppColors.primaryBlue;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppFormStyle.border),
        boxShadow: const [BoxShadow(color: Color(0x0A0F172A), blurRadius: 10, offset: Offset(0, 3))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: color, size: 21),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (step != null)
                        Text('STEP @step'.trParams({'step': '$step'}),
                            style: TextStyle(
                                color: color, fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 0.6)),
                      Text(title,
                          style: const TextStyle(
                              color: AppColors.textPrimary, fontSize: 16, fontWeight: FontWeight.w700)),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(subtitle!,
                            style: const TextStyle(color: AppColors.textSecondary, fontSize: 12, height: 1.3)),
                      ],
                    ],
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
          if (showBody) ...[
            const Divider(height: 1, thickness: 1, color: Color(0xFFF1F5F9)),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
            ),
          ],
        ],
      ),
    );
  }
}

/// Small blue note with an info icon, for guidance inside a form section.
class AppInfoNote extends StatelessWidget {
  final String text;
  final IconData icon;
  final Color color;
  const AppInfoNote(this.text, {super.key, this.icon = Icons.info_outline_rounded, this.color = AppColors.primaryBlue});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: const TextStyle(fontSize: 12.5, color: AppColors.textPrimary, height: 1.35)),
          ),
        ],
      ),
    );
  }
}

/// Small grey caps heading that splits a section into groups ("PICKUP", "DROP").
class AppSubheading extends StatelessWidget {
  final String text;
  final IconData? icon;
  final Color? color;
  const AppSubheading(this.text, {super.key, this.icon, this.color});

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppColors.textSecondary;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          if (icon != null) ...[Icon(icon, size: 16, color: c), const SizedBox(width: 6)],
          Text(text.toUpperCase(),
              style: TextStyle(color: c, fontSize: 11.5, fontWeight: FontWeight.w800, letterSpacing: 0.7)),
          const SizedBox(width: 8),
          const Expanded(child: Divider(color: Color(0xFFE2E8F0), height: 1)),
        ],
      ),
    );
  }
}

class _UpperCaseFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) =>
      newValue.copyWith(text: newValue.text.toUpperCase());
}
