import 'package:cargo_setu/invoice/models/invoice_model.dart';
import 'package:cargo_setu/invoice/screens/invoice_detail_screen.dart';
import 'package:cargo_setu/invoice/screens/invoice_editor_screen.dart';
import 'package:cargo_setu/invoice/screens/record_payment_screen.dart';
import 'package:cargo_setu/invoice/services/invoice_api.dart';
import 'package:cargo_setu/lr/models/lr_model.dart' show LrParty;
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

/// In-memory stand-in for the /invoice and /payment endpoints.
class FakeInvoiceApi extends InvoiceApi {
  final Map<String, InvoiceModel> invoices = {};
  final List<bool> issueCalls = [];
  final List<PaymentModel> recorded = [];
  int calculations = 0;
  List<String> warnings = [];

  InvoiceModel draft({String uuid = 'inv-1'}) => InvoiceModel(
        invoiceId: 1,
        uuid: uuid,
        docKind: 'TAX_INVOICE',
        invoiceDate: DateTime(2026, 12, 12),
        customerId: 9,
        billTo: LrParty(customerId: 9, name: 'Acme Steels', stateCode: '27', gstin: '27AACCA1234F1Z5', phone: '9822011224'),
        lines: [InvoiceLine(chargeCode: 'FREIGHT', description: 'Freight', sacCode: '996791', rate: 30000, gstRate: 5, amount: 30000)],
        subtotal: 30000,
        taxableTotal: 30000,
        cgst: 750,
        sgst: 750,
        grandTotal: 31500,
        balanceDue: 31500,
      );

  @override
  Future<InvoiceModel> prefill({String? quotationUuid, List<String>? lrUuids, int? shiftingId, int? customerId}) async =>
      InvoiceModel(
        docKind: 'TAX_INVOICE',
        invoiceDate: DateTime(2026, 12, 12),
        customerId: customerId,
        billTo: LrParty(customerId: customerId, name: 'Acme Steels', stateCode: '27'),
        lines: [InvoiceLine(description: 'Transportation', rate: 0)],
        terms: 'Pay by the due date.',
      );

  @override
  Future<InvoiceModel> calculate(InvoiceModel inv) async {
    calculations++;
    final sub = inv.lines.fold<double>(0, (s, l) => s + l.quantity * l.rate);
    return InvoiceModel(
      lines: [for (final l in inv.lines) InvoiceLine(description: l.description, amount: l.quantity * l.rate, sacCode: '996791')],
      subtotal: sub,
      taxableTotal: sub,
      cgst: sub * 0.025,
      sgst: sub * 0.025,
      grandTotal: sub * 1.05,
      taxMode: 'INTRA',
    );
  }

  @override
  Future<InvoiceModel> save(InvoiceModel inv) async {
    final saved = InvoiceModel.fromJson({
      ...draft().toJson(),
      'invoiceId': 1,
      'uuid': 'inv-1',
      'status': InvoiceStatus.draft,
      'billTo': inv.billTo.toJson(),
      'lines': [for (final l in inv.lines) l.toJson()],
    });
    invoices['inv-1'] = saved;
    return saved;
  }

  @override
  Future<InvoiceModel> get(String uuid) async => invoices[uuid] ?? draft(uuid: uuid);

  @override
  Future<InvoiceModel> issue(String uuid, {bool confirm = false}) async {
    issueCalls.add(confirm);
    final inv = invoices[uuid] ?? draft(uuid: uuid);
    if (!confirm && warnings.isNotEmpty) {
      inv.warnings = warnings;
      return inv;
    }
    inv
      ..status = InvoiceStatus.issued
      ..displayNo = 'SM/26-27/0001'
      ..invoiceNo = 'SM/26-27/0001'
      ..dueDate = DateTime(2027, 1, 11)
      ..warnings = [];
    invoices[uuid] = inv;
    return inv;
  }

  @override
  Future<InvoicePage> list({
    String? status,
    String? paymentStatus,
    String? query,
    int? customerId,
    int? quotationId,
    int? lrId,
    bool proforma = false,
    int page = 0,
    int size = 20,
  }) async {
    final a = draft(uuid: 'a')
      ..status = InvoiceStatus.issued
      ..displayNo = 'SM/26-27/0001'
      ..invoiceDate = DateTime(2026, 11, 1)
      ..grandTotal = 10500
      ..balanceDue = 10500;
    final b = draft(uuid: 'b')
      ..status = InvoiceStatus.partlyPaid
      ..displayNo = 'SM/26-27/0002'
      ..invoiceDate = DateTime(2026, 12, 1)
      ..grandTotal = 21000
      ..balanceDue = 6000;
    return InvoicePage([b, a], 1, 2);
  }

  @override
  Future<PaymentModel> record(PaymentModel p) async {
    recorded.add(p);
    return PaymentModel(receiptNo: 'SM-R-0001', amount: p.amount);
  }
}

void main() {
  setUp(() {
    final options = OptionController.to;
    for (final list in OptionLists.invoice) {
      options.lists[list] = const [];
    }
    options.lists[OptionLists.rateBasis] = const [OptionItem(code: 'LUMP_SUM', label: 'Lump sum', isDefault: true)];
    options.lists[OptionLists.gstRate] = const [
      OptionItem(code: '5', label: '5%'),
      OptionItem(code: '18', label: '18%', isDefault: true),
    ];
    options.lists[OptionLists.invoiceStatus] = const [
      OptionItem(code: 'DRAFT', label: 'Draft'),
      OptionItem(code: 'ISSUED', label: 'Issued', meta: {'color': 'blue'}),
    ];
    options.lists[OptionLists.paymentMode] = const [
      OptionItem(code: 'UPI', label: 'UPI', isDefault: true, meta: {'needsReference': true, 'referenceLabel': 'UPI reference / UTR'}),
      OptionItem(code: 'CASH', label: 'Cash'),
    ];
  });

  tearDown(Get.reset);

  void bigScreen(WidgetTester tester) {
    tester.view.physicalSize = const Size(1600, 6000);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
  }

  test('invoice JSON round trip keeps what the editor sends', () {
    final inv = InvoiceModel.fromJson({
      'invoiceId': 3,
      'uuid': 'u',
      'status': 'PARTLY_PAID',
      'displayNo': 'SM/26-27/0003',
      'invoiceDate': '2026-12-12',
      'dueDate': '2027-01-11',
      'overdueDays': 0,
      'billTo': {'customerId': 9, 'name': 'Acme', 'stateCode': '27'},
      'lrUuids': ['lr-1'],
      'lrs': [
        {'lrNo': 'LR/26-27/0001', 'lrDate': '2026-12-10', 'freightTotal': 25000}
      ],
      'lines': [
        {'description': 'Freight', 'quantity': 1, 'rate': 25000, 'gstRate': 5, 'amount': 25000, 'cgst': 625, 'sgst': 625}
      ],
      'grandTotal': 26250,
      'amountReceived': 10000,
      'balanceDue': 16250,
      'payments': [
        {'receiptNo': 'SM-R-0001', 'amount': 10000, 'status': 'RECEIVED'}
      ],
      'warnings': ['over limit'],
    });
    expect(inv.isOpen, isTrue);
    expect(inv.isOverdue, isFalse);
    expect(inv.lines.single.tax, 1250);
    expect(inv.lrs.single.lrNo, 'LR/26-27/0001');
    expect(inv.payments.single.receiptNo, 'SM-R-0001');
    final json = inv.toJson();
    expect(json['invoiceDate'], '2026-12-12');
    expect(json['lrUuids'], ['lr-1']);
    expect((json['billTo'] as Map)['customerId'], 9);
    expect((json['lines'] as List).single['rate'], 25000);
    expect(json.containsKey('grandTotal'), isFalse, reason: 'totals come from the server');
  });

  test('payment JSON sends allocations only when not split automatically', () {
    final p = PaymentModel(customerId: 9, amount: 1000, mode: 'UPI', autoAllocate: true, allocations: [
      PaymentAllocation(invoiceUuid: 'a', amount: 1000),
    ]);
    expect(p.toJson().containsKey('allocations'), isFalse);
    p.autoAllocate = false;
    expect(p.toJson()['allocations'], [
      {'invoiceUuid': 'a', 'amount': 1000.0}
    ]);
  });

  testWidgets('editor: blank invoice, add a charge, totals from the server, save', (tester) async {
    bigScreen(tester);
    final api = FakeInvoiceApi();
    InvoiceModel? result;
    await tester.pumpWidget(GetMaterialApp(
      home: Builder(
        builder: (ctx) => Scaffold(
          body: TextButton(
            onPressed: () async => result = await Get.to<InvoiceModel>(() => InvoiceEditorScreen(customerId: 9, api: api)),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Bill to'), findsOneWidget);
    // The empty starter line of a blank invoice is dropped.
    expect(find.text('Transportation'), findsNothing);

    await tester.tap(find.text('Other charge'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Loading');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    final rate = find.byWidgetPredicate((w) => w is TextField && w.decoration?.hintText == '0' && w.controller!.text.isEmpty);
    await tester.enterText(rate.first, '2000');
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();
    expect(api.calculations, greaterThan(0));
    expect(find.textContaining('2,100.00'), findsWidgets);

    await tester.tap(find.text('Save draft'));
    await tester.pumpAndSettle(const Duration(seconds: 4));
    expect(tester.takeException(), isNull);
    expect(result?.uuid, 'inv-1');
    expect(api.invoices['inv-1']!.lines.single.description, 'Loading');
  });

  testWidgets('detail: issue shows warnings first and issues after confirm', (tester) async {
    bigScreen(tester);
    final api = FakeInvoiceApi()..warnings = ['Customer is over their credit limit.'];
    await tester.pumpWidget(GetMaterialApp(home: InvoiceDetailScreen(uuid: 'inv-1', api: api)));
    await tester.pumpAndSettle();
    expect(find.text('Issue'), findsOneWidget);

    await tester.tap(find.text('Issue'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Issue'));
    await tester.pumpAndSettle();
    expect(find.text('Before you issue'), findsOneWidget);
    expect(find.text('Customer is over their credit limit.'), findsOneWidget);
    await tester.tap(find.text('Issue anyway'));
    await tester.pumpAndSettle(const Duration(seconds: 4));
    expect(api.issueCalls, [false, true]);
    expect(find.text('SM/26-27/0001'), findsWidgets);
    expect(find.text('Record payment'), findsOneWidget);
  });

  testWidgets('record payment: oldest invoices first, rest kept as advance, UTR needed', (tester) async {
    bigScreen(tester);
    final api = FakeInvoiceApi();
    await tester.pumpWidget(GetMaterialApp(home: RecordPaymentScreen(customerId: 9, api: api)));
    await tester.pumpAndSettle();
    final amount = find.byWidgetPredicate((w) => w is TextField && w.decoration?.hintText == '0');
    await tester.enterText(amount.first, '20000');
    await tester.pumpAndSettle();
    // Open: 10,500 (Nov) + 6,000 (Dec) = 16,500; 3,500 left as advance.
    expect(find.text('₹16,500.00'), findsOneWidget);
    expect(find.text('₹3,500.00'), findsOneWidget);

    await tester.tap(find.textContaining('Save receipt'));
    await tester.pumpAndSettle(const Duration(seconds: 4));
    expect(api.recorded, isEmpty, reason: 'UPI needs a reference');

    final utr = find.descendant(
        of: find.ancestor(of: find.text('UPI reference / UTR'), matching: find.byType(Column)).first,
        matching: find.byType(TextField));
    await tester.enterText(utr, 'UTR123');
    await tester.tap(find.textContaining('Save receipt'));
    await tester.pumpAndSettle(const Duration(seconds: 4));
    expect(api.recorded.single.referenceNo, 'UTR123');
    expect(api.recorded.single.autoAllocate, isTrue);
  });
}
