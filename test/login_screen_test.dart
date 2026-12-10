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

  testWidgets('OTP tab shows resend countdown and change number', (tester) async {
    await tester.pumpWidget(GetMaterialApp(
      initialRoute: '/login',
      getPages: [GetPage(name: '/login', page: () => const LoginScreen())],
    ));
    await tester.pumpAndSettle();
    expect(find.text('SEND OTP'), findsOneWidget);

    final c = Get.find<LoginController>();
    c.otpSent.value = true;
    c.otpSentTo.value = 'OTP sent to ******3210.';
    c.resendIn.value = 42;
    await tester.pump();
    expect(find.text('RESEND OTP IN 42s'), findsOneWidget);
    expect(find.text('OTP sent to ******3210.'), findsOneWidget);
    expect(find.text('VERIFY & LOGIN'), findsOneWidget);

    await tester.tap(find.text('Change number'));
    await tester.pump();
    expect(c.otpSent.value, isFalse);
    expect(find.text('VERIFY & LOGIN'), findsNothing);
    c.resendIn.value = 0;
  });
}
