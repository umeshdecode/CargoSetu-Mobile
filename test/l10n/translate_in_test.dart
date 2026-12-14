import 'package:cargo_setu/l10n/translate_in.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('customer texts follow the customer language', () {
    const text = 'Delivery receipt @no for LR @lr';
    expect(text.trParamsIn('EN', {'no': 'DR-1', 'lr': '42'}), 'Delivery receipt DR-1 for LR 42');
    final hindi = text.trParamsIn('HI', {'no': 'DR-1', 'lr': '42'});
    expect(hindi, contains('DR-1'));
    expect(hindi, isNot(contains('Delivery receipt')));
  });
}
