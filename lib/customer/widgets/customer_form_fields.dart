import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

const _errorColor = Color(0xFFBA1A1A);

/// Card used by the customer form sections.
class CustomerFormCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget? trailing;
  final List<Widget> children;

  const CustomerFormCard({
    super.key,
    required this.icon,
    required this.title,
    required this.children,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8, offset: const Offset(0, 2)),
        ],
        border: Border.all(color: AppColors.surfaceContainerHigh.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: AppColors.secondary, size: 18),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(color: AppColors.primary, fontSize: 17, fontWeight: FontWeight.w700),
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const Divider(height: 22, thickness: 1),
          ...children,
        ],
      ),
    );
  }
}

/// Labelled text field with an inline error, matching the customer screens.
class CustomerInput extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final String? errorText;
  final String? hintText;
  final IconData? icon;
  final TextInputType? keyboardType;
  final bool digitsOnly;
  final bool upperCase;
  final int? maxLength;
  final int maxLines;
  final ValueChanged<String>? onChanged;

  const CustomerInput({
    super.key,
    required this.label,
    required this.controller,
    this.errorText,
    this.hintText,
    this.icon,
    this.keyboardType,
    this.digitsOnly = false,
    this.upperCase = false,
    this.maxLength,
    this.maxLines = 1,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final hasError = errorText != null && errorText!.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: hasError ? _errorColor : AppColors.onSurfaceVariant,
            fontSize: 12,
            fontWeight: hasError ? FontWeight.bold : FontWeight.w500,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 4),
        TextField(
          controller: controller,
          onChanged: onChanged,
          maxLines: maxLines,
          keyboardType: keyboardType ?? (digitsOnly ? TextInputType.number : TextInputType.text),
          textCapitalization: upperCase ? TextCapitalization.characters : TextCapitalization.none,
          inputFormatters: [
            if (digitsOnly) FilteringTextInputFormatter.digitsOnly,
            if (maxLength != null) LengthLimitingTextInputFormatter(maxLength),
            if (upperCase) _UpperCaseFormatter(),
          ],
          style: const TextStyle(fontSize: 14),
          decoration: _decoration(hintText, icon, hasError),
        ),
        if (hasError) ...[
          const SizedBox(height: 4),
          Text(errorText!, style: const TextStyle(color: _errorColor, fontSize: 11, fontWeight: FontWeight.w500)),
        ],
      ],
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

  const OptionDropdown({
    super.key,
    required this.label,
    required this.options,
    required this.value,
    required this.onChanged,
    this.valueIsLabel = false,
    this.hint = 'Select',
  });

  @override
  Widget build(BuildContext context) {
    String keyOf(OptionItem o) => valueIsLabel ? o.label : o.code;
    final keys = options.map(keyOf).toSet();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: AppColors.onSurfaceVariant, fontSize: 12, fontWeight: FontWeight.w500)),
        const SizedBox(height: 4),
        DropdownButtonFormField<String>(
          value: keys.contains(value) ? value : null,
          isExpanded: true,
          hint: Text(hint, style: const TextStyle(fontSize: 13)),
          items: [
            for (final o in options)
              DropdownMenuItem(value: keyOf(o), child: Text(o.label, overflow: TextOverflow.ellipsis)),
          ],
          onChanged: onChanged,
          decoration: _decoration(null, null, false),
        ),
      ],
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
      runSpacing: 4,
      children: [
        for (final o in options)
          FilterChip(
            label: Text(o.label, style: const TextStyle(fontSize: 12.5)),
            selected: selected.contains(o.code),
            onSelected: (_) => onToggle(o.code),
            selectedColor: AppColors.primary.withValues(alpha: 0.12),
            checkmarkColor: AppColors.primary,
            side: BorderSide(color: AppColors.surfaceContainerHigh),
          ),
      ],
    );
  }
}

InputDecoration _decoration(String? hint, IconData? icon, bool hasError) => InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: AppColors.onSurfaceVariant.withValues(alpha: 0.5), fontSize: 13),
      prefixIcon: icon != null ? Icon(icon, color: hasError ? _errorColor : AppColors.secondary, size: 18) : null,
      filled: true,
      fillColor: hasError ? const Color(0xFFFFF0F0) : AppColors.surfaceContainerLow,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: hasError ? _errorColor : AppColors.surfaceContainerHigh, width: hasError ? 1.5 : 1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: hasError ? _errorColor : AppColors.primary, width: 1.5),
      ),
    );

class _UpperCaseFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) =>
      newValue.copyWith(text: newValue.text.toUpperCase());
}

/// Flag emoji from an ISO 3166 code (meta "iso" of COUNTRY_DIAL_CODE), e.g. IN → 🇮🇳.
String flagOf(String? iso) {
  if (iso == null || iso.length != 2) return '🌐';
  final up = iso.toUpperCase();
  return String.fromCharCodes(up.codeUnits.map((c) => 0x1F1E6 + c - 65));
}

/// Digits expected after a dial code (meta "digits"), or null when unknown.
int? dialCodeDigits(String? code) {
  final d = OptionController.to.find(OptionLists.countryDialCode, code)?.meta['digits'];
  return d is num ? d.toInt() : null;
}

/// Phone field with a country code picker. Codes come from the server list COUNTRY_DIAL_CODE.
class PhoneInput extends StatelessWidget {
  final String label;
  final RxString code;
  final TextEditingController controller;
  final RxString? error;
  final String? hintText;

  const PhoneInput({
    super.key,
    required this.label,
    required this.code,
    required this.controller,
    this.error,
    this.hintText,
  });

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final codes = OptionController.to.list(OptionLists.countryDialCode);
      final digits = dialCodeDigits(code.value);
      final err = error?.value ?? '';
      final hasError = err.isNotEmpty;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: TextStyle(
                color: hasError ? _errorColor : AppColors.onSurfaceVariant,
                fontSize: 12,
                fontWeight: hasError ? FontWeight.bold : FontWeight.w500,
              )),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 112,
                child: DropdownButtonFormField<String>(
                  value: codes.any((o) => o.code == code.value) ? code.value : null,
                  isExpanded: true,
                  hint: Text(code.value.isEmpty ? 'Code' : code.value),
                  items: [
                    for (final o in codes)
                      DropdownMenuItem(
                        value: o.code,
                        child: Text('${flagOf(o.metaString('iso'))} ${o.code}', overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  selectedItemBuilder: (_) => [
                    for (final o in codes) Text('${flagOf(o.metaString('iso'))} ${o.code}'),
                  ],
                  onChanged: (v) {
                    if (v == null) return;
                    code.value = v;
                    final max = dialCodeDigits(v);
                    if (max != null && controller.text.length > max) {
                      controller.text = controller.text.substring(0, max);
                    }
                  },
                  decoration: _decoration(null, null, hasError),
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
                  style: const TextStyle(fontSize: 14),
                  decoration: _decoration(
                      hintText ?? (digits != null ? '$digits-digit number' : 'Mobile number'), null, hasError),
                ),
              ),
            ],
          ),
          if (hasError) ...[
            const SizedBox(height: 4),
            Text(err, style: const TextStyle(color: _errorColor, fontSize: 11, fontWeight: FontWeight.w500)),
          ],
        ],
      );
    });
  }
}
