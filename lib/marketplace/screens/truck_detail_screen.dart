import 'package:cargo_setu/services/location_service.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/util/close_screen.dart';
import 'package:cargo_setu/widgets/app_dropdown.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'marketplace_chat_screen.dart';
import 'create_truck_post_screen.dart';
import 'my_bookings_screen.dart';
import '../models/truck_post_model.dart';
import '../models/marketplace_booking_model.dart';
import '../models/marketplace_enums.dart';
import '../services/marketplace_service.dart';

/// Detailed view for an available truck post.
/// Displays vehicle capacity, driver contact, route distance, and booking request flow
/// without revealing internal entity IDs.
class TruckDetailScreen extends StatefulWidget {
  final TruckPostModel truck;
  final MarketplaceService? service;

  const TruckDetailScreen({super.key, required this.truck, this.service});

  @override
  State<TruckDetailScreen> createState() => _TruckDetailScreenState();
}

class _TruckDetailScreenState extends State<TruckDetailScreen> {
  bool _requestSent = false;

  TruckPostModel get truck => widget.truck;
  MarketplaceService? get service => widget.service;

  @override
  Widget build(BuildContext context) {
    final routeDistKm =
        truck.routeDistanceKm ??
        LocationService.estimateCityDistanceKm(
          originLat: truck.currentLat,
          originLng: truck.currentLng,
          originCity: truck.currentCity,
          destLat: truck.routeToLat,
          destLng: truck.routeToLng,
          destCity: truck.routeTo,
        );

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF0F172A)),
          onPressed: () => Get.back(),
        ),
        title: Text(
          truck.listingNumber ?? 'Truck Availability'.tr,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: Color(0xFF0F172A),
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: const Color(0xFFE2E8F0), height: 1),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_requestSent) ...[
              Container(
                padding: const EdgeInsets.all(14),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFBEB),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFFDE68A)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.hourglass_top_rounded,
                          color: Color(0xFFD97706),
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Booking request sent. Waiting for transporter approval.'.tr,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF92400E),
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF3C7),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            BookingStatus.PENDING_APPROVAL.displayName,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFFB45309),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () =>
                            Get.to(() => const MyBookingsScreen(initialTab: 0)),
                        icon: const Icon(Icons.open_in_new, size: 15),
                        label: Text('View My Booking Requests'.tr),
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(0xFFB45309),
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // ─── Vehicle Header Card ───
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: const Color(0xFFECFDF5),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.local_shipping,
                      color: Color(0xFF059669),
                      size: 30,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          truck.vehicleNumber ??
                              (truck.truckType ?? 'Commercial Vehicle'.tr),
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          truck.companyName ?? 'Verified Fleet Operator'.tr,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF475569),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (truck.overallRating != null && truck.overallRating! > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.star,
                            size: 13,
                            color: Color(0xFFD97706),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            truck.overallRating!.toStringAsFixed(1),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFFB45309),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // ─── Location & Route ───
            _buildCard(
              title: 'Current Location & Route'.tr,
              icon: Icons.navigation_outlined,
              child: Column(
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on,
                        size: 16,
                        color: Color(0xFF10B981),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Current Stationed City'.tr,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: Color(0xFF64748B),
                              ),
                            ),
                            Text(
                              truck.currentState != null &&
                                      truck.currentState!.isNotEmpty
                                  ? '${truck.currentCity}, ${truck.currentState}'
                                  : truck.currentCity,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (truck.allIndia || (truck.routeTo != null && truck.routeTo!.isNotEmpty)) ...[
                    const SizedBox(height: 12),
                    const Divider(height: 1, color: Color(0xFFF1F5F9)),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Icon(
                          Icons.arrow_forward,
                          size: 16,
                          color: AppColors.primaryBlue,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Target Route / Heading To'.tr,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                              Text(
                                truck.allIndia
                                    ? 'All routes in India'.tr
                                    : truck.routeToState != null &&
                                            truck.routeToState!.isNotEmpty
                                        ? '${truck.routeTo!}, ${truck.routeToState}'
                                        : truck.routeTo!,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (routeDistKm != null && routeDistKm > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEFF6FF),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: const Color(0xFFBFDBFE),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.route_outlined,
                                  size: 14,
                                  color: AppColors.primaryBlue,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  LocationService.formatDistanceKm(routeDistKm),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.primaryBlue,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 16),

            // ─── Capacity Specifications ───
            _buildCard(
              title: 'Payload & Vehicle Specs'.tr,
              icon: Icons.tune,
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _infoPair(
                          'Available Capacity'.tr,
                          truck.availableCapacity != null
                              ? '${truck.availableCapacity} ${truck.capacityUnit.name}'
                              : 'Full Truckload',
                        ),
                      ),
                      Expanded(
                        child: _infoPair(
                          'Total Passing'.tr,
                          truck.passingCapacityTons != null
                              ? '${truck.passingCapacityTons} Tons'
                              : 'Standard',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _infoPair(
                          'Body Type'.tr,
                          truck.bodyType ?? 'Open Body'.tr,
                        ),
                      ),
                      Expanded(
                        child: _infoPair(
                          'Length'.tr,
                          truck.truckLengthFeet != null
                              ? '${truck.truckLengthFeet} Ft'
                              : 'Standard',
                        ),
                      ),
                    ],
                  ),
                  if ((truck.pricePerKm != null && truck.pricePerKm! > 0) ||
                      (truck.fixedFreight != null && truck.fixedFreight! > 0)) ...[
                    const SizedBox(height: 12),
                    const Divider(height: 1, color: Color(0xFFF1F5F9)),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        if (truck.pricePerKm != null && truck.pricePerKm! > 0)
                        Expanded(
                          child: _infoPair(
                            'Estimated Rate'.tr,
                            '₹${truck.pricePerKm!.toStringAsFixed(0)} / km',
                          ),
                        ),
                        if (truck.fixedFreight != null && truck.fixedFreight! > 0)
                          Expanded(
                            child: _infoPair(
                              truck.priceNegotiable ? 'Route Price (Negotiable)'.tr : 'Route Price (Fixed)'.tr,
                              '₹${NumberFormat.decimalPattern('en_IN').format(truck.fixedFreight!.round())}',
                            ),
                          ),
                        if (truck.minimumPrice != null)
                          Expanded(
                            child: _infoPair(
                              'Minimum Freight'.tr,
                              '₹${truck.minimumPrice!.toStringAsFixed(0)}',
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 16),

            // ─── Driver Contact Card ───
            if (truck.driverName != null && truck.driverName!.isNotEmpty)
              _buildCard(
                title: 'Assigned Driver'.tr,
                icon: Icons.person_outline,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          truck.driverName!,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        if (truck.driverPhone != null)
                          Text(
                            truck.driverPhone!,
                            style: const TextStyle(
                              fontSize: 13,
                              color: Color(0xFF64748B),
                            ),
                          ),
                      ],
                    ),
                    Row(
                      children: [
                        if (!truck.isOwn)
                        IconButton.filled(
                          onPressed: () => _startChat(context),
                          icon: const Icon(Icons.chat_bubble_outline, size: 18),
                          style: IconButton.styleFrom(
                            backgroundColor: const Color(0xFFF1F5F9),
                            foregroundColor: AppColors.primaryBlue,
                          ),
                          tooltip: 'Chat with Operator / Driver'.tr,
                        ),
                        if (truck.driverPhone != null &&
                            truck.driverPhone!.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          IconButton.filled(
                            onPressed: () => _makePhoneCall(truck.driverPhone),
                            icon: const Icon(Icons.call, size: 18),
                            style: IconButton.styleFrom(
                              backgroundColor: const Color(0xFF10B981),
                              foregroundColor: Colors.white,
                            ),
                            tooltip: 'Call Driver'.tr,
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),

            const SizedBox(height: 24),

            // ─── Request Capacity CTA ───
            if (truck.isOwn)
              Column(
                children: [
                  _buildOwnPostNotice(truck.createdAt),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final updated = await Get.to(() => CreateTruckPostScreen(existing: truck));
                        // Close the (now stale) detail view so the list refreshes.
                        if (updated == true) closeScreen(true);
                      },
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: Text('Edit Post'.tr, style: TextStyle(fontWeight: FontWeight.w700)),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primaryBlue,
                        side: const BorderSide(color: AppColors.primaryBlue),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                ],
              )
            else
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: () => _startChat(context),
                  icon: const Icon(Icons.chat_bubble_outline, size: 18),
                  label: Text('Chat'.tr),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primaryBlue,
                    side: const BorderSide(color: AppColors.primaryBlue),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: 50,
                    child: ElevatedButton.icon(
                      onPressed: _requestSent
                          ? null
                          : () => _showBookingDialog(context),
                      icon: Icon(
                        _requestSent
                            ? Icons.hourglass_top_rounded
                            : Icons.send_outlined,
                        size: 18,
                      ),
                      label: Text(
                        _requestSent
                            ? 'Request Sent (Pending Approval)'.tr
                            : 'Request Truck Capacity'.tr,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryBlue,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  void _showBookingDialog(BuildContext context) {
    final freightCtrl = TextEditingController(
      // Start from the truck's quoted route price, else its minimum freight.
      text: truck.fixedFreight != null && truck.fixedFreight! > 0
          ? truck.fixedFreight!.toStringAsFixed(0)
          : truck.minimumPrice != null && truck.minimumPrice! > 0
          ? truck.minimumPrice!.toStringAsFixed(0)
          : '',
    );
    final weightCtrl = TextEditingController(
      text: truck.availableCapacity != null && truck.availableCapacity! > 0
          ? truck.availableCapacity!.toString()
          : '',
    );
    final remarksCtrl = TextEditingController();
    final advancePct = ValueNotifier<int>(50);

    Get.defaultDialog(
      title: 'Request Truck Capacity'.tr,
      titleStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      // The form can be taller than the space left above the keyboard, so cap its
      // height to what is visible (title + buttons need ~170px) and let it scroll.
      content: Builder(
        builder: (dialogCtx) {
          final mq = MediaQuery.of(dialogCtx);
          final maxH = (mq.size.height - mq.viewInsets.bottom - mq.padding.vertical - 170)
              .clamp(120.0, mq.size.height * 0.6)
              .toDouble();
          return ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxH),
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'Send a booking request to @transporter. The booking will be confirmed only after the listing owner accepts.'.trParams({'transporter': '${truck.companyName ?? "the transporter"}'}),
              style: const TextStyle(fontSize: 12, color: Color(0xFF1E40AF)),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: freightCtrl,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: 'Proposed Freight Amount (₹)'.tr,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: weightCtrl,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: 'Requested Capacity (@name)'.trParams({'name': '${truck.capacityUnit.name}'}),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          ValueListenableBuilder<int>(
            valueListenable: advancePct,
            builder: (_, value, _) => AppDropdown<int>(
              label: 'Advance payment'.tr,
              icon: Icons.percent_rounded,
              value: value,
              items: [for (final p in const [0, 25, 50, 75, 100]) AppDropdownItem(value: p, label: '@p% advance'.trParams({'p': '$p'}))],
              onChanged: (p) {
                if (p != null) advancePct.value = p;
              },
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: remarksCtrl,
            maxLines: 2,
            maxLength: 500,
            decoration: InputDecoration(
              labelText: 'Notes / Pickup Instructions (Optional)'.tr,
              border: OutlineInputBorder(),
            ),
          ),
        ],
              ),
            ),
          );
        },
      ),
      textConfirm: 'Send Booking Request'.tr,
      textCancel: 'Cancel'.tr,
      confirmTextColor: Colors.white,
      buttonColor: AppColors.primaryBlue,
      onConfirm: () async {
        final amount = double.tryParse(freightCtrl.text.trim()) ?? 0.0;
        final capacity = double.tryParse(weightCtrl.text.trim()) ?? 0.0;
        if (amount <= 0) {
          Get.snackbar(
            'Invalid Freight'.tr,
            'Please enter a valid proposed freight amount.'.tr,
            snackPosition: SnackPosition.BOTTOM,
          );
          return;
        }
        final available = truck.availableCapacity;
        if (available != null && capacity > available) {
          Get.snackbar(
            'Too Much Capacity'.tr,
            'This truck has only @available @name available.'.trParams({'available': '$available', 'name': '${truck.capacityUnit.name}'}),
            snackPosition: SnackPosition.BOTTOM,
          );
          return;
        }

        Get.back();
        Get.dialog(
          const Center(child: CircularProgressIndicator()),
          barrierDismissible: false,
        );

        final svc = service ?? MarketplaceService();
        // The vehicle and driver belong to the transporter; the backend takes them from the truck post.
        final booking = MarketplaceBookingModel(
          listingId: truck.listingId,
          agreedFreight: amount,
          proposedFreight: amount,
          requestedCapacity: capacity > 0 ? capacity : truck.availableCapacity,
          capacityUnit: truck.capacityUnit,
          originCity: truck.currentCity,
          destinationCity: truck.routeTo,
          remarks: remarksCtrl.text.trim().isNotEmpty
              ? remarksCtrl.text.trim()
              : null,
          paymentTerms: PaymentTermType.ADVANCE_PERCENT,
          advancePercentage: advancePct.value,
          bookingStatus: BookingStatus.PENDING_APPROVAL,
        );

        final success = await svc.createBooking(booking);
        if (Get.isDialogOpen ?? false) {
          Get.back();
        }

        if (success) {
          if (mounted) {
            setState(() => _requestSent = true);
          }
          Get.snackbar(
            'Booking Request Sent'.tr,
            'Booking request sent. Waiting for transporter approval.'.tr,
            snackPosition: SnackPosition.TOP,
            backgroundColor: const Color(0xFFFFFBEB),
            colorText: const Color(0xFF92400E),
          );
        } else {
          Get.snackbar(
            'Booking Request Not Sent'.tr,
            svc.lastError ?? 'Could not send the booking request. Please try again.'.tr,
            snackPosition: SnackPosition.TOP,
            backgroundColor: const Color(0xFFFEF2F2),
            colorText: const Color(0xFFDC2626),
          );
        }
      },
    );
  }

  /// Shown instead of the bid/request/chat actions on my own company's post.
  Widget _buildOwnPostNotice(String? createdAt) {
    String when = '';
    if (createdAt != null) {
      try {
        when = ' on ${DateFormat('dd MMM yyyy, h:mm a').format(DateTime.parse(createdAt).toLocal())}';
      } catch (_) {}
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: Row(
        children: [
          const Icon(Icons.storefront_outlined, color: Color(0xFF92400E)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'This is your company\'s post@when. Bids and requests from others appear under My Activity.'.trParams({'when': '$when'}),
              style: const TextStyle(fontSize: 13, color: Color(0xFF92400E), fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCard({
    required String title,
    required IconData icon,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: AppColors.primaryBlue),
              const SizedBox(width: 6),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF0F172A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }

  Widget _infoPair(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: Color(0xFF1E293B),
          ),
        ),
      ],
    );
  }

  void _showChatErrorWithRetry(BuildContext context, String message) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: const Color(0xFF991B1B),
          action: SnackBarAction(
            label: 'Retry'.tr,
            textColor: Colors.white,
            onPressed: () => _startChat(context),
          ),
        ),
      );
  }

  Future<void> _startChat(BuildContext context) async {
    if (truck.companyId == null || truck.postedByStaffId == null) {
      _showChatErrorWithRetry(
        context,
        'Unable to start chat: transporter participant details are unavailable.',
      );
      return;
    }

    try {
      final chatService = service ?? MarketplaceService();
      final conversation = await chatService.startConversation(
        listingId: truck.listingId,
        participantCompanyId: truck.companyId!,
        participantStaffId: truck.postedByStaffId!,
        initialMessage:
            'Hi, I am inquiring about your truck @vehicleNumber: stationed at @currentCity.'.trParams({'vehicleNumber': '${truck.vehicleNumber ?? ""}', 'currentCity': '${truck.currentCity}'}),
      );

      if (!context.mounted) return;

      if (conversation != null &&
          conversation.id != null &&
          conversation.id! > 0) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => MarketplaceChatScreen(
              conversationId: conversation.id,
              title: truck.companyName ?? 'Transporter Chat'.tr,
            ),
          ),
        );
      } else {
        _showChatErrorWithRetry(
          context,
          'Unable to start chat conversation. Please try again.',
        );
      }
    } catch (e) {
      _showChatErrorWithRetry(context, 'Unable to initiate chat: $e');
    }
  }

  Future<void> _makePhoneCall(String? rawPhone) async {
    if (rawPhone == null || rawPhone.trim().isEmpty) {
      Get.snackbar(
        'Phone Unavailable'.tr,
        'No phone number available for this contact.'.tr,
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: const Color(0xFFFEF2F2),
        colorText: const Color(0xFF991B1B),
      );
      return;
    }
    final cleanPhone = rawPhone.replaceAll(RegExp(r'[^0-9+]'), '');
    final uri = Uri.parse('tel:$cleanPhone');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      Get.snackbar(
        'Call Failed'.tr,
        'Could not launch phone dialer for @rawPhone'.trParams({'rawPhone': '$rawPhone'}),
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: const Color(0xFFFEF2F2),
        colorText: const Color(0xFF991B1B),
      );
    }
  }
}
