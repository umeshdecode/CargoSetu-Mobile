import 'package:cargo_setu/auth/login_controller.dart';
import 'package:cargo_setu/auth/login_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    // GetStorage needs path_provider; answer it with a temp folder.
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async => '/tmp/gs');
    await GetStorage.init();
  });

  tearDown(Get.reset);

  testWidgets('opening login again while it shows keeps a working controller', (tester) async {
    await tester.pumpWidget(GetMaterialApp(
      initialRoute: '/login',
      getPages: [
        GetPage(name: '/login', page: () => const LoginScreen()),
        GetPage(name: '/home', page: () => const SizedBox()),
      ],
    ));
    await tester.pumpAndSettle();
    final first = Get.find<LoginController>();

    // What a session-expiry redirect does when login is already on screen.
    Get.offAllNamed('/login');
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(Get.isRegistered<LoginController>(), isTrue);
    expect(identical(Get.find<LoginController>(), first), isFalse);

    // Leaving login removes its controller.
    Get.offAllNamed('/home');
    await tester.pumpAndSettle();
    expect(Get.isRegistered<LoginController>(), isFalse);
  });
}
