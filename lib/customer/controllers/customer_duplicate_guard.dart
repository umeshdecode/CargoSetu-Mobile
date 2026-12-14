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
    AppSnackbar.warning('GSTIN already used by @nameOf'.trParams({'nameOf': '${DuplicateCheck.nameOf(check.gstinMatches.first)}'}));
    return false;
  }
  if (check.mobileMatches.isEmpty) return true;
  final names = check.mobileMatches.map(DuplicateCheck.nameOf).join('\n');
  final proceed = await Get.dialog<bool>(
    AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text('Mobile number already used'.tr),
      content: Text('This number belongs to:\n@names\n\nFamilies and brokers often share a phone. Save anyway?'.trParams({'names': '$names'})),
      actions: [
        TextButton(onPressed: () => Get.back(result: false), child: Text('Go back'.tr)),
        ElevatedButton(onPressed: () => Get.back(result: true), child: Text('Save anyway'.tr)),
      ],
    ),
  );
  return proceed == true;
}
