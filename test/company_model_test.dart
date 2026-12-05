import 'package:cargo_setu/company/model/company_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses business profile and modules', () {
    final c = CompanyModel.fromJson({
      'companyName': 'Setu Movers',
      'companyEmail': 'a@b.com',
      'businessType': 'TRANSPORT',
      'gstRegType': 'UNREGISTERED',
      'pincode': '380015',
      'enabledModules': ['LR', 'INVOICE', 'CONSIGNMENT'],
      'missingProfileItems': ['LOGO'],
      'profileComplete': false,
    });
    expect(c.isTransport, isTrue);
    expect(c.isPackersMovers, isFalse);
    expect(c.hasModule('CONSIGNMENT'), isTrue);
    expect(c.hasModule('PACKING_LIST'), isFalse);
    expect(c.missingProfileItems, ['LOGO']);
    expect(c.pincode, '380015');
  });

  test('older backend without modules shows everything', () {
    final c = CompanyModel.fromJson({'companyName': 'X', 'companyEmail': 'x@y.com'});
    expect(c.effectiveBusinessType, CompanyModel.packersMovers);
    expect(c.hasModule('PACKING_LIST'), isTrue);
  });

  test('form data carries profile fields and skips nulls', () async {
    final c = CompanyModel(
      companyName: 'Setu',
      companyEmail: 'a@b.com',
      businessType: 'BOTH',
      gstRegType: 'REGULAR',
      ifscCode: 'SBIN0001234',
    );
    final fd = await c.toFormData();
    final keys = fd.fields.map((e) => e.key).toList();
    expect(keys, containsAll(['businessType', 'gstRegType', 'ifscCode']));
    expect(keys, isNot(contains('upiId')));
  });
}
