import 'package:cargo_setu/options/option_item.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses option with meta', () {
    final o = OptionItem.fromJson({
      'code': 'TRANSPORT',
      'label': 'Transport / Fleet (GTA)',
      'icon': 'local_shipping',
      'isDefault': false,
      'meta': {'gta': true, 'modules': ['LR']},
    });
    expect(o.code, 'TRANSPORT');
    expect(o.metaBool('gta'), isTrue);
    expect(o.metaBool('requiresGstin', fallback: true), isTrue);
  });

  test('handles missing meta', () {
    final o = OptionItem.fromJson({'code': '#1E3A8A', 'label': 'Navy', 'meta': null});
    expect(o.meta, isEmpty);
    expect(o.metaString('hex'), isNull);
  });
}
