import 'package:cargo_setu/util/close_screen.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

/// The LR form showed "LR saved" and then called Get.back(). With a snackbar open, GetX 4
/// closes only the snackbar, so the form never closed. closeScreen() must pop regardless.
void main() {
  Future<String?> openFormAndSave(WidgetTester tester, void Function(String) close) async {
    String? result;
    await tester.pumpWidget(GetMaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (_) => TextButton(
            onPressed: () async {
              result = await Get.to<String>(() => Scaffold(
                    body: TextButton(
                      onPressed: () {
                        AppSnackbar.success('LR saved');
                        close('saved-lr');
                      },
                      child: const Text('Save'),
                    ),
                  ));
            },
            child: const Text('Open form'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('Open form'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    return result;
  }

  tearDown(Get.reset);

  testWidgets('Get.back after a snackbar leaves the form open (the bug)', (tester) async {
    final result = await openFormAndSave(tester, (r) => Get.back(result: r));
    expect(find.text('Save'), findsOneWidget);
    expect(result, isNull);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
  });

  testWidgets('closeScreen closes the form even with a snackbar showing', (tester) async {
    final result = await openFormAndSave(tester, (r) => closeScreen(r));
    expect(find.text('Save'), findsNothing);
    expect(find.text('Open form'), findsOneWidget);
    expect(result, 'saved-lr');
    expect(find.text('LR saved'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
  });
}
