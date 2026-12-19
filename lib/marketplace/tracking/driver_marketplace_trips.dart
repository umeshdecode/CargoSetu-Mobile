import 'package:cargo_setu/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../services/marketplace_service.dart';
import '../widgets/bid_bar.dart' show SwipeToConfirm;
import 'trip_step_widgets.dart';
import 'trip_tracker.dart';
import 'trip_tracking_model.dart';

/// Driver app: marketplace trips assigned to me, the next step to mark, and location sharing.
class DriverMarketplaceTrips extends StatefulWidget {
  final MarketplaceService? service;
  final TripTracker? tracker;
  /// Current phone position for a step; tests pass their own.
  final Future<Position?> Function()? currentPosition;

  const DriverMarketplaceTrips({super.key, this.service, this.tracker, this.currentPosition});

  @override
  State<DriverMarketplaceTrips> createState() => _DriverMarketplaceTripsState();
}

class _DriverMarketplaceTripsState extends State<DriverMarketplaceTrips> {
  late final MarketplaceService _service = widget.service ?? MarketplaceService();
  late final TripTracker _tracker = widget.tracker ?? TripTracker.to;
  List<TripTrackingModel> _trips = const [];
  bool _loading = true;
  bool _saving = false;
  Worker? _stepWatch;

  @override
  void initState() {
    super.initState();
    _load();
    // The server moves steps by itself near the loading / unloading point: refresh when it does.
    _stepWatch = ever<int>(_tracker.serverStep, (_) => _load(quiet: true));
  }

  @override
  void dispose() {
    _stepWatch?.dispose();
    super.dispose();
  }

  Future<void> _load({bool quiet = false}) async {
    if (!quiet && mounted) setState(() => _loading = true);
    final trips = await _service.getDriverMarketplaceTrips();
    if (!mounted) return;
    setState(() {
      _trips = trips;
      _loading = false;
    });
    await _syncTracker();
  }

  /// Track the first trip that needs it; stop when none does.
  Future<void> _syncTracker() async {
    final trackable = _trips.where((t) => t.phoneShouldTrack && t.tripId != null).toList();
    if (trackable.isEmpty) {
      if (_tracker.isRunning) await _tracker.stop();
      return;
    }
    final id = trackable.first.tripId!;
    if (_tracker.tripId.value != id) await _tracker.start(id);
    if (mounted) setState(() {});
  }

  Future<void> _mark(TripTrackingModel trip) async {
    final next = trip.nextStepCode;
    if (trip.tripId == null || next == null) return;
    setState(() => _saving = true);
    Position? pos;
    try {
      pos = await (widget.currentPosition ??
              () => Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.high))
                  .timeout(const Duration(seconds: 8)))();
    } catch (_) {}
    final updated = await _service.markDriverStep(trip.tripId!, next, lat: pos?.latitude, lng: pos?.longitude);
    if (!mounted) return;
    setState(() => _saving = false);
    if (updated == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(_service.lastError ?? 'Could not update the trip. Please try again.'.tr),
        backgroundColor: const Color(0xFF991B1B),
      ));
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('Marked: @step'.trParams({'step': tripStepLabel(next)})),
      backgroundColor: const Color(0xFF065F46),
    ));
    await _load(quiet: true);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _trips.isEmpty) {
      return const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()));
    }
    if (_trips.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [for (final t in _trips) _tripCard(t)],
    );
  }

  Widget _tripCard(TripTrackingModel t) {
    final next = t.nextStepCode;
    return Container(
      key: ValueKey('driver-mkt-trip-${t.tripId}'),
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.storefront_outlined, size: 18, color: AppColors.primaryBlue),
              const SizedBox(width: 6),
              Expanded(
                child: Text('Marketplace order'.tr,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.primaryBlue)),
              ),
              if (t.vehicleNumber != null)
                Text(t.vehicleNumber!, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
            ],
          ),
          const SizedBox(height: 8),
          Text('${t.startCity ?? ''}  →  ${t.endCity ?? ''}',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
          if ((t.step <= 2 ? t.startAddress : t.endAddress)?.isNotEmpty ?? false)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                (t.step <= 2 ? t.startAddress : t.endAddress)!,
                style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
              ),
            ),
          const SizedBox(height: 12),
          _trackingBanner(t),
          const SizedBox(height: 14),
          TripStepTimeline(trip: t),
          if (next != null && t.exception != 'CANCELLED') ...[
            const SizedBox(height: 16),
            SwipeToConfirm(
              key: ValueKey('driver-step-${t.tripId}'),
              label: driverStepAction(next),
              color: next == 'DELIVERED' ? const Color(0xFF16A34A) : AppColors.primaryBlue,
              busy: _saving,
              onConfirmed: () => _mark(t),
            ),
          ],
        ],
      ),
    );
  }

  Widget _trackingBanner(TripTrackingModel t) {
    return Obx(() {
      final running = _tracker.tripId.value == t.tripId;
      final problem = _tracker.problem.value;
      final last = _tracker.lastSentAt.value;
      if (!t.phoneShouldTrack) return const SizedBox.shrink();
      final ok = running && problem == null;
      return Container(
        key: const ValueKey('tracking-banner'),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: ok ? const Color(0xFFF0FDF4) : const Color(0xFFFFFBEB),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: ok ? const Color(0xFFBBF7D0) : const Color(0xFFFDE68A)),
        ),
        child: Row(
          children: [
            Icon(ok ? Icons.my_location : Icons.location_disabled,
                size: 20, color: ok ? const Color(0xFF15803D) : const Color(0xFFB45309)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                ok
                    ? (last == null
                        ? 'Sharing truck location with the order'.tr
                        : 'Sharing truck location · last sent @time'.trParams({'time': DateFormat('h:mm a').format(last)}))
                    : (problem ?? 'Location sharing is off'.tr),
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600,
                    color: ok ? const Color(0xFF166534) : const Color(0xFF92400E)),
              ),
            ),
            if (!ok)
              TextButton(
                key: const ValueKey('tracking-turn-on'),
                onPressed: () async {
                  if (t.tripId != null) await _tracker.start(t.tripId!);
                },
                child: Text('Turn on'.tr),
              ),
          ],
        ),
      );
    });
  }
}
