import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart' show Trans;

/// Country dial codes for every phone field (login, signup, company, customer).
/// The list is the server table COUNTRY_DIAL_CODE, so a new country needs only a
/// new row there. Signup and login read it before the user has a token, through
/// the public single-list endpoint.

/// Used only when the table has not loaded (no network yet).
const String fallbackDialCode = '+91';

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

/// Returns an error when [number] doesn't have the digit count of dial code [code].
/// Call this only when [number] is non-empty — callers own their own "required" check.
String? phoneError(String code, String number, {String what = 'Mobile number'}) {
  final digits = dialCodeDigits(code);
  final n = number.replaceAll(RegExp(r'\D'), '');
  if (digits != null && n.length != digits) return '$what must be $digits digits for $code';
  return null;
}

/// The code the table marks as default, or [fallbackDialCode] before it loads.
String defaultDialCode() =>
    OptionController.to.defaultCode(OptionLists.countryDialCode) ?? fallbackDialCode;

/// Splits "+919876543210" into ("+91", "9876543210") using the longest known code.
/// Returns null when no known code matches.
(String, String)? splitDialCode(String? full) {
  if (full == null || !full.startsWith('+')) return null;
  final codes = OptionController.to.list(OptionLists.countryDialCode).map((o) => o.code).toList()
    ..sort((a, b) => b.length.compareTo(a.length));
  for (final c in codes) {
    if (full.startsWith(c) && full.length > c.length) return (c, full.substring(c.length));
  }
  return null;
}

/// Bottom sheet listing the COUNTRY_DIAL_CODE table with search.
Future<void> showDialCodePicker(BuildContext context, {required ValueChanged<String> onSelect}) async {
  await OptionController.to.loadDialCodes();
  if (!context.mounted) return;
  final all = OptionController.to.list(OptionLists.countryDialCode);
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (ctx) => _DialCodeSheet(items: all, onSelect: onSelect),
  );
}

class _DialCodeSheet extends StatefulWidget {
  final List<OptionItem> items;
  final ValueChanged<String> onSelect;
  const _DialCodeSheet({required this.items, required this.onSelect});

  @override
  State<_DialCodeSheet> createState() => _DialCodeSheetState();
}

class _DialCodeSheetState extends State<_DialCodeSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final shown = widget.items
        .where((o) => q.isEmpty || o.label.toLowerCase().contains(q) || o.code.contains(q))
        .toList();
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.7,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: TextField(
                autofocus: false,
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: 'Search country'.tr,
                  prefixIcon: Icon(Icons.search, color: Colors.grey.shade600),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
            Expanded(
              child: widget.items.isEmpty
                  ? Center(child: Text('Could not load country codes. Check your connection.'.tr))
                  : ListView.builder(
                      itemCount: shown.length,
                      itemBuilder: (_, i) {
                        final o = shown[i];
                        return ListTile(
                          leading: Text(flagOf(o.metaString('iso')), style: const TextStyle(fontSize: 22)),
                          title: Text(o.label),
                          trailing: Text(o.code, style: const TextStyle(fontWeight: FontWeight.w600)),
                          onTap: () {
                            Navigator.of(context).pop();
                            widget.onSelect(o.code);
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
