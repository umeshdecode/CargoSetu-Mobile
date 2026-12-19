import 'package:cargo_setu/theme/app_colors.dart';
import 'package:flutter/material.dart';
import '../models/trip_model.dart';
import '../services/trip_service.dart';
import 'trip_detail_screen.dart';
import 'package:get/get.dart' show Trans;

/// Minimal "My Trips" list so staff can reach a trip's live-tracking screen.
/// Plain StatefulWidget (no GetX) — this is a simple read-only list, matching
/// the marketplace module's TripTrackingScreen rather than the GetX-controller
/// pattern used by the heavier vehicle/driver management screens.
class TripListScreen extends StatefulWidget {
  const TripListScreen({super.key});

  @override
  State<TripListScreen> createState() => _TripListScreenState();
}

class _TripListScreenState extends State<TripListScreen> {
  final _service = TripService();
  bool _isLoading = true;
  String? _error;
  List<TripModel> _trips = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final trips = await _service.getTrips();
      if (!mounted) return;
      setState(() => _trips = trips);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Unable to load trips.'.tr);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: Text(
          'Trips'.tr,
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
        ),
        actions: [
          IconButton(icon: const Icon(Icons.refresh, color: AppColors.primaryBlue), onPressed: _load),
          const SizedBox(width: 4),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!, style: const TextStyle(color: AppColors.error)))
              : _trips.isEmpty
                  ? Center(child: Text('No trips found.'.tr, style: TextStyle(color: AppColors.textSecondary)))
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: _trips.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final trip = _trips[index];
                          return Container(
                            decoration: BoxDecoration(
                              color: AppColors.bgCard,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: ListTile(
                              title: Text(
                                trip.tripNumber ?? 'Trip'.tr,
                                style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                              ),
                              subtitle: Text(trip.status.replaceAll('_', ' ')),
                              trailing: const Icon(Icons.chevron_right, color: AppColors.textHint),
                              onTap: () {
                                if (trip.tripId == null) return;
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(builder: (_) => TripDetailScreen(tripId: trip.tripId!)),
                                );
                              },
                            ),
                          );
                        },
                      ),
                    ),
    );
  }
}
