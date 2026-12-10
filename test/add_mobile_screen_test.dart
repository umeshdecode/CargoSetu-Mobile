import 'package:cargo_setu/auth/add_mobile_screen.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async => '/tmp/gs');
    await GetStorage.init();
  });

  tearDown(Get.reset);

  testWidgets('after Google sign-up: asks for a number, cannot go back, offers log out', (tester) async {
    Get.put(OptionController());
    await tester.pumpWidget(const GetMaterialApp(home: AddMobileScreen()));
    await tester.pump();
    expect(find.text('Your mobile number'), findsOneWidget);
    expect(find.text('SEND OTP'), findsOneWidget);
    expect(find.text('Log out'), findsOneWidget);
    expect(find.byKey(const Key('add-mobile-otp')), findsNothing);
    expect(find.byType(BackButton), findsNothing);
    // Let the dial-code request time out.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 2));
  });

  testWidgets('from profile: shows the duplicate message and a back button', (tester) async {
    Get.put(OptionController());
    await tester.pumpWidget(GetMaterialApp(
      home: const Scaffold(body: Text('profile')),
      getPages: [GetPage(name: '/m', page: () => const AddMobileScreen(afterSignIn: false, message: 'dup'))],
    ));
    Get.toNamed('/m');
    await tester.pumpAndSettle();
    expect(find.text('dup'), findsOneWidget);
    expect(find.text('Log out'), findsNothing);
    expect(find.byType(BackButton), findsOneWidget);
  });
}
