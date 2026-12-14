import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../options/option_controller.dart';
import '../options/option_item.dart';
import '../theme/app_colors.dart';
import '../util/constant.dart';
import 'dial_code_picker.dart';
import 'package:get/get.dart' show Trans;

/// Reusable phone input field with country code picker.
/// Used in company form, signup, and any phone number fields.
class PhoneInputField extends StatefulWidget {
  final String label;
  final String initialCode;
  final String? initialNumber;
  final bool isRequired;
  final ValueChanged<String>? onCodeChanged;
  final ValueChanged<String>? onNumberChanged;
  final FormFieldValidator<String>? validator;

  const PhoneInputField({
    super.key,
    required this.label,
    this.initialCode = fallbackDialCode,
    this.initialNumber,
    this.isRequired = false,
    this.onCodeChanged,
    this.onNumberChanged,
    this.validator,
  });

  @override
  State<PhoneInputField> createState() => _PhoneInputFieldState();
}

class _PhoneInputFieldState extends State<PhoneInputField> {
  late String _countryCode;
  late TextEditingController _numberController;

  @override
  void initState() {
    super.initState();
    _countryCode = widget.initialCode;
    _numberController = TextEditingController(text: widget.initialNumber ?? '');
    // The digit limit for the pre-selected code (e.g. the +91 default) needs the
    // dial-code table loaded; otherwise dialCodeDigits() returns null and the
    // field falls back to an unrestricted 15-digit max until the user opens the picker.
    if (OptionController.to.find(OptionLists.countryDialCode, _countryCode) == null) {
      OptionController.to.loadDialCodes().then((_) {
        if (!mounted) return;
        setState(() {
          final max = dialCodeDigits(_countryCode);
          if (max != null && _numberController.text.length > max) {
            _numberController.text = _numberController.text.substring(0, max);
          }
        });
      });
    }
  }

  @override
  void dispose() {
    _numberController.dispose();
    super.dispose();
  }

  void _showCountryPicker() {
    showDialCodePicker(context, onSelect: (code) {
      setState(() {
        _countryCode = code;
        final max = dialCodeDigits(code);
        if (max != null && _numberController.text.length > max) {
          _numberController.text = _numberController.text.substring(0, max);
        }
      });
      widget.onCodeChanged?.call(_countryCode);
      widget.onNumberChanged?.call(_numberController.text);
    });
  }

  /// Runs the caller's validator first (e.g. "required"), then the country's digit count.
  String? _validate(String? v) {
    final external = widget.validator?.call(v);
    if (external != null) return external;
    final text = (v ?? '').trim();
    if (text.isEmpty) return null;
    return phoneError(_countryCode, text);
  }

  @override
  Widget build(BuildContext context) {
    final digits = dialCodeDigits(_countryCode);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Label
        RichText(
          text: TextSpan(
            text: widget.label,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
            children: widget.isRequired
                ? [
                    const TextSpan(
                      text: ' *',
                      style: TextStyle(color: AppColors.error),
                    ),
                  ]
                : null,
          ),
        ),
        const SizedBox(height: 8),
        // Input Row
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Country Code Button
            GestureDetector(
              onTap: _showCountryPicker,
              child: Container(
                height: 50,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: AppColors.border),
                  borderRadius:
                      BorderRadius.circular(Constant.BTN_ROUNDED_CORNER),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _countryCode,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.arrow_drop_down,
                        size: 20, color: AppColors.textSecondary),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            // Phone Number Field
            Expanded(
              child: TextFormField(
                controller: _numberController,
                keyboardType: TextInputType.phone,
                maxLength: digits ?? 15,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  if (digits != null) LengthLimitingTextInputFormatter(digits),
                ],
                onChanged: widget.onNumberChanged,
                validator: _validate,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                  color: AppColors.textPrimary,
                ),
                decoration: InputDecoration(
                  counterText: '',
                  hintText: digits != null ? '$digits-digit number' : 'Phone number'.tr,
                  hintStyle: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textHint,
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  border: OutlineInputBorder(
                    borderRadius:
                        BorderRadius.circular(Constant.BTN_ROUNDED_CORNER),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius:
                        BorderRadius.circular(Constant.BTN_ROUNDED_CORNER),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius:
                        BorderRadius.circular(Constant.BTN_ROUNDED_CORNER),
                    borderSide: const BorderSide(
                        color: AppColors.borderFocused, width: 2),
                  ),
                  errorBorder: OutlineInputBorder(
                    borderRadius:
                        BorderRadius.circular(Constant.BTN_ROUNDED_CORNER),
                    borderSide: const BorderSide(color: AppColors.error),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Get the full phone number (code + number)
  String get fullNumber => '$_countryCode${_numberController.text.trim()}';

  /// Get just the number part
  String get number => _numberController.text.trim();

  /// Get just the code part
  String get code => _countryCode;
}
