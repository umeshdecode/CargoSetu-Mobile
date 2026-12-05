import 'dart:io';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:image_picker/image_picker.dart';
import '../../util/url_const.dart';
import '../controllers/trip_controller.dart';
import '../models/trip_model.dart';

class TripDetailScreen extends StatefulWidget {
  final int tripId;
  const TripDetailScreen({super.key, required this.tripId});

  @override
  State<TripDetailScreen> createState() => _TripDetailScreenState();
}

class _TripDetailScreenState extends State<TripDetailScreen> {
  late final TripController controller;
  MapLibreMapController? _mapController;
  Circle? _vehicleMarker;

  /// Pushes the latest vehicle position (read fresh from [controller]) onto
  /// the native map via the controller, instead of rebuilding the map widget.
  Future<void> _syncVehicleMarker() async {
    final mapController = _mapController;
    final lat = controller.currentLat.value;
    final lng = controller.currentLng.value;
    if (mapController == null || lat == null || lng == null) return;

    final position = LatLng(lat, lng);
    if (_vehicleMarker == null) {
      _vehicleMarker = await mapController.addCircle(CircleOptions(
        geometry: position,
        circleRadius: 8.0,
        circleColor: '#1E88E5',
        circleStrokeColor: '#FFFFFF',
        circleStrokeWidth: 2.0,
      ));
    } else {
      await mapController.updateCircle(_vehicleMarker!, CircleOptions(geometry: position));
    }
    await mapController.animateCamera(CameraUpdate.newLatLng(position));
  }

  @override
  void initState() {
    super.initState();
    if (Get.isRegistered<TripController>(tag: 'trip-${widget.tripId}')) {
      Get.delete<TripController>(tag: 'trip-${widget.tripId}', force: true);
    }
    controller = Get.put(TripController(widget.tripId), tag: 'trip-${widget.tripId}');
  }

  @override
  void dispose() {
    Get.delete<TripController>(tag: 'trip-${widget.tripId}', force: true);
    super.dispose();
  }

  Future<void> _capturePod() async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1600,
        imageQuality: 85,
      );
      if (picked == null) return;
      await controller.uploadProofOfDelivery(File(picked.path));
    } catch (_) {}
  }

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
        title: Obx(() => Text(
              controller.trip.value?.tripNumber ?? 'Trip #${widget.tripId}',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            )),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: AppColors.primaryBlue),
            tooltip: 'Refresh',
            onPressed: () => controller.loadTrip(),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Obx(() {
        if (controller.isLoading.value && controller.trip.value == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (controller.error.value.isNotEmpty && controller.trip.value == null) {
          return Center(child: Text(controller.error.value, style: const TextStyle(color: AppColors.error)));
        }

        final trip = controller.trip.value;
        if (trip == null) {
          return const Center(child: Text('Trip not found.'));
        }

        final isInTransit = trip.status == TripStatus.inTransit;
        final isCompleted = trip.status == TripStatus.completed;
        final nextStatus = TripStatus.nextOf(trip.status);
        final canAdvance = nextStatus != trip.status;

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.bgCard,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Current status', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                        const SizedBox(height: 4),
                        Text(
                          trip.status.replaceAll('_', ' '),
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                        ),
                      ],
                    ),
                    if (trip.vehicleId != null)
                      Text('Vehicle #${trip.vehicleId}', style: const TextStyle(color: AppColors.textSecondary)),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              if (isInTransit) ...[
                SizedBox(
                  height: 260,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Obx(() {
                      final lat = controller.currentLat.value;
                      final lng = controller.currentLng.value;
                      if (lat == null || lng == null) {
                        return Container(
                          color: AppColors.bgCard,
                          alignment: Alignment.center,
                          child: const Text('Waiting for location...', style: TextStyle(color: AppColors.textSecondary)),
                        );
                      }
                      final position = LatLng(lat, lng);
                      // Keep the already-mounted map widget's native view/controller
                      // alive across rebuilds; push the new position through the
                      // controller instead of recreating the map.
                      _syncVehicleMarker();
                      return MapLibreMap(
                        styleString: Urls.mapTilerStyleUrl(),
                        initialCameraPosition: CameraPosition(target: position, zoom: 15),
                        onMapCreated: (mapController) => _mapController = mapController,
                        onStyleLoadedCallback: _syncVehicleMarker,
                        myLocationEnabled: false,
                      );
                    }),
                  ),
                ),
                const SizedBox(height: 16),
              ],

              if (isCompleted) ...[
                OutlinedButton.icon(
                  onPressed: controller.isUploadingDocument.value ? null : _capturePod,
                  icon: const Icon(Icons.camera_alt_outlined),
                  label: Text(controller.isUploadingDocument.value ? 'Uploading...' : 'Capture proof of delivery'),
                ),
                const SizedBox(height: 16),
              ],

              if (canAdvance)
                SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    onPressed: controller.isAdvancing.value ? null : controller.advanceStatus,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryBlue,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    child: controller.isAdvancing.value
                        ? const SizedBox(
                            height: 22,
                            width: 22,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : Text(
                            TripStatus.label(nextStatus),
                            style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.white),
                          ),
                  ),
                ),
            ],
          ),
        );
      }),
    );
  }
}
