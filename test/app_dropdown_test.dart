import 'package:cargo_setu/customer/models/customer_model.dart';
import 'package:cargo_setu/widgets/app_dropdown.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('dropdown item search matches label, subtitle and every typed word', () {
    const item = AppDropdownItem(value: 1, label: 'Ramesh Kumar', subtitle: '9876543210', searchText: 'DRV-7');
    expect(item.matches(''), isTrue);
    expect(item.matches('ramesh'), isTrue);
    expect(item.matches('kumar ram'), isTrue);
    expect(item.matches('98765'), isTrue);
    expect(item.matches('drv-7'), isTrue);
    expect(item.matches('suresh'), isFalse);
  });

  test('old DropdownMenuItems convert and drop duplicates', () {
    final items = appItemsFromMenuItems<String>(const [
      DropdownMenuItem(value: 'A', child: Text('Alpha')),
      DropdownMenuItem(value: 'A', child: Text('Alpha again')),
      DropdownMenuItem(value: 'B', child: Icon(Icons.add)),
    ]);
    expect(items.map((i) => i.label), ['Alpha', 'B']);
  });

  testWidgets('long lists open a searchable sheet and return the pick', (tester) async {
    String? picked;
    final states = ['Gujarat', 'Rajasthan', 'Maharashtra', 'Delhi', 'Goa', 'Bihar', 'Assam', 'Kerala', 'Punjab'];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: StatefulBuilder(
          builder: (_, set) => AppDropdown<String>(
            label: 'State',
            value: picked,
            items: [for (final s in states) AppDropdownItem(value: s, label: s)],
            onChanged: (v) => set(() => picked = v),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('Select'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget, reason: 'search box for 9 items');
    await tester.enterText(find.byType(TextField), 'raj');
    await tester.pumpAndSettle();
    expect(find.text('Gujarat'), findsNothing);
    await tester.tap(find.text('Rajasthan'));
    await tester.pumpAndSettle();
    expect(picked, 'Rajasthan');
    expect(find.text('Rajasthan'), findsOneWidget);
  });

  test('shifting area and country survive a JSON round trip', () {
    final s = Shifting.fromJson({
      'shiftFromCity': 'Jaipur',
      'fromArea': 'Malviya Nagar',
      'fromCountry': 'India',
      'shiftToCity': 'Dubai',
      'toArea': 'Deira',
      'toCountry': 'United Arab Emirates',
      'toState': 'Dubai',
    });
    final item = CustomerShiftingItem.fromShifting(s);
    expect(item.fromAreaCtrl.text, 'Malviya Nagar');
    expect(item.toCountry.value, 'United Arab Emirates');
    final json = item.toShiftingModel().toJson();
    expect(json['fromArea'], 'Malviya Nagar');
    expect(json['toArea'], 'Deira');
    expect(json['toCountry'], 'United Arab Emirates');
    expect(json['toState'], 'Dubai', reason: 'outside India the typed state is kept');
    expect(CustomerShiftingItem.isIndia(''), isTrue);
    expect(CustomerShiftingItem.isIndia('UAE'), isFalse);
  });
}
