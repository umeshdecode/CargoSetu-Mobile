import 'dart:io';
import 'package:cargo_setu/services/session_service.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:cargo_setu/marketplace/tracking/driver_marketplace_trips.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:image_picker/image_picker.dart';
import '../controllers/driver_self_controller.dart';
import '../models/driver_self_models.dart';

/// Home screen for a driver's own minimal self-service login — their profile,
/// assigned vehicle, and current trip only. Never shows the staff dashboard's
/// company-wide data.
class DriverHomeScreen extends StatefulWidget {
  const DriverHomeScreen({super.key});

  @override
  State<DriverHomeScreen> createState() => _DriverHomeScreenState();
}

class _DriverHomeScreenState extends State<DriverHomeScreen> {
  late final DriverSelfController controller;

  @override
  void initState() {
    super.initState();
    if (Get.isRegistered<DriverSelfController>()) {
      Get.delete<DriverSelfController>(force: true);
    }
    controller = Get.put(DriverSelfController());
  }

  @override
  void dispose() {
    Get.delete<DriverSelfController>(force: true);
    super.dispose();
  }

  Future<void> _capturePod(DriverSelfTrip trip) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: ImageSource.camera, maxWidth: 1600, imageQuality: 85);
      if (picked == null) return;
      await controller.uploadProofOfDelivery(trip, File(picked.path));
    } catch (_) {}
  }

  void _logout() {
    Get.find<SessionService>().clearSession();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: Text('My Trip'.tr, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
        actions: [
          IconButton(icon: const Icon(Icons.refresh, color: AppColors.primaryBlue), onPressed: controller.loadAll),
          IconButton(icon: const Icon(Icons.logout, color: AppColors.textSecondary), onPressed: _logout),
          const SizedBox(width: 4),
        ],
      ),
      body: Obx(() {
        if (controller.isLoading.value && controller.profile.value == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (controller.error.value.isNotEmpty && controller.profile.value == null) {
          return Center(child: Text(controller.error.value, style: const TextStyle(color: AppColors.error)));
        }

        final profile = controller.profile.value;
        final vehicle = controller.vehicle.value;
        final trip = controller.activeTrip;

        return RefreshIndicator(
          onRefresh: controller.loadAll,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Marketplace orders: steps + truck location from this phone.
              const DriverMarketplaceTrips(),
              _card(
                title: 'My profile'.tr,
                children: [
                  _row('Name'.tr, profile?.name ?? '-'),
                  _row('Phone'.tr, profile?.phoneNumber ?? '-'),
                  _row('License'.tr, profile?.licenseNumber ?? '-'),
                  _row('Company'.tr, profile?.companyName ?? '-'),
                ],
              ),
              const SizedBox(height: 12),
              _card(
                title: 'Assigned vehicle'.tr,
                children: vehicle == null
                    ? [Text('No vehicle currently assigned.'.tr, style: TextStyle(color: AppColors.textSecondary))]
                    : [
                        _row('Registration'.tr, vehicle.registrationNumber ?? '-'),
                        _row('Type'.tr, '${vehicle.manufacturer ?? ''} ${vehicle.model ?? ''}'.trim()),
                        _row('Capacity'.tr, vehicle.capacityKg != null ? '${vehicle.capacityKg} Kg' : '-'),
                        _row('Status'.tr, vehicle.status ?? '-'),
                      ],
              ),
              const SizedBox(height: 12),
              _card(
                title: 'Current trip'.tr,
                children: trip == null
                    ? [Text('No active trip right now.'.tr, style: TextStyle(color: AppColors.textSecondary))]
                    : [
                        _row('Trip'.tr, trip.tripNumber ?? 'Trip #@tripId'.trParams({'tripId': '${trip.tripId}'})),
                        _row('Status'.tr, trip.status.replaceAll('_', ' ')),
                        _row('From'.tr, '${trip.fromCity ?? ''}${trip.fromAddress != null ? ' — ${trip.fromAddress}' : ''}'),
                        _row('To'.tr, '${trip.toCity ?? ''}${trip.toAddress != null ? ' — ${trip.toAddress}' : ''}'),
                        if (trip.customerName != null) _row('Customer'.tr, trip.customerName!),
                      ],
              ),

              if (trip != null && trip.status == DriverTripStatus.inTransit) ...[
                const SizedBox(height: 12),
                SizedBox(
                  height: 220,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Obx(() {
                      final lat = controller.currentLat.value;
                      final lng = controller.currentLng.value;
                      if (lat == null || lng == null) {
                        return Container(
                          color: AppColors.bgCard,
                          alignment: Alignment.center,
                          child: Text('Waiting for location...'.tr, style: TextStyle(color: AppColors.textSecondary)),
                        );
                      }
                      final position = LatLng(lat, lng);
                      return GoogleMap(
                        initialCameraPosition: CameraPosition(target: position, zoom: 15),
                        markers: {Marker(markerId: const MarkerId('me'), position: position)},
                        myLocationButtonEnabled: false,
                        zoomControlsEnabled: false,
                      );
                    }),
                  ),
                ),
              ],

              if (trip != null && trip.status == DriverTripStatus.completed) ...[
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: controller.isUploadingPod.value ? null : () => _capturePod(trip),
                  icon: const Icon(Icons.camera_alt_outlined),
                  label: Text(controller.isUploadingPod.value ? 'Uploading...'.tr : 'Capture proof of delivery'.tr),
                ),
              ],

              if (trip != null && DriverTripStatus.nextOf(trip.status) != null) ...[
                const SizedBox(height: 16),
                SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    onPressed: controller.isAdvancing.value ? null : () => controller.advanceTrip(trip),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryBlue,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    child: controller.isAdvancing.value
                        ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : Text(
                            DriverTripStatus.label(DriverTripStatus.nextOf(trip.status)!),
                            style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.white),
                          ),
                  ),
                ),
              ],
            ],
          ),
        );
      }),
    );
  }

  Widget _card({required String title, required List<Widget> children}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 90, child: Text(label, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary))),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 13, color: AppColors.textPrimary))),
        ],
      ),
    );
  }
}
