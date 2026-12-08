import 'package:cargo_setu/lr/models/lr_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('LR parses the server shape and sends back only editable fields', () {
    final lr = LrModel.fromJson({
      'uuid': 'u1',
      'lrNo': 'LR/26-27/0001',
      'displayNo': 'LR/26-27/0001',
      'lrDate': '2026-12-08',
      'status': 'BOOKED',
      'consignor': {'name': 'Sharma Traders', 'phone': '9876543210'},
      'consignee': {'name': 'Gupta Stores', 'city': 'Pune'},
      'fromCity': 'Mumbai',
      'toCity': 'Pune',
      'packages': [
        {'packageCount': 10, 'packingType': 'CARTON', 'description': 'Utensils', 'actualWeight': 120, 'chargedWeight': 150}
      ],
      'charges': [
        {'code': 'FREIGHT', 'label': 'Freight', 'basis': 'FIXED', 'rate': 5000, 'amount': 5000}
      ],
      'totalPackages': 10,
      'freightTotal': '5000.00',
    });
    expect(lr.status, LrStatus.booked);
    expect(lr.canCancel, isTrue);
    expect(lr.canDispatch, isTrue);
    expect(lr.route, 'Mumbai → Pune');
    expect(lr.packages.single.packageCount, 10);
    expect(lr.freightTotal, 5000);
    final json = lr.toJson();
    expect(json['lrDate'], '2026-12-08');
    expect(json.containsKey('status'), isFalse);
    expect((json['consignor'] as Map)['name'], 'Sharma Traders');
  });

  test('Challan keeps its LR uuids and LR rows', () {
    final c = ChallanModel.fromJson({
      'uuid': 'c1',
      'displayNo': 'Draft',
      'status': 'DRAFT',
      'vehicleSource': 'HIRED',
      'hireAmount': 12000,
      'advanceAmount': 5000,
      'lrUuids': ['u1', 'u2'],
      'lrs': [
        {'uuid': 'u1', 'status': 'BOOKED'},
        {'uuid': 'u2', 'status': 'BOOKED'},
      ],
    });
    expect(c.isDraft, isTrue);
    expect(c.lrs.length, 2);
    expect(c.toJson()['lrUuids'], ['u1', 'u2']);
    expect(c.toJson()['hireAmount'], 12000);
  });
}
