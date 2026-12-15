import 'package:cargo_setu/document_designs/document_designs_screen.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const all = [
    OptionItem(code: 'QUOTATION', label: 'Quotation'),
    OptionItem(code: 'PACKING_LIST', label: 'Packing list', meta: {'for': ['PACKERS_MOVERS', 'BOTH']}),
    OptionItem(code: 'LR', label: 'LR / Bilty', meta: {'for': []}),
  ];

  List<String> codes(String? type) => designDocumentsFor(all, type).map((o) => o.code).toList();

  test('documents without "for" show for every business type', () {
    expect(codes('TRANSPORT'), ['QUOTATION', 'LR']);
  });

  test('documents with "for" show only for those business types', () {
    expect(codes('PACKERS_MOVERS'), ['QUOTATION', 'PACKING_LIST', 'LR']);
    expect(codes('BOTH'), ['QUOTATION', 'PACKING_LIST', 'LR']);
  });

  test('unknown business type shows everything', () {
    expect(codes(null), ['QUOTATION', 'PACKING_LIST', 'LR']);
  });
}
