import 'package:cargo_setu/theme/app_theme.dart';
import 'package:cargo_setu/util/textfield.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/widgets/dial_code_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart' show Trans;

class StepContact extends StatefulWidget {
  final Map<String, String> data;
  final VoidCallback onChanged;

  const StepContact(this.data, {super.key, required this.onChanged});

  @override
  State<StepContact> createState() => _StepContactState();
}

class _StepContactState extends State<StepContact> {
  late final TextEditingController mobileController;

  /// DEFAULT COUNTRY CODE
  String countryCode = fallbackDialCode;

  @override
  void initState() {
    super.initState();

    /// Restore mobile if user comes back
    final storedMobile = widget.data['mobile'] ?? "";
    final restored = storedMobile.startsWith("+");

    // Country codes come from the COUNTRY_DIAL_CODE table.
    OptionController.to.loadDialCodes().then((_) {
      if (!mounted) return;
      final split = splitDialCode(storedMobile);
      setState(() {
        if (split != null) {
          countryCode = split.$1;
          mobileController.text = split.$2;
        } else if (!restored) {
          countryCode = defaultDialCode();
        }
      });
    });

    if (storedMobile.startsWith("+")) {
      final match = RegExp(r'^(\+\d{1,3})(\d+)$').firstMatch(storedMobile);
      if (match != null) {
        countryCode = match.group(1)!;
        mobileController = TextEditingController(text: match.group(2));
      } else {
        mobileController = TextEditingController();
      }
    } else {
      mobileController = TextEditingController(text: storedMobile);
    }
  }

  @override
  void dispose() {
    mobileController.dispose();
    super.dispose();
  }

  void _showCountryPicker() {
    showDialCodePicker(context, onSelect: (code) {
      setState(() => countryCode = code);
      _updateMobile();
    });
  }

  void _updateMobile() {
    widget.data['mobile'] = "$countryCode${mobileController.text}";
    widget.data['mobileCode'] = countryCode;
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        children: [
          CoustomTextField(
            labelText: "Mobile Number".tr,
            isRequired: true,
            keyboardType: TextInputType.phone,
            maxLength: 15,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
            ],
            textEditingController: mobileController,

            /// COUNTRY CODE PREFIX
            prefixIcon: InkWell(
              onTap: _showCountryPicker,
              child: Container(
                width: 65,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  border: Border(
                    right: BorderSide(
                      color: AppTheme.colorIconGrey,
                      width: 0.5,
                    ),
                  ),
                ),
                child: Text(
                  countryCode,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),

            onChanged: (_) => _updateMobile(),

            onTextValidator: (v) {
              if (v == null || v.isEmpty) {
                return "Mobile number is required".tr;
              }
              final digits = dialCodeDigits(countryCode);
              if (digits != null ? v.length != digits : v.length < 8) {
                return digits != null
                    ? "Mobile number must be @digits digits for @countryCode".trParams({'digits': "$digits", 'countryCode': "$countryCode"})
                    : "Enter valid mobile number".tr;
              }
              return null;
            },
          ),
        ],
      ),
    );
  }
}
