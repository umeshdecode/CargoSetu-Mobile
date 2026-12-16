import 'package:cargo_setu/routes/app_routes.dart';
import 'package:cargo_setu/services/session_service.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'staff_form_screen.dart';
import 'staff_list_body.dart';
import '../controllers/staff_controller.dart';

class StaffListScreen extends StatelessWidget {
  const StaffListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = Get.find<SessionService>();
    final canCreate = session.hasPermission('STAFF', 'CREATE');

    return Scaffold(
      backgroundColor: AppColors.bgLight,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () => Get.back(),
        ),
        title: Text(
          'Staff Management'.tr,
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
        ),
        actions: [
          if (session.hasPermission('ROLE', 'READ'))
            IconButton(
              icon: const Icon(Icons.admin_panel_settings_outlined, color: AppColors.primaryBlue),
              tooltip: 'Roles and permissions'.tr,
              onPressed: () => Get.toNamed(AppRoutes.roles),
            ),
          IconButton(
            icon: const Icon(Icons.refresh, color: AppColors.primaryBlue),
            tooltip: 'Refresh'.tr,
            onPressed: () => Get.find<StaffController>().loadStaff(),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: const StaffListBody(),
      floatingActionButton: canCreate
          ? FloatingActionButton.extended(
              onPressed: () => Get.to(() => const StaffFormScreen()),
              backgroundColor: AppColors.primaryBlue,
              icon: const Icon(Icons.person_add_alt_1_outlined, color: Colors.white),
              label: Text(
                'Add Staff'.tr,
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
            )
          : null,
    );
  }
}
