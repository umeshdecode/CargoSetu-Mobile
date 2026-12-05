import 'package:cargo_setu/company/widgets/company_form_widget.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

Finder fieldWithHint(String hint) => find.byWidgetPredicate(
    (w) => w is TextField && w.decoration?.hintText == hint);

void main() {
  setUp(() {
    final o = OptionController.to;
    o.lists[OptionLists.businessType] = const [
      OptionItem(code: 'PACKERS_MOVERS', label: 'Packers & Movers', isDefault: true, meta: {'gta': false}),
    ];
    o.lists[OptionLists.gstRegType] = const [
      OptionItem(code: 'UNREGISTERED', label: 'Not registered', isDefault: true, meta: {'requiresGstin': false}),
    ];
    o.lists[OptionLists.gtaTaxMode] = const [OptionItem(code: 'RCM', label: 'RCM', isDefault: true)];
    o.lists[OptionLists.brandColor] = const [OptionItem(code: '#2563EB', label: 'Blue', isDefault: true)];
    o.lists[OptionLists.countryDialCode] = const [
      OptionItem(code: '+91', label: 'India', isDefault: true, meta: {'digits': 10, 'iso': 'IN'}),
    ];
  });

  Future<ScrollController> pumpWizard(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final scroll = ScrollController();
    await tester.pumpWidget(GetMaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          controller: scroll,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: CompanyFormWidget(isSubmitting: false, onSubmit: (_, _, _) async {}),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    return scroll;
  }

  testWidgets('legal name follows company name when the box is ticked', (tester) async {
    await pumpWizard(tester);
    await tester.tap(find.text('Packers & Movers'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    await tester.enterText(fieldWithHint('e.g. Setu Logistics Pvt Ltd'), 'Setu Movers');
    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();
    final legal = fieldWithHint('Name exactly as on PAN / GST certificate');
    expect(tester.widget<TextField>(legal).controller!.text, 'Setu Movers');

    await tester.enterText(fieldWithHint('e.g. Setu Logistics Pvt Ltd'), 'Setu Packers');
    await tester.pump();
    expect(tester.widget<TextField>(legal).controller!.text, 'Setu Packers');
  });

  testWidgets('next step opens at the top (contact details)', (tester) async {
    final scroll = await pumpWizard(tester);
    await tester.tap(find.text('Packers & Movers'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    await tester.enterText(fieldWithHint('e.g. Setu Logistics Pvt Ltd'), 'Setu Movers');
    await tester.enterText(fieldWithHint('official@company.com'), 'ops@setu.in');
    await tester.ensureVisible(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(scroll.offset, greaterThan(0));

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(scroll.offset, 0);
    expect(find.text('Contact Details'), findsOneWidget);
    expect(find.text('Branch Name'), findsNothing);
    expect(fieldWithHint('e.g. Head Office, Ahmedabad'), findsOneWidget);
  });
}
