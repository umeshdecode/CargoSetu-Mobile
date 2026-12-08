import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/quotation/screens/quotation_builder_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'quotation_test.dart' show FakeQuotationApi;

void main() {
  setUp(() {
    final options = OptionController.to;
    for (final list in OptionLists.quotation) {
      options.lists[list] = const [];
    }
    options.lists[OptionLists.rateBasis] = const [OptionItem(code: 'LUMP_SUM', label: 'Lump sum', isDefault: true)];
    options.lists[OptionLists.gstRate] = const [
      OptionItem(code: '0', label: '0%'),
      OptionItem(code: '5', label: '5%'),
      OptionItem(code: '18', label: '18%', isDefault: true),
    ];
    options.lists[OptionLists.gstMode] = const [
      OptionItem(code: 'PER_CHARGE', label: 'Different GST for each charge', isDefault: true, meta: {'common': false}),
      OptionItem(code: 'COMMON', label: 'Same GST on all charges', meta: {'common': true}),
    ];
  });

  tearDown(Get.reset);

  testWidgets('adding a custom charge closes the dialog without errors', (tester) async {
    tester.view.physicalSize = const Size(1600, 5000);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(GetMaterialApp(home: QuotationBuilderScreen(customerId: 5, quoteType: 'MOVE', api: FakeQuotationApi())));
    await tester.pumpAndSettle();
    expect(find.text('How should GST be added?'), findsOneWidget);

    await tester.tap(find.byTooltip('Add charge'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Custom charge…'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Toll tax');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Toll tax'), findsOneWidget);
  });

  testWidgets('a rate of 0 shows an empty box so typing 500 gives 500', (tester) async {
    tester.view.physicalSize = const Size(1600, 5000);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(GetMaterialApp(home: QuotationBuilderScreen(customerId: 5, quoteType: 'MOVE', api: FakeQuotationApi())));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Add charge'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Packing'));
    await tester.pumpAndSettle();
    // Packing has a default rate of 2500; Qty 1. Find a rate field holding nothing but showing the 0 hint.
    final rateFields = find.byWidgetPredicate((w) => w is TextField && w.decoration?.hintText == '0' && w.controller!.text.isEmpty);
    expect(rateFields, findsWidgets);
    await tester.enterText(rateFields.first, '500');
    await tester.pump();
    expect(find.text('500'), findsWidgets);
  });
}
