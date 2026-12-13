import 'package:cargo_setu/company/model/company_model.dart';
import 'package:cargo_setu/lr/models/lr_model.dart';
import 'package:cargo_setu/quotation/models/quotation_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('company sends tagline, watermark and badges as form fields', () async {
    final c = CompanyModel(
      companyName: 'Acme Movers',
      companyEmail: 'a@b.c',
      tagline: 'Since 2005',
      watermarkMode: 'COPY',
      badges: const [
        CompanyBadge(badgeCode: 'MSME', certificateNo: 'UDYAM-1', validTill: '2030-01-31'),
        CompanyBadge(badgeCode: 'ISO_9001'),
      ],
    );
    final fields = Map.fromEntries((await c.toFormData()).fields);
    expect(fields['tagline'], 'Since 2005');
    expect(fields['watermarkMode'], 'COPY');
    expect(fields['badges[0].badgeCode'], 'MSME');
    expect(fields['badges[0].certificateNo'], 'UDYAM-1');
    expect(fields['badges[0].validTill'], '2030-01-31');
    expect(fields['badges[1].badgeCode'], 'ISO_9001');
    expect(fields.containsKey('badges[1].certificateNo'), isFalse);
    expect(fields.containsKey('clearBadges'), isFalse);
  });

  test('an empty badge list clears badges; null leaves them alone', () async {
    final cleared = CompanyModel(companyName: 'A', companyEmail: 'a@b.c', badges: const []);
    expect(Map.fromEntries((await cleared.toFormData()).fields)['clearBadges'], 'true');
    final untouched = CompanyModel(companyName: 'A', companyEmail: 'a@b.c');
    expect(Map.fromEntries((await untouched.toFormData()).fields).keys.where((k) => k.contains('adge')), isEmpty);
  });

  test('company reads badges from the API', () {
    final c = CompanyModel.fromJson({
      'companyName': 'A',
      'companyEmail': 'a@b.c',
      'badges': [
        {'badgeCode': 'MSME', 'label': 'MSME registered', 'validTill': '2030-01-31'}
      ],
    });
    expect(c.badges!.single.label, 'MSME registered');
    expect(c.badges!.single.validTill, '2030-01-31');
  });

  test('quotation line keeps charge treatment and counted flag', () {
    final l = QuotationLine.fromJson({'description': 'Storage', 'chargeTreatment': 'OPTIONAL', 'counted': false});
    expect(l.counted, isFalse);
    expect(l.toJson(1)['chargeTreatment'], 'OPTIONAL');
  });

  test('LR carries licence and demurrage', () {
    final lr = LrModel.fromJson({'driverLicenseNo': 'MH1220110012345', 'demurrageFreeDays': 2, 'demurragePerDay': 500});
    expect(lr.driverLicenseNo, 'MH1220110012345');
    final j = lr.toJson();
    expect(j['demurrageFreeDays'], 2);
    expect(j['demurragePerDay'], 500.0);
  });
}
