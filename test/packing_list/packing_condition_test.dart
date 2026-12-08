import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/packing_list/controllers/packing_list_controller.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const options = [
    OptionItem(code: 'GOOD', label: 'Good', isDefault: true),
    OptionItem(code: 'MINOR_SCRATCH', label: 'Minor scratch'),
    OptionItem(code: 'DAMAGED', label: 'Damaged'),
  ];

  test('matches a stored code', () {
    expect(PackingListController.matchCondition(options, 'MINOR_SCRATCH')?.label, 'Minor scratch');
  });

  test('matches a label stored by older app versions, any case', () {
    expect(PackingListController.matchCondition(options, 'Minor Scratch')?.code, 'MINOR_SCRATCH');
    expect(PackingListController.matchCondition(options, ' damaged ')?.code, 'DAMAGED');
  });

  test('unknown or empty values match nothing', () {
    expect(PackingListController.matchCondition(options, 'Dusty'), isNull);
    expect(PackingListController.matchCondition(options, ''), isNull);
    expect(PackingListController.matchCondition(options, null), isNull);
  });
}
