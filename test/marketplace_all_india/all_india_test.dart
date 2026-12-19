import 'dart:io';

import 'package:cargo_setu/dashboard/dashboard.dart';
import 'package:cargo_setu/marketplace/models/truck_post_model.dart';
import 'package:cargo_setu/marketplace/screens/create_truck_post_screen.dart';
import 'package:cargo_setu/marketplace/widgets/truck_card_widget.dart';
import 'package:cargo_setu/routes/app_routes.dart';
import 'package:cargo_setu/vehicle_management/models/driver_model.dart';
import 'package:cargo_setu/vehicle_management/models/vehicle_model.dart';
import 'package:cargo_setu/vehicle_management/services/vehicle_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

/// SHOTS=1 flutter test test/marketplace_all_india --update-goldens writes screenshots to build/all_india_shots.
final bool shots = Platform.environment['SHOTS'] == '1';

class _NoFleet implements VehicleService {
  @override
  Future<List<VehicleModel>> getVehicles() async => [];
  @override
  Future<List<DriverModel>> getDrivers() async => [];
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

TruckPostModel _truck({bool allIndia = true}) => TruckPostModel(
      listingNumber: 'TK-20261219-0004',
      currentCity: 'Pune',
      currentState: 'Maharashtra',
      routeTo: allIndia ? null : 'Delhi',
      allIndia: allIndia,
      availableCapacity: 20,
      pricePerKm: 45,
    );

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (call) async => '/tmp/gs_all_india');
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

  Future<void> pump(WidgetTester tester, Widget screen, {String? shot, double height = 900}) async {
    tester.view.physicalSize = Size(412 * 2, height * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(GetMaterialApp(
      theme: ThemeData(fontFamily: 'Roboto', useMaterial3: true),
      getPages: [GetPage(name: AppRoutes.createTruckPost, page: () => const Scaffold(body: Text('truck form')))],
      home: RepaintBoundary(key: const ValueKey('shot'), child: screen),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    if (shots && shot != null) {
      await expectLater(find.byKey(const ValueKey('shot')), matchesGoldenFile('../../build/all_india_shots/$shot.png'));
    }
  }

  test('allIndia goes to and from the server', () {
    final json = _truck().toJson();
    expect(json['allIndia'], isTrue);
    expect(json.containsKey('routeTo'), isFalse);
    expect(TruckPostModel.fromJson({'currentCity': 'Pune', 'allIndia': true}).allIndia, isTrue);
    expect(TruckPostModel.fromJson({'currentCity': 'Pune'}).allIndia, isFalse);
  });

  testWidgets('home card opens the truck post form', (tester) async {
    await pump(
      tester,
      const Scaffold(body: Padding(padding: EdgeInsets.all(16), child: Column(children: [PostTruckCard()]))),
      shot: 'home_post_truck',
      height: 140,
    );
    expect(find.text('Truck empty? Post it'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('home-post-truck')));
    await tester.pumpAndSettle();
    expect(find.text('truck form'), findsOneWidget);
  });

  testWidgets('truck card says it goes anywhere in India', (tester) async {
    await pump(
      tester,
      Scaffold(
        body: ListView(padding: const EdgeInsets.all(16), children: [
          TruckCardWidget(truck: _truck(), onTap: () {}, onBookTap: () {}),
        ]),
      ),
      shot: 'truck_card_all_india',
      height: 500,
    );
    expect(find.byKey(const ValueKey('truck-all-india')), findsOneWidget);
    expect(find.text('Goes anywhere in India'), findsOneWidget);
  });

  testWidgets('All routes in India hides the destination and the fixed route price', (tester) async {
    await pump(tester, CreateTruckPostScreen(vehicleService: _NoFleet()), height: 2600);
    expect(find.text('Preferred Destination / Route To *'), findsOneWidget);
    expect(find.text('Fixed Price for this Route (₹)'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('all-india-switch')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Preferred Destination / Route To *'), findsNothing);
    expect(find.text('Fixed Price for this Route (₹)'), findsNothing);
    if (shots) {
      await expectLater(find.byKey(const ValueKey('shot')), matchesGoldenFile('../../build/all_india_shots/truck_form_all_india.png'));
    }
  });
}
