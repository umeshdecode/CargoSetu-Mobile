import 'dart:io';

import 'package:cargo_setu/marketplace/controllers/marketplace_hub_controller.dart';
import 'package:cargo_setu/marketplace/models/load_post_model.dart';
import 'package:cargo_setu/marketplace/models/marketplace_booking_model.dart';
import 'package:cargo_setu/marketplace/screens/marketplace_hub_screen.dart';
import 'package:cargo_setu/marketplace/models/marketplace_enums.dart';
import 'package:cargo_setu/marketplace/models/marketplace_offer_model.dart';
import 'package:cargo_setu/marketplace/models/price_breakup_model.dart';
import 'package:cargo_setu/marketplace/screens/load_detail_screen.dart';
import 'package:cargo_setu/marketplace/services/marketplace_service.dart';
import 'package:cargo_setu/marketplace/widgets/load_card_widget.dart';
import 'package:cargo_setu/marketplace/widgets/vehicle_filter_bar.dart';
import 'package:cargo_setu/marketplace/widgets/vehicle_type_picker.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/network/api_request.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

/// SHOTS=1 flutter test test/marketplace_m1 --update-goldens  writes screenshots to build/m1_shots.
final bool shots = Platform.environment['SHOTS'] == '1';

class _NoApi implements ApiRequest {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _FakeService extends MarketplaceService {
  _FakeService() : super(api: _NoApi());

  final List<double?> breakupAmounts = [];
  MarketplaceOfferModel? sentOffer;
  bool bookInstantly = true;
  bool fixedPrice = false;

  @override
  Future<PriceBreakupModel?> getPriceBreakup({
    double? amount,
    int? listingId,
    String? paymentTerms,
    int? advancePercentage,
  }) async {
    breakupAmounts.add(amount);
    final freight = amount ?? 42000;
    return PriceBreakupModel(
      freight: freight,
      paymentTerms: 'HALF_ADVANCE',
      advancePercent: 50,
      advanceAmount: freight / 2,
      advanceDueHours: 24,
      balanceAmount: freight / 2,
      balanceDueHours: 48,
      platformFee: 1000,
      transporterReceives: freight - 1000,
      shipperPays: freight,
      askingPrice: 42000,
      instantBook: true,
      priceNegotiable: !fixedPrice,
      bidStep: 100,
      minBid: fixedPrice ? 42000 : 29400,
      maxBid: fixedPrice ? 42000 : 63000,
    );
  }

  @override
  Future<MarketplaceOfferModel?> placeOffer(MarketplaceOfferModel offer) async {
    sentOffer = offer;
    return MarketplaceOfferModel(
      listingId: offer.listingId,
      offeredAmount: offer.offeredAmount,
      bookingId: 9,
      instantBooked: bookInstantly && offer.offeredAmount == 42000,
    );
  }
}

class _ActivityService extends MarketplaceService {
  _ActivityService() : super(api: _NoApi());

  @override
  Future<List<MarketplaceBookingModel>> getMyBookings({String? role, String? status}) async {
    if (role == 'INCOMING') {
      return [
        MarketplaceBookingModel(
          id: 1, bookingNumber: 'BK-0001', originCity: 'Surat', destinationCity: 'Jaipur',
          requestedByCompanyName: 'Gujarat Textiles', agreedFreight: 45000, bookingStatus: BookingStatus.IN_PROGRESS,
          vehicleNumber: 'GJ05AB1234', driverName: 'Ramesh',
        ),
        MarketplaceBookingModel(
          id: 2, bookingNumber: 'BK-0002', originCity: 'Nagpur', destinationCity: 'Raipur',
          requestedByCompanyName: 'Vidarbha Steels', agreedFreight: 22000, bookingStatus: BookingStatus.PENDING_APPROVAL,
        ),
      ];
    }
    return [
      MarketplaceBookingModel(
        id: 3, bookingNumber: 'BK-0003', originCity: 'Pune', destinationCity: 'Ahmedabad',
        listingOwnerCompanyName: 'Shree Ganesh Traders', agreedFreight: 42000, bookingStatus: BookingStatus.CONFIRMED,
      ),
    ];
  }
}

LoadPostModel _load({double? price = 42000, bool own = false, bool instant = true, bool fixed = false}) => LoadPostModel(
      listingId: 7,
      listingNumber: 'LD-20261219-0007',
      companyId: 3,
      postedByStaffId: 5,
      status: ListingStatus.PUBLISHED,
      originCity: 'Pune',
      originState: 'Maharashtra',
      destinationCity: 'Ahmedabad',
      destinationState: 'Gujarat',
      routeDistanceKm: 662,
      pickupFrom: DateTime.now().add(const Duration(days: 1)).copyWith(hour: 6, minute: 0).toIso8601String(),
      cargoType: CargoType.FMCG,
      weight: 18,
      requiredBodyType: 'CONTAINER',
      requiredLengthCode: 'L_19_22',
      instantBook: instant,
      priceNegotiable: !fixed,
      askingPrice: price,
      priceType: 'FIXED',
      paymentTerms: PaymentTermType.HALF_ADVANCE,
      companyName: 'Shree Ganesh Traders',
      verificationStatus: 'VERIFIED',
      isOwn: own,
    );

void main() {
  setUpAll(() async {
    if (shots) {
      const dir = '/opt/flutter/bin/cache/artifacts/material_fonts';
      final roboto = FontLoader('Roboto');
      for (final w in ['Regular', 'Medium', 'Bold']) {
        roboto.addFont(File('$dir/Roboto-$w.ttf').readAsBytes().then((b) => ByteData.view(b.buffer)));
      }
      await roboto.load();
      final icons = FontLoader('MaterialIcons')
        ..addFont(File('$dir/MaterialIcons-Regular.otf').readAsBytes().then((b) => ByteData.view(b.buffer)));
      await icons.load();
    }
  });

  setUp(() {
    final o = Get.put(OptionController());
    o.lists[OptionLists.vehicleBodyType] = const [
      OptionItem(code: 'OPEN_TRUCK', label: 'Open', meta: {'shape': 'open'}),
      OptionItem(code: 'CONTAINER', label: 'Container', meta: {'shape': 'container'}),
      OptionItem(code: 'TRAILER', label: 'Flat bed', meta: {'shape': 'flatbed'}),
      OptionItem(code: 'TIPPER', label: 'Tipper', meta: {'shape': 'tipper'}),
      OptionItem(code: 'TANKER', label: 'Tanker', meta: {'shape': 'tanker'}),
      OptionItem(code: 'LCV', label: 'LCV', meta: {'shape': 'lcv'}),
    ];
    o.lists[OptionLists.vehicleLength] = const [
      OptionItem(code: 'L_14_17', label: '14-17 ft'),
      OptionItem(code: 'L_19_22', label: '19-22 ft', isDefault: true),
      OptionItem(code: 'L_32_34', label: '32-34 ft'),
    ];
    o.lists[OptionLists.mktCargoType] = const [OptionItem(code: 'FMCG', label: 'FMCG goods')];
    o.lists[OptionLists.mktPaymentTerm] = const [OptionItem(code: 'HALF_ADVANCE', label: '50% advance')];
  });
  tearDown(Get.reset);

  Future<void> pump(WidgetTester tester, Widget screen, {String? shot, double height = 900}) async {
    tester.view.physicalSize = Size(412 * 2, height * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(GetMaterialApp(
      theme: ThemeData(fontFamily: 'Roboto', useMaterial3: true),
      home: RepaintBoundary(key: const ValueKey('shot'), child: screen),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    if (shots && shot != null) {
      await expectLater(find.byKey(const ValueKey('shot')), matchesGoldenFile('../../build/m1_shots/$shot.png'));
    }
  }

  test('loading time reads as Today / Tomorrow with the hour', () {
    final now = DateTime(2026, 12, 19, 10);
    expect(loadingWhen(DateTime(2026, 12, 19, 18).toIso8601String(), now: now), 'Today, 6 PM');
    expect(loadingWhen(DateTime(2026, 12, 20, 6, 30).toIso8601String(), now: now), 'Tomorrow, 6:30 AM');
    expect(loadingWhen(DateTime(2026, 12, 24).toIso8601String(), now: now), '24 Dec');
    expect(loadingWhen(null), 'Ready now');
  });

  testWidgets('load card shows truck, instant book and Book now', (tester) async {
    var taps = 0;
    await pump(
      tester,
      Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        appBar: AppBar(title: const Text('Find Loads')),
        body: Column(
          children: [
            VehicleFilterBar(filter: const VehicleFilter(bodies: {'CONTAINER'}), onChanged: (_) {}),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  LoadCardWidget(load: _load(), onTap: () {}, onBidTap: () => taps++),
                  LoadCardWidget(load: _load(price: null), onTap: () {}, onBidTap: () {}),
                ],
              ),
            ),
          ],
        ),
      ),
      shot: 'after_hub',
    );
    expect(find.text('Container · 19-22 ft'), findsNWidgets(2));
    expect(find.byKey(const ValueKey('instant-badge')), findsOneWidget);
    expect(find.text('Book now'), findsOneWidget);
    expect(find.text('Place bid'), findsOneWidget);
    expect(find.text('Open to bids'), findsOneWidget);
    expect(find.text('FMCG goods'), findsNWidgets(2));
    expect(find.text('50% advance'), findsNWidgets(2));
    await tester.tap(find.text('Book now'));
    expect(taps, 1);
  });

  testWidgets('vehicle chips toggle body types', (tester) async {
    VehicleFilter? got;
    await pump(tester, Scaffold(body: VehicleFilterBar(filter: const VehicleFilter(), onChanged: (f) => got = f)));
    await tester.tap(find.byKey(const ValueKey('vehicle-chip-CONTAINER')));
    expect(got!.bodies, {'CONTAINER'});
    await tester.tap(find.byKey(const ValueKey('vehicle-chip-all')));
    expect(got!.isEmpty, isTrue);
  });

  testWidgets('load detail shows the payment breakup and books at the asking rate', (tester) async {
    final service = _FakeService();
    await pump(tester, LoadDetailScreen(load: _load(), service: service), shot: 'after_detail', height: 1400);
    expect(find.byKey(const ValueKey('price-breakup-card')), findsOneWidget);
    expect(find.text('Book instantly at this rate'), findsOneWidget);
    expect(find.text('Platform fee ₹1,000'), findsOneWidget);

    // Going below the asking rate turns it into an offer the poster reviews.
    await tester.tap(find.byKey(const ValueKey('bid-minus')));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Not the posted rate: the poster will accept, counter or reject'), findsOneWidget);
    expect(find.text('Send offer ₹41,900'), findsOneWidget);
    expect(service.breakupAmounts.last, 41900);
    // Going above the asking rate is also only an offer: it never books by itself.
    await tester.tap(find.byKey(const ValueKey('bid-plus')));
    await tester.tap(find.byKey(const ValueKey('bid-plus')));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Send offer ₹42,100'), findsOneWidget);
    if (shots) {
      await expectLater(find.byKey(const ValueKey('shot')), matchesGoldenFile('../../build/m1_shots/offer_above_asking.png'));
    }
    expect(find.text('Book instantly at this rate'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('bid-minus')));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Book at ₹42,000'), findsOneWidget);

    await tester.drag(find.byKey(const ValueKey('swipe-knob')), const Offset(400, 0));
    await tester.pumpAndSettle();
    expect(service.sentOffer!.offeredAmount, 42000);
    expect(service.sentOffer!.listingId, 7);
    expect(find.text('Load booked'), findsOneWidget);
  });

  testWidgets('fixed-price load has no -/+ and only books at the posted price', (tester) async {
    final service = _FakeService()..fixedPrice = true;
    await pump(tester, LoadDetailScreen(load: _load(fixed: true), service: service), shot: 'fixed_price_detail', height: 1400);
    expect(find.byKey(const ValueKey('bid-minus')), findsNothing);
    expect(find.byKey(const ValueKey('bid-plus')), findsNothing);
    expect(find.text('Fixed price: book instantly at this rate'), findsOneWidget);
    expect(find.text('Book at ₹42,000'), findsOneWidget);
  });

  testWidgets('own load shows Edit instead of the bid bar', (tester) async {
    await pump(tester, LoadDetailScreen(load: _load(own: true), service: _FakeService()), height: 1600);
    expect(find.byKey(const ValueKey('bid-swipe')), findsNothing);
    expect(find.text('Edit Post'), findsOneWidget);
  });

  testWidgets('truck picker shows bodies and the lengths that fit', (tester) async {
    await pump(
      tester,
      const Scaffold(body: VehicleTypePicker(single: true, body: 'CONTAINER', length: 'L_19_22')),
      shot: 'after_truck_picker',
    );
    expect(find.byKey(const ValueKey('body-CONTAINER')), findsOneWidget);
    expect(find.byKey(const ValueKey('length-L_19_22')), findsOneWidget);
  });

  testWidgets('My Activity opens on Ongoing orders and swipes to Received', (tester) async {
    final hub = MarketplaceHubController(service: _ActivityService());
    hub.setTab(2);
    await pump(tester, MarketplaceHubScreen(hubController: hub), shot: 'activity_ongoing');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('activity-tab-ongoing')), findsOneWidget);
    // Ongoing shows booked orders from both sides; the pending request stays under Received.
    expect(find.text('Surat → Jaipur'), findsOneWidget);
    expect(find.text('Pune → Ahmedabad'), findsOneWidget);
    expect(find.text('Nagpur → Raipur'), findsNothing);

    await tester.drag(find.text('Surat → Jaipur'), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(hub.activitySubTabIndex.value, 1);
    expect(find.text('Nagpur → Raipur'), findsOneWidget);
    if (shots) {
      await expectLater(find.byKey(const ValueKey('shot')), matchesGoldenFile('../../build/m1_shots/activity_received.png'));
    }
  });
}
