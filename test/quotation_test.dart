import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/packing_list/models/packing_item_model.dart';
import 'package:cargo_setu/quotation/controllers/quotation_builder_controller.dart';
import 'package:cargo_setu/quotation/models/quotation_model.dart';
import 'package:cargo_setu/quotation/services/quotation_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

/// Stands in for the server: prefill returns one draft line, calculate charges 18% GST.
class FakeQuotationApi extends QuotationApi {
  int calculateCalls = 0;
  QuotationModel? lastSaved;

  @override
  Future<QuotationModel> prefill({int? shiftingId, int? customerId, String? type}) async => QuotationModel(
        quoteType: type ?? 'MOVE',
        customerId: 5,
        customerName: 'Ravi',
        shiftingId: shiftingId,
        quoteDate: DateTime(2026, 12, 5),
        validTill: DateTime(2026, 12, 12),
        lines: [QuotationLine(chargeCode: 'TRANSPORT', description: 'Transport', rate: 10000, gstRate: 5)],
      );

  @override
  Future<List<ChargeHead>> chargeHeads() async => [
        ChargeHead(code: 'TRANSPORT', label: 'Transport', gstRate: 5, rateBasis: 'LUMP_SUM', types: ['MOVE', 'FREIGHT']),
        ChargeHead(code: 'PACKING', label: 'Packing', sacCode: '998542', gstRate: 18, rateBasis: 'LUMP_SUM', defaultRate: 2500, types: ['MOVE']),
        ChargeHead(code: 'DETENTION', label: 'Detention', gstRate: 18, types: ['FREIGHT']),
        ChargeHead(code: 'STORAGE', label: 'Storage', gstRate: 18, isActive: false, types: ['MOVE']),
      ];

  @override
  Future<QuotationModel> calculate(QuotationModel q) async {
    calculateCalls++;
    final lines = q.lines.map((l) {
      final amount = l.quantity * l.rate;
      return QuotationLine(
        description: l.description,
        amount: amount,
        taxableValue: amount,
        cgst: amount * l.gstRate / 200,
        sgst: amount * l.gstRate / 200,
      );
    }).toList();
    final sub = lines.fold<double>(0, (s, l) => s + l.amount);
    final tax = lines.fold<double>(0, (s, l) => s + l.cgst + l.sgst);
    return QuotationModel(
      lines: lines,
      subtotal: sub,
      taxableTotal: sub,
      cgst: tax / 2,
      sgst: tax / 2,
      grandTotal: sub + tax,
      taxMode: 'INTRA',
    );
  }

  @override
  Future<QuotationModel> save(QuotationModel q) async {
    lastSaved = q;
    return QuotationModel.fromJson({...q.toJson(), 'uuid': 'u-1', 'displayNo': 'Draft', 'status': 'DRAFT'});
  }
}

void main() {
  setUp(() {
    final options = OptionController.to;
    for (final list in OptionLists.quotation) {
      options.lists[list] = const [];
    }
    options.lists[OptionLists.rateBasis] = const [
      OptionItem(code: 'LUMP_SUM', label: 'Lump sum', isDefault: true),
      OptionItem(code: 'PERCENT', label: 'Percent of declared value', meta: {'percentOfDeclared': true}),
    ];
    options.lists[OptionLists.gstMode] = const [
      OptionItem(code: 'PER_CHARGE', label: 'Different GST for each charge', isDefault: true, meta: {'common': false}),
      OptionItem(code: 'COMMON', label: 'Same GST on all charges', meta: {'common': true}),
    ];
    options.lists[OptionLists.gstRate] = const [
      OptionItem(code: '5', label: '5%'),
      OptionItem(code: '18', label: '18%', isDefault: true),
    ];
  });

  tearDown(Get.reset);

  test('quotation survives a JSON round trip with lines, totals and revisions', () {
    final q = QuotationModel.fromJson({
      'uuid': 'abc',
      'quotationNo': 'QTN/26-27/0001-R1',
      'displayNo': 'QTN/26-27/0001-R1',
      'revisionNo': 1,
      'quoteType': 'FREIGHT',
      'customerId': 9,
      'status': 'SENT',
      'editable': false,
      'quoteDate': '2026-12-05',
      'validTill': '2026-12-12',
      'declaredValue': 250000,
      'grandTotal': '12390.00',
      'cgst': 295,
      'lines': [
        {'lineId': 3, 'chargeCode': 'FREIGHT', 'description': 'Freight', 'quantity': 1, 'rate': 11800, 'gstRate': 5, 'amount': 11800},
      ],
      'revisions': [
        {'uuid': 'r0', 'displayNo': 'QTN/26-27/0001', 'revisionNo': 0, 'status': 'SUPERSEDED', 'grandTotal': 13000},
        {'uuid': 'abc', 'displayNo': 'QTN/26-27/0001-R1', 'revisionNo': 1, 'status': 'SENT', 'grandTotal': 12390},
      ],
    });
    expect(q.grandTotal, 12390);
    expect(q.editable, isFalse);
    expect(q.canAccept, isTrue);
    expect(q.canRevise, isTrue);
    expect(q.canReject, isTrue);
    expect(q.revisions, hasLength(2));
    final json = q.toJson();
    expect(json['quoteDate'], '2026-12-05');
    expect(json['validTill'], '2026-12-12');
    expect((json['lines'] as List).single, containsPair('lineId', 3));
    expect((json['lines'] as List).single, containsPair('sortOrder', 0));
    // Totals are the server's, never sent back.
    expect(json.containsKey('grandTotal'), isFalse);
  });

  test('status rules: drafts are only edited, accepted quotes are closed', () {
    expect(QuotationModel(status: 'DRAFT').canRevise, isFalse);
    expect(QuotationModel(status: 'EXPIRED').canAccept, isTrue);
    expect(QuotationModel(status: 'EXPIRED').canReject, isFalse);
    expect(QuotationModel(status: 'ACCEPTED').canRevise, isFalse);
    expect(QuotationModel(status: 'REJECTED').canRevise, isTrue);
  });

  test('builder loads a prefill and recalculates after edits', () async {
    final api = FakeQuotationApi();
    final c = QuotationBuilderController(shiftingId: 11, quoteType: 'MOVE', api: api, calcDelay: Duration.zero);
    await c.load();
    expect(c.loadError.value, isNull);
    expect(c.quotation.value!.lines, hasLength(1));

    // Only active heads of this type that are not on the quote yet.
    expect(c.addableHeads.map((h) => h.code), ['PACKING']);

    c.addLine(c.addableHeads.single);
    expect(c.quotation.value!.lines.last.rate, 2500);
    expect(c.quotation.value!.lines.last.sacCode, '998542');
    await c.calculateNow();
    expect(api.calculateCalls, 1);
    expect(c.quotation.value!.subtotal, 12500);
    expect(c.quotation.value!.grandTotal, 12500 + 500 + 450);
    expect(c.quotation.value!.lines.last.amount, 2500);

    c.updateLine(1, (l) => l.quantity = 2);
    await c.calculateNow();
    expect(c.quotation.value!.subtotal, 15000);
  });

  test('custom lines start at the option lists\' defaults', () async {
    final c = QuotationBuilderController(customerId: 5, quoteType: 'FREIGHT', api: FakeQuotationApi(), calcDelay: Duration.zero);
    await c.load();
    c.addCustomLine('Toll');
    final l = c.quotation.value!.lines.last;
    expect(l.rateBasis, 'LUMP_SUM');
    expect(l.gstRate, 18);
    expect(l.chargeCode, isNull);
  });

  test('discount percent and amount are exclusive', () async {
    final c = QuotationBuilderController(shiftingId: 1, api: FakeQuotationApi(), calcDelay: const Duration(hours: 1));
    await c.load();
    c.setDiscount(percent: 10, amount: 500);
    expect(c.quotation.value!.discountPercent, 10);
    expect(c.quotation.value!.discountAmount, isNull);
    c.setDiscount(percent: 0, amount: 500);
    expect(c.quotation.value!.discountPercent, isNull);
    expect(c.quotation.value!.discountAmount, 500);
    c.onClose();
  });

  test('save is refused with no charges or a blank description', () async {
    final api = FakeQuotationApi();
    final c = QuotationBuilderController(shiftingId: 1, api: api, calcDelay: const Duration(hours: 1));
    await c.load();
    c.quotation.value!.lines.first.description = '  ';
    expect(await c.save(), isNull);
    expect(c.calcError.value, contains('description'));
    c.removeLine(0);
    expect(await c.save(), isNull);
    expect(c.calcError.value, contains('at least one'));
    expect(api.lastSaved, isNull);

    c.addCustomLine('Packing');
    final saved = await c.save();
    expect(saved?.uuid, 'u-1');
    expect(api.lastSaved!.lines.single.description, 'Packing');
    c.onClose();
  });

  test('packing items carry survey fields to the server', () {
    final item = PackingItemModel.fromJson({
      'shiftId': 4,
      'itemName': 'Sofa',
      'itemType': 'SOFA_3',
      'quantity': 2,
      'declaredValue': 15000,
    });
    expect(item.quantity, 2);
    final json = item.toJson();
    expect(json['itemType'], 'SOFA_3');
    expect(json['declaredValue'], 15000);
    final cleared = item.copyWith(clearItemType: true, clearDeclaredValue: true);
    expect(cleared.itemType, isNull);
    expect(cleared.declaredValue, isNull);
    expect(PackingItemModel.fromJson({'shiftId': 1, 'itemName': 'Box'}).quantity, 1);
  });

  test('GST choice: one rate for all, back to each charge head rate, and charges left out', () async {
    final c = QuotationBuilderController(shiftingId: 1, api: FakeQuotationApi(), calcDelay: const Duration(hours: 1));
    await c.load();
    expect(c.gstModeCode, 'PER_CHARGE');
    expect(c.commonGst, isFalse);

    c.setGstMode('COMMON');
    expect(c.commonGst, isTrue);
    expect(c.quotation.value!.commonGstRate, 18); // the GST_RATE default
    c.setCommonGstRate(5);

    c.quotation.value!.lines.first.gstRate = 18; // as the server saves it in common mode
    c.setGstMode('PER_CHARGE');
    expect(c.quotation.value!.lines.first.gstRate, 5); // TRANSPORT head's own rate

    c.setGstApplicable(0, false);
    final json = c.quotation.value!.toJson();
    expect(json['gstMode'], 'PER_CHARGE');
    expect((json['lines'] as List).first, containsPair('gstApplicable', false));
    expect(QuotationLine.fromJson({'description': 'x'}).gstApplicable, isTrue);
  });
}
