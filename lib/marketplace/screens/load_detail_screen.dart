import 'dart:async';

import 'package:cargo_setu/services/location_service.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/util/close_screen.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/load_post_model.dart';
import '../models/marketplace_enums.dart';
import '../models/marketplace_offer_model.dart';
import '../models/price_breakup_model.dart';
import '../services/marketplace_service.dart';
import '../widgets/bid_bar.dart';
import '../widgets/load_card_widget.dart'
    show advancePercentOf, cargoLabel, loadingWhen, paymentTermLabel, truckLabelOf;
import '../widgets/price_breakup_card.dart';
import '../widgets/truck_body_icon.dart';
import '../widgets/vehicle_type_picker.dart';
import 'create_load_post_screen.dart';
import 'marketplace_chat_screen.dart';

/// One load: route, truck needed, payment breakup and a sticky bid bar.
/// The bid bar books at once when the offer meets the asking rate and the poster allows instant booking.
/// Never shows internal database ids.
class LoadDetailScreen extends StatefulWidget {
  final LoadPostModel load;
  final MarketplaceService? service;

  const LoadDetailScreen({super.key, required this.load, this.service});

  @override
  State<LoadDetailScreen> createState() => _LoadDetailScreenState();
}

class _LoadDetailScreenState extends State<LoadDetailScreen> {
  late final MarketplaceService _service = widget.service ?? MarketplaceService();
  PriceBreakupModel? _breakup;
  bool _loadingBreakup = true;
  bool _sending = false;
  bool _done = false;
  Timer? _debounce;

  LoadPostModel get load => widget.load;

  bool get _open =>
      load.status == ListingStatus.PUBLISHED ||
      load.status == ListingStatus.NEGOTIATING ||
      load.status == ListingStatus.MATCHED;

  @override
  void initState() {
    super.initState();
    VehicleCatalog.load().then((_) {
      if (mounted) setState(() {});
    });
    _fetchBreakup(load.askingPrice);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _fetchBreakup(double? amount) async {
    if (load.listingId == null) {
      setState(() => _loadingBreakup = false);
      return;
    }
    setState(() => _loadingBreakup = true);
    final b = await _service.getPriceBreakup(
      amount: (amount != null && amount > 0) ? amount : null,
      listingId: load.listingId,
    );
    if (!mounted) return;
    setState(() {
      _breakup = b ?? _breakup;
      _loadingBreakup = false;
    });
  }

  void _onAmountChanged(double amount) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () => _fetchBreakup(amount));
  }

  Future<void> _send(double amount) async {
    if (amount <= 0) {
      _toast('Enter your rate'.tr, error: true);
      return;
    }
    setState(() => _sending = true);
    final saved = await _service.placeOffer(
      MarketplaceOfferModel(
        listingId: load.listingId,
        offeredAmount: amount,
        advancePercentage: advancePercentOf(load),
        paymentTerms: load.paymentTerms,
      ),
    );
    if (!mounted) return;
    setState(() => _sending = false);
    if (saved == null) {
      _toast(_service.lastError ?? 'Could not submit your bid. Please try again.'.tr, error: true);
      return;
    }
    setState(() => _done = true);
    if (saved.instantBooked) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: const Icon(Icons.check_circle, color: Color(0xFF16A34A), size: 48),
          title: Text('Load booked'.tr),
          content: Text(
            'You booked this load at @amount. Assign a truck and driver from My Activity.'.trParams({
              'amount': inr(amount),
            }),
          ),
          actions: [FilledButton(onPressed: () => Navigator.of(ctx).pop(), child: Text('OK'.tr))],
        ),
      );
    } else {
      _toast(
        'Your offer of @amount was sent. You will be told when the poster replies.'.trParams({'amount': inr(amount)}),
      );
    }
  }

  void _toast(String message, {bool error = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), backgroundColor: error ? const Color(0xFF991B1B) : const Color(0xFF065F46)),
      );
  }

  @override
  Widget build(BuildContext context) {
    final distKm =
        load.routeDistanceKm ??
        LocationService.estimateCityDistanceKm(
          originLat: load.originLat,
          originLng: load.originLng,
          originCity: load.originCity,
          destLat: load.destinationLat,
          destLng: load.destinationLng,
          destCity: load.destinationCity,
        );
    final showBidBar = !load.isOwn && _open && !_done;
    final b = _breakup;

    return Scaffold(
      backgroundColor: AppColors.bgLight,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF0F172A)),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Load details'.tr,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
            ),
            if (load.listingNumber != null)
              Text(load.listingNumber!, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: AppColors.border, height: 1),
        ),
      ),
      bottomNavigationBar: showBidBar
          ? BidBar(
              initialAmount: load.askingPrice ?? 0,
              askingPrice: (load.askingPrice ?? 0) > 0 ? load.askingPrice : null,
              instantBook: b?.instantBook ?? load.instantBook,
              fixedPrice: !(b?.priceNegotiable ?? load.priceNegotiable),
              step: b?.bidStep ?? 100,
              minBid: b?.minBid,
              maxBid: b?.maxBid,
              platformFee: b?.platformFee,
              busy: _sending,
              onAmountChanged: _onAmountChanged,
              onConfirm: _send,
            )
          : null,
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _routeCard(distKm),
            const SizedBox(height: 12),
            _truckCard(),
            const SizedBox(height: 12),
            PriceBreakupCard(breakup: b, asTransporter: !load.isOwn, loading: _loadingBreakup && b == null),
            const SizedBox(height: 12),
            _termsCard(),
            const SizedBox(height: 12),
            _postedByCard(),
            if (load.isOwn) ...[
              const SizedBox(height: 12),
              _ownPostNotice(load.createdAt),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final updated = await Get.to(() => CreateLoadPostScreen(existing: load));
                    // Close the (now stale) detail view so the list refreshes.
                    if (updated == true) closeScreen(true);
                  },
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: Text('Edit Post'.tr, style: const TextStyle(fontWeight: FontWeight.w700)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primaryBlue,
                    side: const BorderSide(color: AppColors.primaryBlue),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],
            if (_done)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: _notice(
                  Icons.check_circle_outline,
                  'Your offer is in. Track it under My Activity.'.tr,
                  const Color(0xFF065F46),
                  const Color(0xFFECFDF5),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ─── Sections ───

  Widget _routeCard(double? distKm) {
    Widget stop(Color color, String title, String city, String? state, String? address, String? when) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
              border: Border.all(color: color, width: 3.5),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
              Text(
                (state?.isNotEmpty ?? false) ? '$city, $state' : city,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
              ),
              if (address?.isNotEmpty ?? false)
                Text(address!, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              if (when != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    children: [
                      const Icon(Icons.schedule_rounded, size: 13, color: AppColors.primaryBlue),
                      const SizedBox(width: 4),
                      Text(
                        when,
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primaryBlue),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          stop(
            const Color(0xFF16A34A),
            'Loading'.tr,
            load.originCity,
            load.originState,
            load.originAddress,
            loadingWhen(load.pickupFrom),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 5, top: 2, bottom: 2),
            child: Row(
              children: [
                Container(width: 2, height: 26, color: AppColors.border),
                const SizedBox(width: 15),
                if (distKm != null && distKm > 0)
                  Text(
                    '@km km by road'.trParams({'km': '${distKm.round()}'}),
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
              ],
            ),
          ),
          stop(
            const Color(0xFFDC2626),
            'Unloading'.tr,
            load.destinationCity,
            load.destinationState,
            load.destinationAddress,
            load.deliveryFrom == null ? null : loadingWhen(load.deliveryFrom),
          ),
        ],
      ),
    );
  }

  Widget _truckCard() {
    final shape = VehicleCatalog.shapeOf(load.requiredBodyType) ?? 'open';
    final facts = <(String, String)>[
      if (load.weight != null) ('Weight'.tr, '${_num(load.weight!)} ${load.weightUnit.displayName}'),
      ('Material'.tr, cargoLabel(load.cargoType)),
      if (load.packageCount != null && load.packageCount! > 0) ('Packages'.tr, '${load.packageCount}'),
      if (load.volume != null && load.volume! > 0) ('Volume'.tr, '${_num(load.volume!)} CFT'),
    ];
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 76,
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: AppColors.primaryBlueLight, borderRadius: BorderRadius.circular(12)),
                child: TruckBodyIcon(shape: shape, width: 60, color: AppColors.primaryBlue),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Truck needed'.tr, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                    const SizedBox(height: 2),
                    Text(
                      truckLabelOf(load),
                      style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final f in facts)
                Container(
                  width: 140,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: AppColors.bgLight, borderRadius: BorderRadius.circular(10)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(f.$1, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                      const SizedBox(height: 2),
                      Text(
                        f.$2,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          if (load.cargoDescription?.isNotEmpty ?? false) ...[
            const SizedBox(height: 12),
            Text(load.cargoDescription!, style: const TextStyle(fontSize: 13, color: AppColors.textPrimary)),
          ],
        ],
      ),
    );
  }

  Widget _termsCard() {
    final hasPrice = (load.askingPrice ?? 0) > 0;
    return _card(
      child: Row(
        children: [
          Expanded(
            child: _pair(
              'Asking rate'.tr,
              hasPrice
                  ? '${inr(load.askingPrice!)}${load.priceType == 'PER_TON' ? ' / ${'ton'.tr}' : ''}'
                  : 'Open to bids'.tr,
            ),
          ),
          Expanded(child: _pair('Payment terms'.tr, paymentTermLabel(load.paymentTerms))),
          if (load.instantBook && hasPrice)
            const Tooltip(
              message: 'Instant book',
              child: Icon(Icons.bolt_rounded, color: Color(0xFF15803D)),
            ),
        ],
      ),
    );
  }

  Widget _postedByCard() {
    final verified = load.verificationStatus == 'VERIFIED';
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: AppColors.primaryBlueLight,
                child: Text(
                  (load.companyName?.isNotEmpty ?? false) ? load.companyName!.characters.first.toUpperCase() : '?',
                  style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.primaryBlue),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (load.companyName?.isNotEmpty ?? false) ? load.companyName! : 'Shipper'.tr,
                      style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Icon(
                          verified ? Icons.verified_rounded : Icons.info_outline,
                          size: 14,
                          color: verified ? AppColors.primaryBlue : AppColors.textHint,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          verified ? 'Verified company'.tr : 'Not verified yet'.tr,
                          style: TextStyle(
                            fontSize: 12,
                            color: verified ? AppColors.primaryBlue : AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (!load.isOwn) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _startChat(context),
                    icon: const Icon(Icons.chat_bubble_outline, size: 18),
                    label: Text('Chat'.tr),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primaryBlue,
                      side: const BorderSide(color: AppColors.primaryBlue),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _makePhoneCall(null),
                    icon: const Icon(Icons.call_outlined, size: 18),
                    label: Text('Call'.tr),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF15803D),
                      side: const BorderSide(color: Color(0xFF86EFAC)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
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

  /// Shown instead of the bid bar on my own company's post.
  Widget _ownPostNotice(String? createdAt) {
    String when = '';
    if (createdAt != null) {
      try {
        when = ' on ${DateFormat('dd MMM yyyy, h:mm a').format(DateTime.parse(createdAt).toLocal())}';
      } catch (_) {}
    }
    return _notice(
      Icons.storefront_outlined,
      'This is your company\'s post@when. Bids and requests from others appear under My Activity.'.trParams({
        'when': when,
      }),
      const Color(0xFF92400E),
      const Color(0xFFFFFBEB),
    );
  }

  // ─── Building blocks ───

  Widget _notice(IconData icon, String text, Color fg, Color bg) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: fg.withValues(alpha: 0.25)),
    ),
    child: Row(
      children: [
        Icon(icon, color: fg),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: TextStyle(fontSize: 13, color: fg, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );

  Widget _card({required Widget child}) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.border),
    ),
    child: child,
  );

  Widget _pair(String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
      const SizedBox(height: 3),
      Text(
        value,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
      ),
    ],
  );

  static String _num(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

  // ─── Chat & call ───

  void _showChatErrorWithRetry(BuildContext context, String message) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: const Color(0xFF991B1B),
          action: SnackBarAction(label: 'Retry'.tr, textColor: Colors.white, onPressed: () => _startChat(context)),
        ),
      );
  }

  Future<void> _startChat(BuildContext context) async {
    if (load.companyId == null || load.postedByStaffId == null) {
      _showChatErrorWithRetry(context, 'Unable to start chat: shipper participant details are unavailable.');
      return;
    }

    try {
      final conversation = await _service.startConversation(
        listingId: load.listingId,
        participantCompanyId: load.companyId!,
        participantStaffId: load.postedByStaffId!,
        initialMessage: 'Hi, I am interested in your load @listingNumber: @originCity to @destinationCity.'.trParams({
          'listingNumber': load.listingNumber ?? '',
          'originCity': load.originCity,
          'destinationCity': load.destinationCity,
        }),
      );

      if (!context.mounted) return;

      if (conversation != null && conversation.id != null && conversation.id! > 0) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) =>
                MarketplaceChatScreen(conversationId: conversation.id, title: load.companyName ?? 'Shipper Chat'.tr),
          ),
        );
      } else {
        _showChatErrorWithRetry(context, 'Unable to start chat conversation. Please try again.');
      }
    } catch (e) {
      _showChatErrorWithRetry(context, 'Unable to initiate chat: $e');
    }
  }

  Future<void> _makePhoneCall(String? rawPhone) async {
    if (rawPhone == null || rawPhone.trim().isEmpty) {
      _toast('No phone number available for this contact.'.tr, error: true);
      return;
    }
    final cleanPhone = rawPhone.replaceAll(RegExp(r'[^0-9+]'), '');
    final uri = Uri.parse('tel:$cleanPhone');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      _toast('Could not launch phone dialer for @rawPhone'.trParams({'rawPhone': rawPhone}), error: true);
    }
  }
}
