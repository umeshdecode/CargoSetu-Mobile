import 'package:cargo_setu/auth/add_mobile_screen.dart';
import 'package:cargo_setu/profile/model/staff_model.dart';
import 'package:cargo_setu/profile/profile_controller.dart';
import 'package:cargo_setu/widgets/app_dialog.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Shown when the backend flagged this user's mobile number: another account
/// kept it when duplicate numbers were cleaned up, so a new one is needed.
const String mobileNeedsUpdateMessage =
    'Your mobile number is also registered with another account. '
    'Please enter a new mobile number for your login.';

/// Opens the add-mobile screen (new number proved by OTP) and refreshes the profile.
Future<void> openEditProfileForMobile(StaffModel staff) async {
  final result = await Get.to(() => const AddMobileScreen(
        afterSignIn: false,
        message: mobileNeedsUpdateMessage,
      ));
  if (result == true && Get.isRegistered<ProfileController>()) {
    await Get.find<ProfileController>().fetchMyProfile(showLoader: false);
  }
}

/// Banner for the profile screen.
class MobileNeedsUpdateBanner extends StatelessWidget {
  final StaffModel staff;

  const MobileNeedsUpdateBanner({super.key, required this.staff});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.orange.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.orange.shade300),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.phone_disabled_outlined, color: Colors.orange.shade800),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(mobileNeedsUpdateMessage),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () => openEditProfileForMobile(staff),
                  child: Text('Update mobile number'.tr),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Asks once per app start, after the dashboard opens, when the number is flagged.
class MobileNeedsUpdatePrompt {
  static bool _shown = false;

  static Future<void> checkAfterLogin(BuildContext context) async {
    if (_shown) return;
    final ctrl = Get.isRegistered<ProfileController>()
        ? Get.find<ProfileController>()
        : Get.put(ProfileController());
    if (ctrl.profile.value == null) {
      await ctrl.fetchMyProfile(showLoader: false);
    }
    final staff = ctrl.profile.value;
    if (staff == null || !staff.mobileNeedsUpdate || !context.mounted) return;
    _shown = true;
    final update = await AppDialog.showConfirm(
      context,
      title: 'Update your mobile number'.tr,
      message: mobileNeedsUpdateMessage,
      positiveBtnText: 'Update now'.tr,
      negativeBtnText: 'Later'.tr,
    );
    if (update == true) await openEditProfileForMobile(staff);
  }
}
