import 'package:cargo_setu/customer/models/customer_model.dart';
import 'package:cargo_setu/customer/widgets/shifting_form_section.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The pickup/drop city fields used to lose focus (and the keyboard) on every rebuild,
/// such as the one the keyboard itself causes, so they could not be typed into.
void main() {
  setUp(() {
    OptionController.to.lists[OptionLists.indianState] = const [OptionItem(code: '24', label: 'Gujarat')];
  });

  testWidgets('pickup city keeps focus and text across rebuilds', (tester) async {
    final shifting = CustomerShiftingItem();
    late StateSetter rebuild;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: StatefulBuilder(builder: (context, setState) {
          rebuild = setState;
          return SingleChildScrollView(
            child: ShiftingDetailsSection(shifting: shifting, index: 0, types: const ['Household']),
          );
        }),
      ),
    ));

    final fromCity = find.byType(TextField).first;
    await tester.tap(fromCity);
    await tester.pump();
    final editable = find.descendant(of: fromCity, matching: find.byType(EditableText));
    expect(tester.widget<EditableText>(editable).focusNode.hasFocus, isTrue);

    rebuild(() {});
    await tester.pump();

    expect(tester.widget<EditableText>(find.descendant(of: find.byType(TextField).first, matching: find.byType(EditableText))).focusNode.hasFocus, isTrue);

    await tester.enterText(find.byType(TextField).first, 'Jaipur');
    rebuild(() {});
    await tester.pump();
    expect(shifting.shiftFromCityCtrl.text, 'Jaipur');
    expect(tester.widget<EditableText>(find.descendant(of: find.byType(TextField).first, matching: find.byType(EditableText))).focusNode.hasFocus, isTrue);
  });
}
