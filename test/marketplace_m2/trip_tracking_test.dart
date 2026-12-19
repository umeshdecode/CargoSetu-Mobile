import 'dart:async';
import 'dart:io';

import 'package:cargo_setu/marketplace/models/marketplace_trip_model.dart';
import 'package:cargo_setu/marketplace/services/marketplace_service.dart';
import 'package:cargo_setu/marketplace/tracking/driver_marketplace_trips.dart';
import 'package:cargo_setu/marketplace/tracking/trip_step_widgets.dart';
import 'package:cargo_setu/marketplace/tracking/trip_tracker.dart';
import 'package:cargo_setu/marketplace/tracking/trip_tracking_model.dart';
import 'package:cargo_setu/marketplace/tracking/trip_tracking_screen.dart';
import 'package:cargo_setu/network/api_request.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

/// SHOTS=1 flutter test test/marketplace_m2 --update-goldens  writes screenshots to build/m2_shots.
final bool shots = Platform.environment['SHOTS'] == '1';

class _NoApi implements ApiRequest {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

List<TripStepModel> _steps(int current, DateTime base) => [
      for (var i = 1; i <= 6; i++)
        TripStepModel(
          number: i,
          code: TripTrackingModel.stepCodes[i - 1],
          done: i < current,
          current: i == current,
          at: i <= current ? base.add(Duration(hours: i * 2)) : null,
        ),
    ];

TripTrackingModel _trip({int step = 4, bool shared = true, bool transporter = false, bool stale = false}) {
  final base = DateTime(2026, 12, 18, 9);
  return TripTrackingModel(
    tripId: 5,
    tripNumber: 'MT-0005',
    bookingId: 9,
    bookingNumber: 'BK-20261218-0009',
    status: 'IN_TRANSIT',
    step: step,
    steps: _steps(step, base),
    startCity: 'Pune',
    startAddress: 'Chakan MIDC, Pune',
    startLat: 18.52,
    startLng: 73.85,
    endCity: 'Ahmedabad',
    endAddress: 'Changodar, Ahmedabad',
    endLat: 23.02,
    endLng: 72.57,
    vehicleNumber: 'MH12AB4521',
    driverName: 'Ramesh Yadav',
    driverPhone: '+919876543210',
    locationShared: shared,
    lat: shared ? 20.0 : null,
    lng: shared ? 73.7 : null,
    minutesSinceLocation: shared ? 4 : null,
    locationStale: stale,
    transporterView: transporter,
  );
}

class _FakeService extends MarketplaceService {
  _FakeService(this.trip) : super(api: _NoApi());

  TripTrackingModel? trip;
  final List<TripEventModel> events = [];
  final List<String> driverSteps = [];
  final List<List<TrackPoint>> batches = [];
  bool keepTracking = true;
  bool failSend = false;

  @override
  Future<TripTrackingModel?> getTracking(int bookingId) async => trip;

  @override
  Future<bool> addTripEvent(int tripId, TripEventModel event) async {
    events.add(event);
    return true;
  }

  @override
  Future<List<TripTrackingModel>> getDriverMarketplaceTrips() async => trip == null ? [] : [trip!];

  @override
  Future<TripTrackingModel?> markDriverStep(int tripId, String step, {double? lat, double? lng}) async {
    driverSteps.add(step);
    return trip;
  }

  @override
  Future<({bool track, int step})?> sendDriverLocations(int tripId, List<TrackPoint> points) async {
    if (failSend) return null;
    batches.add(List.of(points));
    return (track: keepTracking, step: 4);
  }
}

/// Tracker without a location stream: the real one is tested on its own above.
class _FakeTracker extends TripTracker {
  _FakeTracker() : super(remember: false, positions: () => const Stream<TrackPoint>.empty());

  @override
  Future<bool> start(int id, {bool askPermission = true}) async {
    tripId.value = id;
    return true;
  }

  @override
  Future<void> stop({bool keepStored = false}) async => tripId.value = null;
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (call) async => '/tmp/gs_m2');
    await GetStorage.init();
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
  tearDown(Get.reset);

  Future<void> pump(WidgetTester tester, Widget screen, {String? shot, double height = 1300}) async {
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
      await expectLater(find.byKey(const ValueKey('shot')), matchesGoldenFile('../../build/m2_shots/$shot.png'));
    }
  }

  group('TripTracker', () {
    test('sends the first point at once, keeps points while offline, stops when the trip is done', () async {
      final service = _FakeService(null);
      final points = StreamController<TrackPoint>();
      final tracker = TripTracker(service: service, positions: () => points.stream, remember: false);

      expect(await tracker.start(5), isTrue);
      expect(tracker.isRunning, isTrue);
      points.add(TrackPoint(18.6, 73.9, DateTime.now()));
      await Future<void>.delayed(Duration.zero);
      expect(service.batches.length, 1);

      service.failSend = true;
      tracker.lastSentAt.value = null;
      points.add(TrackPoint(18.7, 73.9, DateTime.now()));
      await Future<void>.delayed(Duration.zero);
      expect(tracker.waiting.value, 1, reason: 'point kept for later');

      service.failSend = false;
      service.keepTracking = false;
      await tracker.flush();
      expect(service.batches.last.length, 1);
      expect(tracker.isRunning, isFalse, reason: 'server said the trip no longer needs tracking');
      await points.close();
    });
  });

  testWidgets('progress bar names the step', (tester) async {
    await pump(tester, const Scaffold(body: TripProgressBar(step: 4)));
    expect(find.text('In transit · step 4 of 6'), findsOneWidget);
  });

  testWidgets('shipper before loading: steps shown, tracking starts after loading', (tester) async {
    final service = _FakeService(_trip(step: 2, shared: false));
    await pump(tester, TripTrackingScreen(bookingId: 9, service: service, showMap: false), shot: 'shipper_before_loading');
    expect(find.text('Live tracking starts once loading is complete.'), findsOneWidget);
    expect(find.text('Reached loading point'), findsOneWidget);
    expect(find.byKey(const ValueKey('call-driver')), findsOneWidget);
    expect(find.byKey(const ValueKey('mark-next-step')), findsNothing);
  });

  testWidgets('transporter in transit: truck place, stale warning, mark next step', (tester) async {
    final service = _FakeService(_trip(step: 4, transporter: true, stale: true));
    await pump(
      tester,
      TripTrackingScreen(
        bookingId: 9,
        service: service,
        showMap: false,
        addressOf: (lat, lng) async => 'Nashik Highway, Sinnar, Maharashtra',
      ),
      shot: 'transporter_in_transit',
      height: 1500,
    );
    expect(find.text('Nashik Highway, Sinnar, Maharashtra'), findsOneWidget);
    expect(find.text('Updated 4 min ago'), findsOneWidget);
    expect(find.byKey(const ValueKey('stale-warning')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('mark-next-step')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(service.events.single.eventType, 'REACHED_DESTINATION');
  });

  testWidgets('driver marks loading done by swiping and shares location', (tester) async {
    final service = _FakeService(_trip(step: 2, transporter: true));
    final tracker = _FakeTracker();
    await pump(
      tester,
      Scaffold(
        appBar: AppBar(title: const Text('My Trip')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [DriverMarketplaceTrips(service: service, tracker: tracker, currentPosition: () async => null)],
        ),
      ),
      shot: 'driver_trip',
      height: 1100,
    );
    expect(tracker.tripId.value, 5);
    expect(find.byKey(const ValueKey('tracking-banner')), findsOneWidget);
    expect(find.text('Loading done'), findsOneWidget);
    await tester.drag(find.byKey(const ValueKey('swipe-knob')), const Offset(400, 0));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(service.driverSteps, ['LOADING_COMPLETED']);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
