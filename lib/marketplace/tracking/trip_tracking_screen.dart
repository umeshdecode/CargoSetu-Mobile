import 'dart:async';

import 'package:cargo_setu/services/location_service.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/marketplace_trip_model.dart';
import '../services/marketplace_service.dart';
import 'trip_step_widgets.dart';
import 'trip_tracking_model.dart';

/// Order tracking for the shipper and the transporter: where the truck is (from the driver's
/// phone), the six trip steps with times, and who to call.
class TripTrackingScreen extends StatefulWidget {
  final int bookingId;
  final MarketplaceService? service;
  /// Off in widget tests, where the Google map can't draw.
  final bool showMap;
  final Duration refreshEvery;
  /// Turns a point into a place name; tests pass their own.
  final Future<String?> Function(double lat, double lng)? addressOf;

  const TripTrackingScreen({
    super.key,
    required this.bookingId,
    this.service,
    this.showMap = true,
    this.refreshEvery = const Duration(seconds: 30),
    this.addressOf,
  });

  @override
  State<TripTrackingScreen> createState() => _TripTrackingScreenState();
}

class _TripTrackingScreenState extends State<TripTrackingScreen> {
  late final MarketplaceService _service = widget.service ?? MarketplaceService();
  TripTrackingModel? _trip;
  bool _loading = true;
  bool _saving = false;
  String? _address;
  String? _error;
  Timer? _timer;
  GoogleMapController? _map;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(widget.refreshEvery, (_) => _load(quiet: true));
  }

  @override
  void dispose() {
    _timer?.cancel();
    _map?.dispose();
    super.dispose();
  }

  Future<void> _load({bool quiet = false}) async {
    if (!quiet) setState(() => _loading = true);
    final t = await _service.getTracking(widget.bookingId);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (t != null) {
        _trip = t;
        _error = null;
      } else if (_trip == null) {
        _error = _service.lastError ?? 'The trip starts once a truck and driver are assigned.'.tr;
      }
    });
    if (t != null && t.hasLocation) {
      final a = await (widget.addressOf ?? LocationService.reverseAddress)(t.lat!, t.lng!);
      if (mounted && a != null) setState(() => _address = a);
      _map?.animateCamera(CameraUpdate.newLatLng(LatLng(t.lat!, t.lng!)));
    }
  }

  Future<void> _markNext() async {
    final t = _trip;
    final next = t?.nextStepCode;
    if (t?.tripId == null || next == null) return;
    setState(() => _saving = true);
    final ok = await _service.addTripEvent(
      t!.tripId!,
      TripEventModel(eventType: next == 'REACHED_UNLOADING' ? 'REACHED_DESTINATION' : next),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(_service.lastError ?? 'Could not update the trip. Please try again.'.tr),
        backgroundColor: const Color(0xFF991B1B),
      ));
    }
    await _load(quiet: true);
  }

  Future<void> _call(String phone) async {
    final uri = Uri.parse('tel:${phone.replaceAll(RegExp(r'[^0-9+]'), '')}');
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }

  @override
  Widget build(BuildContext context) {
    final t = _trip;
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(t?.vehicleNumber ?? 'Track order'.tr,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
            if (t?.bookingNumber != null)
              Text(t!.bookingNumber!, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh'.tr,
            icon: const Icon(Icons.refresh),
            onPressed: _loading ? null : () => _load(),
          ),
        ],
      ),
      body: _loading && t == null
          ? const Center(child: CircularProgressIndicator())
          : t == null
              ? _empty()
              : RefreshIndicator(
                  onRefresh: () => _load(quiet: true),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                    children: [
                      _mapCard(t),
                      const SizedBox(height: 12),
                      _card(
                        title: 'Trip status'.tr,
                        trailing: t.exception != null
                            ? _pill(tripExceptionLabel(t.exception!), const Color(0xFFB45309), const Color(0xFFFEF3C7))
                            : null,
                        child: TripStepTimeline(trip: t),
                      ),
                      const SizedBox(height: 12),
                      _peopleCard(t),
                      if (t.transporterView && t.nextStepCode != null && t.exception != 'CANCELLED') ...[
                        const SizedBox(height: 16),
                        SizedBox(
                          height: 50,
                          child: FilledButton.icon(
                            key: const ValueKey('mark-next-step'),
                            onPressed: _saving ? null : _markNext,
                            icon: _saving
                                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                : const Icon(Icons.check_circle_outline),
                            label: Text('Mark: @step'.trParams({'step': tripStepLabel(t.nextStepCode!)})),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'The driver can also mark steps from the driver app. Near the loading and unloading points the step moves on by itself.'.tr,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                      ],
                    ],
                  ),
                ),
    );
  }

  Widget _empty() => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.local_shipping_outlined, size: 56, color: AppColors.textHint),
              const SizedBox(height: 12),
              Text(_error ?? '', textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textSecondary)),
              const SizedBox(height: 12),
              OutlinedButton(onPressed: () => _load(), child: Text('Try Again'.tr)),
            ],
          ),
        ),
      );

  Widget _mapCard(TripTrackingModel t) {
    final hasPoint = t.locationShared && t.hasLocation;
    Widget map;
    if (!t.locationShared) {
      map = _mapNote(Icons.lock_clock_outlined, 'Live tracking starts once loading is complete.'.tr);
    } else if (!t.hasLocation) {
      map = _mapNote(Icons.satellite_alt_outlined, "Waiting for the driver's phone to send its location.".tr);
    } else if (!widget.showMap) {
      map = Container(
        key: const ValueKey('map-placeholder'),
        color: const Color(0xFFE2E8F0),
        alignment: Alignment.center,
        child: const Icon(Icons.local_shipping, size: 40, color: AppColors.primaryBlue),
      );
    } else {
      final truck = LatLng(t.lat!, t.lng!);
      map = GoogleMap(
        initialCameraPosition: CameraPosition(target: truck, zoom: 11),
        onMapCreated: (c) => _map = c,
        markers: {
          Marker(
            markerId: const MarkerId('truck'),
            position: truck,
            icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
            infoWindow: InfoWindow(title: t.vehicleNumber ?? 'Truck'.tr),
          ),
          if (t.startLat != null && t.startLng != null)
            Marker(
              markerId: const MarkerId('start'),
              position: LatLng(t.startLat!, t.startLng!),
              icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
              infoWindow: InfoWindow(title: t.startCity ?? 'Loading'.tr),
            ),
          if (t.endLat != null && t.endLng != null)
            Marker(
              markerId: const MarkerId('end'),
              position: LatLng(t.endLat!, t.endLng!),
              infoWindow: InfoWindow(title: t.endCity ?? 'Unloading'.tr),
            ),
        },
        polylines: {
          if (t.endLat != null && t.endLng != null)
            Polyline(
              polylineId: const PolylineId('route'),
              points: [
                if (t.startLat != null && t.startLng != null) LatLng(t.startLat!, t.startLng!),
                truck,
                LatLng(t.endLat!, t.endLng!),
              ],
              color: AppColors.primaryBlue,
              width: 4,
              patterns: [PatternItem.dash(20), PatternItem.gap(10)],
            ),
        },
        myLocationButtonEnabled: false,
        zoomControlsEnabled: false,
        mapToolbarEnabled: false,
      );
    }
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: 220, child: map),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('${t.startCity ?? ''}  →  ${t.endCity ?? ''}',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
                  ],
                ),
                if (hasPoint) ...[
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.place, size: 18, color: AppColors.primaryBlue),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _address ?? '${t.lat!.toStringAsFixed(4)}, ${t.lng!.toStringAsFixed(4)}',
                              key: const ValueKey('truck-address'),
                              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                            ),
                            Text(
                              _ago(t.minutesSinceLocation),
                              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
                if (t.locationStale) ...[
                  const SizedBox(height: 10),
                  Container(
                    key: const ValueKey('stale-warning'),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFFBEB),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFFDE68A)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.warning_amber_rounded, color: Color(0xFFB45309), size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            "Location has not updated for a while. The driver's phone may be off or without network.".tr,
                            style: const TextStyle(fontSize: 12.5, color: Color(0xFF92400E)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _ago(int? minutes) {
    if (minutes == null) return '';
    if (minutes < 1) return 'Updated just now'.tr;
    if (minutes < 60) return 'Updated @n min ago'.trParams({'n': '$minutes'});
    return 'Updated @n h ago'.trParams({'n': '${minutes ~/ 60}'});
  }

  Widget _mapNote(IconData icon, String text) => Container(
        color: const Color(0xFFF1F5F9),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 36, color: AppColors.textHint),
            const SizedBox(height: 8),
            Text(text, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
          ],
        ),
      );

  Widget _peopleCard(TripTrackingModel t) {
    return _card(
      title: 'Truck and driver'.tr,
      child: Row(
        children: [
          const CircleAvatar(
            radius: 22,
            backgroundColor: AppColors.primaryBlueLight,
            child: Icon(Icons.person, color: AppColors.primaryBlue),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t.driverName ?? 'Driver'.tr,
                    style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                if (t.vehicleNumber != null)
                  Text(t.vehicleNumber!, style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
              ],
            ),
          ),
          if (t.driverPhone != null)
            FilledButton.icon(
              key: const ValueKey('call-driver'),
              onPressed: () => _call(t.driverPhone!),
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF16A34A)),
              icon: const Icon(Icons.call, size: 18),
              label: Text('Call driver'.tr),
            ),
        ],
      ),
    );
  }

  Widget _pill(String text, Color fg, Color bg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
        child: Text(text, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: fg)),
      );

  Widget _card({required String title, required Widget child, Widget? trailing}) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(
                child: Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
              ),
              if (trailing != null) trailing,
            ]),
            const SizedBox(height: 14),
            child,
          ],
        ),
      );
}
