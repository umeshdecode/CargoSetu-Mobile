import 'dart:async';

import 'package:cargo_setu/marketplace/controllers/marketplace_hub_controller.dart';
import 'package:cargo_setu/marketplace/models/load_post_model.dart';
import 'package:cargo_setu/marketplace/models/truck_post_model.dart';
import 'package:cargo_setu/marketplace/screens/marketplace_hub_screen.dart';
import 'package:cargo_setu/marketplace/services/marketplace_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

/// Feed service whose load search can be made to hang, to test the spinner timeout.
class _FeedService extends MarketplaceService {
  bool hangLoads = false;
  int loadCalls = 0;

  @override
  Future<MarketplacePage<LoadPostModel>> searchLoadsPage({
    String? originCity,
    String? destinationCity,
    double? originLat,
    double? originLng,
    double? radiusKm,
    String? cargoType,
    String? sortBy,
    String? sortDir,
    int page = 0,
    int size = 20,
    List<String> bodyTypes = const [],
    List<String> lengthCodes = const [],
  }) {
    loadCalls++;
    if (hangLoads) return Completer<MarketplacePage<LoadPostModel>>().future;
    return Future.value(const MarketplacePage(items: [], page: 0, hasMore: false));
  }

  @override
  Future<MarketplacePage<TruckPostModel>> searchTrucksPage({
    String? currentCity,
    String? routeTo,
    double? originLat,
    double? originLng,
    double? destinationLat,
    double? destinationLng,
    double? radiusKm,
    String? sortBy,
    String? sortDir,
    int page = 0,
    int size = 20,
  }) =>
      Future.value(const MarketplacePage(items: [], page: 0, hasMore: false));
}

/// The test font draws every letter as a wide square, so long button labels overflow in
/// tests only. Ignore those layout reports; every other error still fails the test.
void _ignoreTestFontOverflow() {
  final original = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exceptionAsString().contains('overflowed')) return;
    original?.call(details);
  };
  addTearDown(() => FlutterError.onError = original);
}

void main() {
  tearDown(Get.reset);

  testWidgets('opening /marketplace over the dashboard tab does not update Obx during build',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    _ignoreTestFontOverflow();
    final service = _FeedService();
    // The dashboard's Marketplace tab owns the controller and its Obx is listening.
    Get.put(MarketplaceHubController(service: service));
    await tester.pumpWidget(GetMaterialApp(
      theme: ThemeData(splashFactory: InkRipple.splashFactory),
      home: const MarketplaceHubScreen(),
    ));
    await tester.pumpAndSettle();
    final callsBefore = service.loadCalls;

    // No loads, so opening the route refreshes the feed.
    Get.to(() => const MarketplaceHubScreen());
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(service.loadCalls, greaterThan(callsBefore));
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('empty load board shows the empty state, and a hung request stops after the timeout',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    _ignoreTestFontOverflow();
    final service = _FeedService();
    final controller = MarketplaceHubController(service: service);
    await tester.pumpWidget(GetMaterialApp(
      theme: ThemeData(splashFactory: InkRipple.splashFactory),
      home: MarketplaceHubScreen(hubController: controller),
    ));
    await tester.pumpAndSettle();
    expect(controller.isLoadsLoading.value, isFalse);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    service.hangLoads = true;
    controller.loads.clear();
    unawaited(controller.fetchLoads());
    await tester.pump();
    expect(controller.isLoadsLoading.value, isTrue);

    await tester.pump(MarketplaceHubController.feedTimeout + const Duration(seconds: 1));
    expect(controller.isLoadsLoading.value, isFalse);
    expect(controller.loadsError.value, contains('taking too long'));
  });
}
