import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/widgets/app_dropdown.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/dispute_rating_model.dart';
import '../models/marketplace_booking_model.dart';
import '../models/marketplace_enums.dart';
import '../services/marketplace_service.dart';
import '../widgets/price_breakup_card.dart';
import '../../vehicle_management/models/driver_model.dart';
import '../../vehicle_management/models/vehicle_model.dart';
import '../../vehicle_management/services/vehicle_service.dart';
import 'live_trip_screen.dart';
import 'marketplace_chat_screen.dart';

/// Detailed view of a marketplace booking or booking request.
/// Supports owner approval, counter-offers, rejection, financial breakdown,
/// assigned truck & driver contact, live trip link, and dispute resolution.
class BookingDetailScreen extends StatefulWidget {
  final MarketplaceBookingModel booking;
  final bool isIncomingRequest;
  final MarketplaceService? service;

  const BookingDetailScreen({
    super.key,
    required this.booking,
    this.isIncomingRequest = false,
    this.service,
  });

  @override
  State<BookingDetailScreen> createState() => _BookingDetailScreenState();
}

class _BookingDetailScreenState extends State<BookingDetailScreen> {
  late final MarketplaceService _service;
  late MarketplaceBookingModel _booking;
  bool _hasChanged = false;

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? MarketplaceService();
    _booking = widget.booking;
    _refreshBooking();
  }

  Future<void> _refreshBooking() async {
    if (_booking.id == null) return;
    final updated = await _service.getBookingDetails(_booking.id!);
    if (updated != null && mounted) {
      setState(() => _booking = updated);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currencyFormatter = NumberFormat.currency(
      locale: 'en_IN',
      symbol: '₹',
      decimalDigits: 0,
    );
    final bookingRef = _booking.bookingNumber ?? 'Booking Request'.tr;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF0F172A)),
          onPressed: () => Get.back(result: _hasChanged),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              bookingRef,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
              ),
            ),
            if (_booking.listingNumber != null)
              Text(
                'Listing Ref: @listingNumber'.trParams({'listingNumber': '${_booking.listingNumber}'}),
                style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
              ),
          ],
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
            _buildStatusHeader(),
            const SizedBox(height: 16),
            _buildCommercialsCard(currencyFormatter),
            const SizedBox(height: 16),
            if (_booking.priceBreakup != null) ...[
              PriceBreakupCard(breakup: _booking.priceBreakup, asTransporter: _iAmTransporter),
              const SizedBox(height: 16),
            ],
            _buildTruckDriverCard(),
            const SizedBox(height: 16),
            _buildPartiesCard(),
            const SizedBox(height: 24),
            _buildActions(),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  /// My company is the truck side of this booking.
  bool get _iAmTransporter {
    final myCompanyId = widget.isIncomingRequest ? _booking.listingOwnerCompanyId : _booking.requestedByCompanyId;
    return myCompanyId != null && myCompanyId == _booking.transporterCompanyId;
  }

  Widget _buildStatusHeader() {
    final status = _booking.status;
    final isPending =
        status == BookingStatus.PENDING_APPROVAL ||
        status == BookingStatus.REQUESTED;
    final isCountered = status == BookingStatus.COUNTERED;
    final isRejected = status == BookingStatus.REJECTED;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Booking Status'.tr,
                    style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    status.displayName,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ],
              ),
              if (_booking.bookedAt != null)
                Text(
                  DateFormat('dd MMM yyyy, hh:mm a').format(
                    DateTime.tryParse(_booking.bookedAt!) ?? DateTime.now(),
                  ),
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF94A3B8),
                  ),
                ),
            ],
          ),
          if (isPending) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.hourglass_top_rounded,
                    size: 16,
                    color: Color(0xFFD97706),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.isIncomingRequest
                          ? 'Awaiting your approval as listing owner. Review the proposed terms below.'.tr
                          : 'Waiting for listing owner approval. Trip execution activates once accepted.'.tr,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF92400E),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (isCountered && _booking.counterFreight != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFBFDBFE)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.swap_horiz,
                    size: 16,
                    color: Color(0xFF2563EB),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Counter-Offer Freight: ₹@toStringAsFixed'.trParams({'toStringAsFixed': '${_booking.counterFreight!.toStringAsFixed(0)}'}),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1E40AF),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (isRejected && _booking.rejectionReason != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFFECACA)),
              ),
              child: Text(
                'Rejection Reason: @rejectionReason'.trParams({'rejectionReason': '${_booking.rejectionReason}'}),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF991B1B),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCommercialsCard(NumberFormat currencyFormatter) {
    final advancePct = _booking.advancePercentage ?? 0;
    final effectiveFreight = _booking.agreedFreight;
    final advanceAmount = (effectiveFreight * advancePct) / 100;
    final balanceAmount = effectiveFreight - advanceAmount;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.payments_outlined, size: 18, color: AppColors.primary),
              SizedBox(width: 8),
              Text(
                'Route & Financial Agreement'.tr,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF0F172A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_booking.originCity != null ||
              _booking.destinationCity != null) ...[
            _buildRow(
              'Route'.tr,
              '${_booking.originCity ?? "Origin"} → ${_booking.destinationCity ?? "Destination"}',
              isBold: true,
            ),
            const SizedBox(height: 8),
          ],
          if (_booking.requestedCapacity != null &&
              _booking.requestedCapacity! > 0) ...[
            _buildRow(
              'Requested Capacity'.tr,
              '${_booking.requestedCapacity} ${_booking.capacityUnit ?? "TONNE"}',
            ),
            const SizedBox(height: 8),
          ],
          if (_booking.proposedFreight != null) ...[
            _buildRow(
              'Proposed Freight'.tr,
              currencyFormatter.format(_booking.proposedFreight),
            ),
            const SizedBox(height: 8),
          ],
          if (_booking.counterFreight != null) ...[
            _buildRow(
              'Counter Freight'.tr,
              currencyFormatter.format(_booking.counterFreight),
              isBold: true,
              valueColor: const Color(0xFF2563EB),
            ),
            const SizedBox(height: 8),
          ],
          _buildRow(
            'Agreed / Active Freight'.tr,
            currencyFormatter.format(effectiveFreight),
            isBold: true,
          ),
          const Divider(height: 20, color: Color(0xFFF1F5F9)),
          _buildRow(
            'Payment Terms'.tr,
            _booking.paymentTerms.name.replaceAll('_', ' '),
          ),
          if (advancePct > 0) ...[
            const SizedBox(height: 8),
            _buildRow(
              'Advance (@advancePct%)'.trParams({'advancePct': '$advancePct'}),
              currencyFormatter.format(advanceAmount),
              valueColor: const Color(0xFF2563EB),
            ),
            const SizedBox(height: 8),
            _buildRow(
              'Balance on Delivery'.tr,
              currencyFormatter.format(balanceAmount),
            ),
          ],
          if (_booking.remarks != null && _booking.remarks!.isNotEmpty) ...[
            const Divider(height: 20, color: Color(0xFFF1F5F9)),
            _buildRow('Remarks'.tr, _booking.remarks!),
          ],
        ],
      ),
    );
  }

  Widget _buildTruckDriverCard() {
    final hasVehicle =
        _booking.vehicleNumber != null && _booking.vehicleNumber!.isNotEmpty;
    final hasDriver =
        _booking.driverName != null && _booking.driverName!.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.local_shipping_outlined,
                size: 18,
                color: AppColors.primary,
              ),
              SizedBox(width: 8),
              Text(
                'Assigned Vehicle & Crew'.tr,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF0F172A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (hasVehicle)
            _buildRow('Vehicle Number'.tr, _booking.vehicleNumber!, isBold: true)
          else
            Text(
              'Vehicle not yet assigned by transporter'.tr,
              style: TextStyle(
                fontSize: 13,
                color: Color(0xFF94A3B8),
                fontStyle: FontStyle.italic,
              ),
            ),
          if (hasDriver) ...[
            const Divider(height: 20, color: Color(0xFFF1F5F9)),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Driver'.tr,
                      style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _booking.driverName!,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ],
                ),
                if (_booking.driverPhone != null &&
                    _booking.driverPhone!.isNotEmpty)
                  InkWell(
                    onTap: () =>
                        launchUrl(Uri.parse('tel:${_booking.driverPhone}')),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.phone, size: 14, color: Color(0xFF2563EB)),
                          SizedBox(width: 6),
                          Text(
                            'Call Driver'.tr,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF2563EB),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPartiesCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.business_outlined,
                    size: 18,
                    color: AppColors.primary,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'Trading Parties'.tr,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ],
              ),
              TextButton.icon(
                onPressed: _openChat,
                icon: const Icon(Icons.chat_bubble_outline, size: 15),
                label: Text('Chat'.tr),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _buildRow(
            'Shipper'.tr,
            _booking.shipperCompanyName ?? 'Verified Shipper'.tr,
          ),
          const Divider(height: 20, color: Color(0xFFF1F5F9)),
          _buildRow(
            'Transporter'.tr,
            _booking.transporterCompanyName ?? 'Verified Transporter'.tr,
          ),
        ],
      ),
    );
  }

  Widget _buildActions() {
    final status = _booking.status;
    final isPending =
        status == BookingStatus.PENDING_APPROVAL ||
        status == BookingStatus.REQUESTED;
    final isCountered = status == BookingStatus.COUNTERED;
    // Only the party being waited on may accept / counter / reject: the listing owner for a
    // new request, and whoever did NOT make the last counter for a countered booking.
    final myCompanyId = widget.isIncomingRequest
        ? _booking.listingOwnerCompanyId
        : _booking.requestedByCompanyId;
    final waitingOnMe = isPending
        ? widget.isIncomingRequest
        : isCountered &&
              (_booking.lastActionByCompanyId == null ||
                  _booking.lastActionByCompanyId != myCompanyId);
    final isConfirmedOrActive =
        status == BookingStatus.CONFIRMED ||
        status == BookingStatus.PENDING_PAYMENT ||
        status == BookingStatus.IN_PROGRESS;

    return Column(
      children: [
        // Approval / Counter-offer actions when pending or countered
        if ((isPending || isCountered) && !waitingOnMe) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFBEB),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              'Waiting for the other party to respond.'.tr,
              style: TextStyle(fontSize: 13, color: Color(0xFF92400E)),
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (isPending || isCountered) ...[
          if (waitingOnMe) Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF059669),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: _acceptBooking,
                    icon: const Icon(Icons.check_circle_outline, size: 18),
                    label: Text(
                      isCountered ? 'Accept Counter'.tr : 'Accept Request'.tr,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primaryBlue,
                      side: const BorderSide(color: AppColors.primaryBlue),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: _showCounterDialog,
                    icon: const Icon(Icons.swap_horiz, size: 18),
                    label: Text(
                      'Counter Price'.tr,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (waitingOnMe) const SizedBox(height: 12),
          Row(
            children: [
              if (waitingOnMe) Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFDC2626),
                    side: const BorderSide(color: Color(0xFFFECACA)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: _showRejectDialog,
                  icon: const Icon(Icons.close, size: 16),
                  label: Text(
                    'Reject Request'.tr,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              if (waitingOnMe) const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF475569),
                    side: const BorderSide(color: Color(0xFFCBD5E1)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: _showCancelDialog,
                  icon: const Icon(Icons.cancel_outlined, size: 16),
                  label: Text(
                    'Cancel Request'.tr,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ],

        // A booking made from an accepted bid has no truck yet: the transporter assigns one,
        // which also creates the trip.
        if (isConfirmedOrActive &&
            myCompanyId != null &&
            myCompanyId == _booking.transporterCompanyId &&
            (_booking.vehicleId == null || _booking.driverId == null)) ...[
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF059669),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: _showAssignDialog,
              icon: const Icon(Icons.local_shipping_outlined, size: 18),
              label: Text(
                'Assign Vehicle & Driver'.tr,
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Track Live Trip (only once CONFIRMED or IN_PROGRESS)
        if (isConfirmedOrActive) ...[
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: () {
                if (_booking.id != null) {
                  Get.to(() => LiveTripScreen(bookingId: _booking.id!));
                }
              },
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.navigation_outlined,
                    color: Colors.white,
                    size: 20,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'Track Trip Execution & Milestones'.tr,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFFEF4444)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: _showCancelDialog,
                  child: Text(
                    'Cancel Booking'.tr,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFEF4444),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFFE2E8F0)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: _showDisputeDialog,
                  child: Text(
                    'Raise Dispute'.tr,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF475569),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],

        // Rate & Review (If Completed)
        if (_booking.status == BookingStatus.COMPLETED) ...[
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AppColors.primary),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              onPressed: _showRatingDialog,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.star, color: Colors.amber, size: 18),
                  SizedBox(width: 6),
                  Text(
                    'Leave Partner Review'.tr,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  void _showAssignDialog() {
    if (_booking.id == null) return;
    final vehicleService = VehicleService();
    final fleet = Future.wait([vehicleService.getVehicles(), vehicleService.getDrivers()]);
    int? vehicleId = _booking.vehicleId;
    int? driverId = _booking.driverId;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + MediaQuery.of(ctx).viewInsets.bottom),
        child: FutureBuilder<List<List<Object>>>(
          future: fleet,
          builder: (ctx, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const SizedBox(height: 160, child: Center(child: CircularProgressIndicator()));
            }
            final vehicles = (snap.data?[0] ?? const []).cast<VehicleModel>();
            final drivers = (snap.data?[1] ?? const []).cast<DriverModel>();
            if (vehicles.isEmpty || drivers.isEmpty) {
              return SizedBox(
                height: 140,
                child: Center(
                  child: Text(
                    'Add at least one vehicle and one driver in Vehicle Management first.'.tr,
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }
            return StatefulBuilder(
              builder: (ctx, setSheet) => Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Assign Vehicle & Driver'.tr,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 16),
                  AppDropdown<int>(
                    label: 'Vehicle'.tr,
                    required: true,
                    icon: Icons.local_shipping_outlined,
                    hint: 'Choose a vehicle'.tr,
                    searchHint: 'Search vehicle number'.tr,
                    value: vehicles.any((v) => v.id == vehicleId) ? vehicleId : null,
                    items: [
                      for (final v in vehicles.where((v) => v.id != null))
                        AppDropdownItem<int>(value: v.id!, label: v.registrationNumber),
                    ],
                    onChanged: (v) => setSheet(() => vehicleId = v),
                  ),
                  const SizedBox(height: 12),
                  AppDropdown<int>(
                    label: 'Driver'.tr,
                    required: true,
                    icon: Icons.badge_outlined,
                    hint: 'Choose a driver'.tr,
                    searchHint: 'Search name or phone'.tr,
                    value: drivers.any((d) => d.id == driverId) ? driverId : null,
                    items: [
                      for (final d in drivers.where((d) => d.id != null))
                        AppDropdownItem<int>(value: d.id!, label: d.name, subtitle: d.phoneNumber),
                    ],
                    onChanged: (d) => setSheet(() => driverId = d),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: vehicleId == null || driverId == null
                        ? null
                        : () async {
                            Navigator.of(ctx).pop();
                            final res = await _service.assignVehicleDriver(
                              _booking.id!,
                              vehicleId: vehicleId!,
                              driverId: driverId!,
                            );
                            if (!mounted) return;
                            if (res != null) {
                              setState(() {
                                _booking = res;
                                _hasChanged = true;
                              });
                              Get.snackbar('Vehicle Assigned'.tr, 'The trip has been created.'.tr,
                                  backgroundColor: const Color(0xFF059669), colorText: Colors.white);
                            } else {
                              Get.snackbar('Could Not Assign'.tr,
                                  _service.lastError ?? 'Please try again.'.tr,
                                  backgroundColor: const Color(0xFF991B1B), colorText: Colors.white);
                            }
                          },
                    child: Text('Assign & Start Trip'.tr),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _acceptBooking() async {
    if (_booking.id == null) return;
    final res = await _service.acceptBooking(_booking.id!);
    if (res != null && mounted) {
      setState(() {
        _booking = res;
        _hasChanged = true;
      });
      Get.snackbar(
        'Booking Confirmed'.tr,
        'Booking has been accepted and confirmed!'.tr,
        backgroundColor: const Color(0xFF059669),
        colorText: Colors.white,
      );
    } else if (res == null) {
      Get.snackbar(
        'Could Not Accept'.tr,
        _service.lastError ?? 'Could not accept this booking. Please try again.'.tr,
        backgroundColor: const Color(0xFF991B1B),
        colorText: Colors.white,
      );
    }
  }

  void _showCounterDialog() {
    final freightCtrl = TextEditingController(
      text: (_booking.proposedFreight ?? _booking.agreedFreight)
          .toStringAsFixed(0),
    );
    final remarksCtrl = TextEditingController();

    Get.defaultDialog(
      title: 'Propose Counter Freight'.tr,
      titleStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
      contentPadding: const EdgeInsets.all(16),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: freightCtrl,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: 'Counter Freight Amount (₹)'.tr,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: remarksCtrl,
            maxLines: 2,
            decoration: InputDecoration(
              labelText: 'Remarks (Optional)'.tr,
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ),
      textConfirm: 'Send Counter'.tr,
      textCancel: 'Cancel'.tr,
      confirmTextColor: Colors.white,
      buttonColor: AppColors.primaryBlue,
      onConfirm: () async {
        final val = double.tryParse(freightCtrl.text.trim()) ?? 0;
        if (val <= 0 || _booking.id == null) return;
        Get.back();
        final res = await _service.counterBooking(
          _booking.id!,
          counterFreight: val,
          remarks: remarksCtrl.text.trim().isNotEmpty
              ? remarksCtrl.text.trim()
              : null,
        );
        if (res != null && mounted) {
          setState(() {
            _booking = res;
            _hasChanged = true;
          });
          Get.snackbar(
            'Counter Sent'.tr,
            'Counter freight of ₹@toStringAsFixed has been sent.'.trParams({'toStringAsFixed': '${val.toStringAsFixed(0)}'}),
            backgroundColor: AppColors.primaryBlue,
            colorText: Colors.white,
          );
        } else if (res == null) {
          Get.snackbar(
            'Counter Not Sent'.tr,
            _service.lastError ?? 'Could not send the counter. Please try again.'.tr,
            backgroundColor: const Color(0xFF991B1B),
            colorText: Colors.white,
          );
        }
      },
    );
  }

  void _showRejectDialog() {
    final reasonCtrl = TextEditingController();

    Get.defaultDialog(
      title: 'Reject Booking Request'.tr,
      titleStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
      contentPadding: const EdgeInsets.all(16),
      content: TextField(
        controller: reasonCtrl,
        maxLines: 2,
        decoration: InputDecoration(
          labelText: 'Reason for rejection'.tr,
          border: OutlineInputBorder(),
        ),
      ),
      textConfirm: 'Reject Request'.tr,
      textCancel: 'Cancel'.tr,
      confirmTextColor: Colors.white,
      buttonColor: const Color(0xFFDC2626),
      onConfirm: () async {
        if (_booking.id == null) return;
        Get.back();
        final res = await _service.rejectBooking(
          _booking.id!,
          reason: reasonCtrl.text.trim().isNotEmpty
              ? reasonCtrl.text.trim()
              : 'Declined',
        );
        if (res != null && mounted) {
          setState(() {
            _booking = res;
            _hasChanged = true;
          });
          Get.snackbar(
            'Rejected'.tr,
            'Booking request has been rejected.'.tr,
            backgroundColor: const Color(0xFF991B1B),
            colorText: Colors.white,
          );
        }
      },
    );
  }

  Future<void> _openChat() async {
    final targetCompanyId = widget.isIncomingRequest
        ? (_booking.requestedByCompanyId ?? _booking.shipperCompanyId)
        : (_booking.listingOwnerCompanyId ?? _booking.transporterCompanyId);
    if (targetCompanyId == null) {
      Get.to(() => const MarketplaceChatScreen());
      return;
    }
    final convo = await _service.startConversation(
      bookingId: _booking.id,
      listingId: _booking.listingId,
      participantCompanyId: targetCompanyId,
      initialMessage: 'Regarding booking @bookingNumber'.trParams({'bookingNumber': '${_booking.bookingNumber ?? ""}'}),
    );
    if (convo != null && convo.id != null) {
      Get.to(
        () => MarketplaceChatScreen(
          conversationId: convo.id,
          title:
              (widget.isIncomingRequest
                  ? _booking.requestedByCompanyName
                  : _booking.listingOwnerCompanyName) ??
              'Booking Chat'.tr,
        ),
      );
    }
  }

  Widget _buildRow(
    String label,
    String value, {
    bool isBold = false,
    Color? valueColor,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: isBold ? FontWeight.w800 : FontWeight.w600,
            color: valueColor ?? const Color(0xFF0F172A),
          ),
        ),
      ],
    );
  }

  void _showCancelDialog() {
    final reasonCtrl = TextEditingController();
    String reasonCode = 'SHIPPER_CANCELLED';

    Get.bottomSheet(
      Container(
        padding: const EdgeInsets.all(20),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Cancel Booking'.tr,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Cancellation after confirmation may impact performance score.'.tr,
              style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: reasonCtrl,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: 'Enter reason for cancellation...'.tr,
                contentPadding: const EdgeInsets.all(12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFEF4444),
                ),
                onPressed: () async {
                  if (_booking.id == null) return;
                  Get.back();
                  final success = await _service.cancelBooking(
                    _booking.id!,
                    reasonCode,
                    reasonCtrl.text.trim().isNotEmpty
                        ? reasonCtrl.text.trim()
                        : 'Requested by user',
                  );
                  if (success) {
                    Get.snackbar(
                      'Cancelled'.tr,
                      'Booking has been cancelled.'.tr,
                      backgroundColor: Colors.red.shade700,
                      colorText: Colors.white,
                    );
                    _refreshBooking();
                  }
                },
                child: Text(
                  'Confirm Cancellation'.tr,
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showDisputeDialog() {
    final descCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    DisputeCategory category = DisputeCategory.DETENTION;

    Get.bottomSheet(
      Container(
        padding: const EdgeInsets.all(20),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Raise Marketplace Dispute'.tr,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 14),
              StatefulBuilder(
                builder: (context, setModalState) {
                  return Column(
                    children: [
                      AppDropdown<DisputeCategory>(
                        label: 'Dispute category'.tr,
                        required: true,
                        icon: Icons.report_problem_outlined,
                        value: category,
                        items: [
                          for (final c in DisputeCategory.values)
                            AppDropdownItem(value: c, label: c.name.replaceAll('_', ' ')),
                        ],
                        onChanged: (val) {
                          if (val != null) setModalState(() => category = val);
                        },
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: amountCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: 'Claimed Amount (₹)'.tr,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: descCtrl,
                        maxLines: 3,
                        decoration: InputDecoration(
                          labelText: 'Description & Evidence Details'.tr,
                          contentPadding: const EdgeInsets.all(12),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                  ),
                  onPressed: () async {
                    if (_booking.id == null) return;
                    Get.back();
                    final dispute = DisputeModel(
                      bookingId: _booking.id!,
                      category: category,
                      description: descCtrl.text.trim(),
                      claimAmount: double.tryParse(amountCtrl.text.trim()),
                    );
                    final success = await _service.raiseDispute(dispute);
                    if (success) {
                      Get.snackbar(
                        'Dispute Raised'.tr,
                        'Our operations team has received your dispute.'.tr,
                        backgroundColor: Colors.amber.shade700,
                        colorText: Colors.white,
                      );
                      _refreshBooking();
                    }
                  },
                  child: Text(
                    'Submit Dispute'.tr,
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showRatingDialog() {
    int rating = 5;
    final feedbackCtrl = TextEditingController();

    Get.bottomSheet(
      Container(
        padding: const EdgeInsets.all(20),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: StatefulBuilder(
          builder: (context, setModalState) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Rate Counterpart Experience'.tr,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(5, (index) {
                    final star = index + 1;
                    return IconButton(
                      icon: Icon(
                        star <= rating ? Icons.star : Icons.star_border,
                        color: Colors.amber,
                        size: 32,
                      ),
                      onPressed: () => setModalState(() => rating = star),
                    );
                  }),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: feedbackCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(
                    hintText:
                        'Share feedback regarding timeliness, condition, and communication...'.tr,
                    contentPadding: const EdgeInsets.all(12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                    ),
                    onPressed: () async {
                      if (_booking.id == null) return;
                      Get.back();
                      final review = RatingReviewModel(
                        bookingId: _booking.id!,
                        overallRating: rating,
                        comment: feedbackCtrl.text.trim(),
                      );
                      final success = await _service.submitRating(review);
                      if (success) {
                        Get.snackbar(
                          'Thank You'.tr,
                          'Your rating has been submitted.'.tr,
                          backgroundColor: const Color(0xFF059669),
                          colorText: Colors.white,
                        );
                      }
                    },
                    child: Text(
                      'Submit Rating'.tr,
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
