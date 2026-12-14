import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/widgets/app_dropdown.dart';
import 'package:cargo_setu/widgets/app_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
export 'package:cargo_setu/widgets/dial_code_picker.dart' show flagOf, dialCodeDigits, phoneError;
import 'package:cargo_setu/widgets/dial_code_picker.dart';

/// Splits a trailing " *" off a label: ("Name *") → ("Name", true).
(String, bool) _splitRequired(String label) {
  final t = label.trimRight();
  if (t.endsWith('*')) return (t.substring(0, t.length - 1).trimRight(), true);
  return (t, false);
}

/// Card used by the customer form sections. Same look as [AppFormSection].
class CustomerFormCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final List<Widget> children;
  final bool showBody;

  const CustomerFormCard({
    super.key,
    required this.icon,
    required this.title,
    required this.children,
    this.subtitle,
    this.trailing,
    this.showBody = true,
  });

  @override
  Widget build(BuildContext context) => AppFormSection(
      icon: icon, title: title, subtitle: subtitle, trailing: trailing, showBody: showBody, children: children);
}

/// Labelled text field with helper or error text. A label ending in "*" is shown as required.
class CustomerInput extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final String? errorText;
  final String? hintText;
  final String? helperText;
  final IconData? icon;
  final TextInputType? keyboardType;
  final bool digitsOnly;
  final bool upperCase;
  final bool optional;
  final int? maxLength;
  final int maxLines;
  final ValueChanged<String>? onChanged;

  const CustomerInput({
    super.key,
    required this.label,
    required this.controller,
    this.errorText,
    this.hintText,
    this.helperText,
    this.icon,
    this.keyboardType,
    this.digitsOnly = false,
    this.upperCase = false,
    this.optional = false,
    this.maxLength,
    this.maxLines = 1,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final (text, required) = _splitRequired(label);
    return AppTextField(
      label: text,
      required: required,
      optional: optional,
      controller: controller,
      errorText: errorText,
      hintText: hintText,
      helperText: helperText,
      icon: icon,
      keyboardType: keyboardType,
      digitsOnly: digitsOnly,
      upperCase: upperCase,
      maxLength: maxLength,
      maxLines: maxLines,
      onChanged: onChanged,
      textCapitalization: keyboardType == TextInputType.emailAddress ? TextCapitalization.none : null,
    );
  }
}

/// Dropdown over a server option list. [valueIsLabel] stores the label (used for states).
class OptionDropdown extends StatelessWidget {
  final String label;
  final List<OptionItem> options;
  final String? value;
  final ValueChanged<String?> onChanged;
  final bool valueIsLabel;
  final String hint;
  final String? helperText;
  final IconData? icon;
  final bool clearable;

  const OptionDropdown({
    super.key,
    required this.label,
    required this.options,
    required this.value,
    required this.onChanged,
    this.valueIsLabel = false,
    this.hint = 'Select',
    this.helperText,
    this.icon,
    this.clearable = true,
  });

  @override
  Widget build(BuildContext context) {
    final (text, required) = _splitRequired(label);
    return AppDropdown<String>(
      label: text,
      required: required,
      items: optionDropdownItems(options, valueIsLabel: valueIsLabel),
      value: value,
      hint: hint,
      helperText: helperText,
      icon: icon,
      clearable: clearable && !required,
      searchHint: 'Search @toLowerCase'.trParams({'toLowerCase': '${text.toLowerCase()}'}),
      onChanged: onChanged,
    );
  }
}

/// Multi-select chips over a server option list.
class OptionChips extends StatelessWidget {
  final List<OptionItem> options;
  final List<String> selected;
  final ValueChanged<String> onToggle;

  const OptionChips({super.key, required this.options, required this.selected, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final o in options)
          FilterChip(
            label: Text(o.label),
            labelStyle: TextStyle(
              fontSize: 12.5,
              fontWeight: selected.contains(o.code) ? FontWeight.w700 : FontWeight.w500,
              color: selected.contains(o.code) ? AppColors.primaryBlueDark : AppColors.textPrimary,
            ),
            selected: selected.contains(o.code),
            onSelected: (_) => onToggle(o.code),
            backgroundColor: Colors.white,
            selectedColor: AppColors.primaryBlueLight,
            checkmarkColor: AppColors.primaryBlue,
            side: BorderSide(color: selected.contains(o.code) ? const Color(0xFF93C5FD) : AppFormStyle.border),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          ),
      ],
    );
  }
}

/// Phone field with a searchable country code picker. Codes come from the server list COUNTRY_DIAL_CODE.
class PhoneInput extends StatelessWidget {
  final String label;
  final RxString code;
  final TextEditingController controller;
  final RxString? error;
  final String? hintText;
  final String? helperText;
  final bool optional;

  const PhoneInput({
    super.key,
    required this.label,
    required this.code,
    required this.controller,
    this.error,
    this.hintText,
    this.helperText,
    this.optional = false,
  });

  @override
  Widget build(BuildContext context) {
    final (text, required) = _splitRequired(label);
    return Obx(() {
      final codes = OptionController.to.list(OptionLists.countryDialCode);
      final digits = dialCodeDigits(code.value);
      final err = error?.value ?? '';
      final hasError = err.isNotEmpty;
      final current = OptionController.to.find(OptionLists.countryDialCode, code.value);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          AppFieldLabel(text, required: required, optional: optional, hasError: hasError),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Material(
                color: hasError ? AppFormStyle.errorFill : AppFormStyle.fill,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppFormStyle.radius),
                  side: BorderSide(color: hasError ? AppFormStyle.error : AppFormStyle.border),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppFormStyle.radius),
                  onTap: () async {
                    FocusScope.of(context).unfocus();
                    final picked = await showAppSelectSheet<String>(
                      context,
                      title: 'Country code'.tr,
                      selected: code.value,
                      searchable: true,
                      searchHint: 'Search country or code'.tr,
                      emptyText: 'Could not load country codes. Check your connection.'.tr,
                      items: [
                        for (final o in codes)
                          AppDropdownItem(
                            value: o.code,
                            label: o.label,
                            subtitle: o.code,
                            searchText: o.code,
                            leading: Text(flagOf(o.metaString('iso')), style: const TextStyle(fontSize: 22)),
                          ),
                      ],
                    );
                    if (picked == null) return;
                    code.value = picked.value;
                    final max = dialCodeDigits(picked.value);
                    if (max != null && controller.text.length > max) {
                      controller.text = controller.text.substring(0, max);
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 13),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(flagOf(current?.metaString('iso')), style: const TextStyle(fontSize: 18)),
                        const SizedBox(width: 6),
                        Text(code.value.isEmpty ? 'Code'.tr : code.value,
                            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
                        const Icon(Icons.expand_more_rounded, size: 20, color: AppColors.textSecondary),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: controller,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    if (digits != null) LengthLimitingTextInputFormatter(digits),
                  ],
                  style: const TextStyle(fontSize: 14.5, letterSpacing: 0.4),
                  decoration: AppFormStyle.decoration(
                    hint: hintText ?? (digits != null ? '$digits-digit mobile number' : 'Mobile number'.tr),
                    hasError: hasError,
                  ),
                ),
              ),
            ],
          ),
          AppFieldFooter(helperText: helperText, errorText: err),
        ],
      );
    });
  }
}
