import 'package:cargo_setu/customer/controllers/customer_profile_form.dart';
import 'package:cargo_setu/customer/models/customer_model.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() {
    final options = OptionController.to;
    options.lists[OptionLists.customerType] = const [
      OptionItem(code: 'INDIVIDUAL', label: 'Individual / family', isDefault: true, meta: {'business': false}),
      OptionItem(code: 'BUSINESS', label: 'Business / company', meta: {'business': true}),
    ];
    options.lists[OptionLists.indianState] = const [
      OptionItem(code: '24', label: 'Gujarat'),
    ];
  });

  test('customer party profile survives a JSON round trip', () {
    final c = CustomerModel.fromJson({
      'customerId': 7,
      'firstName': 'Ravi',
      'customerCode': 'SM-A0007',
      'customerType': 'BUSINESS',
      'displayName': 'Acme Traders',
      'legalName': 'Acme Traders Pvt Ltd',
      'gstin': '24ABCDE1234F1Z5',
      'creditDays': 30,
      'roles': ['CONSIGNOR'],
      'tags': ['REPEAT'],
      'addresses': [
        {'addressId': 1, 'label': 'Surat', 'address': 'Ring Road', 'defaultBilling': true},
      ],
      'shiftings': [],
    });
    expect(c.fullName, 'Acme Traders');
    expect(c.shiftings, isEmpty);
    final json = c.toJson();
    expect(json['customerType'], 'BUSINESS');
    expect(json['roles'], ['CONSIGNOR']);
    expect((json['addresses'] as List).first['defaultBilling'], isTrue);
    expect(json['creditDays'], 30);
  });

  test('business customer needs a business name and a valid GSTIN', () {
    final form = CustomerProfileForm()..customerType.value = 'BUSINESS';
    expect(form.isBusiness, isTrue);
    expect(form.validate(hasPersonName: true), 'Please enter the business name');

    form.legalNameCtrl.text = 'Acme Traders';
    form.gstinCtrl.text = '24ABCDE1234F1Z';
    expect(form.validate(hasPersonName: true), contains('GSTIN looks wrong'));

    form.gstinCtrl.text = '24ABCDE1234F1Z5';
    form.onGstinChanged(form.gstinCtrl.text);
    expect(form.panCtrl.text, 'ABCDE1234F');
    expect(form.billingState.value, 'Gujarat');
    expect(form.validate(hasPersonName: false), isNull);

    final c = CustomerModel(firstName: 'Ravi', lastName: 'Shah');
    form.applyTo(c);
    expect(c.displayName, 'Acme Traders');
    expect(c.contactPerson, 'Ravi Shah');
    expect(c.gstin, '24ABCDE1234F1Z5');
  });

  test('individual uses the person name as display name', () {
    final form = CustomerProfileForm()..customerType.value = 'INDIVIDUAL';
    expect(form.validate(hasPersonName: false), 'Please enter customer name');
    final c = CustomerModel(firstName: 'Ramesh', lastName: 'Kumar');
    form.applyTo(c);
    expect(c.displayName, 'Ramesh Kumar');
    expect(c.legalName, isEmpty);
  });
}
