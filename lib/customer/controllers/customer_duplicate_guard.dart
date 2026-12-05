import 'package:cargo_setu/customer/services/customer_service.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Checks for customers with the same GSTIN (blocks) or mobile (asks to continue).
/// Returns true when saving may go ahead.
Future<bool> confirmNoDuplicateCustomer(
  CustomerService service, {
  String? mobileCode,
  String? mobile,
  String? gstin,
  int? excludeCustomerId,
}) async {
  final check = await service.checkDuplicate(
      mobileCode: mobileCode, mobile: mobile, gstin: gstin, excludeCustomerId: excludeCustomerId);
  if (check.blocked && check.gstinMatches.isNotEmpty) {
    AppSnackbar.warning('GSTIN already used by ${DuplicateCheck.nameOf(check.gstinMatches.first)}');
    return false;
  }
  if (check.mobileMatches.isEmpty) return true;
  final names = check.mobileMatches.map(DuplicateCheck.nameOf).join('\n');
  final proceed = await Get.dialog<bool>(
    AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Text('Mobile number already used'),
      content: Text('This number belongs to:\n$names\n\nFamilies and brokers often share a phone. Save anyway?'),
      actions: [
        TextButton(onPressed: () => Get.back(result: false), child: const Text('Go back')),
        ElevatedButton(onPressed: () => Get.back(result: true), child: const Text('Save anyway')),
      ],
    ),
  );
  return proceed == true;
}
