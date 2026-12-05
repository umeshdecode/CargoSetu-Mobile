import 'package:cargo_setu/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'driver_form_screen.dart';
import 'drivers_list_body.dart';
import '../controllers/driver_controller.dart';

class DriversListScreen extends StatelessWidget {
  const DriversListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () => Get.back(),
        ),
        title: const Text(
          'Fleet Drivers',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: AppColors.primaryBlue),
            tooltip: 'Refresh',
            onPressed: () => Get.find<DriverController>().loadDrivers(),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: const DriversListBody(),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Get.to(() => const DriverFormScreen()),
        backgroundColor: const Color(0xFFF97316),
        icon: const Icon(Icons.person_add_outlined, color: Colors.white),
        label: const Text(
          'Add Driver',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}
