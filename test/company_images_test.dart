import 'package:cargo_setu/company/branches/branch_model.dart';
import 'package:cargo_setu/company/model/company_model.dart';
import 'package:cargo_setu/profile/model/staff_model.dart';
import 'package:cargo_setu/util/url_const.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('company asset URLs', () {
    test('stored assets load through the API, not the presigned URL', () {
      final c = CompanyModel.fromJson({
        'companyName': 'Setu',
        'companyEmail': 'a@b.in',
        'assets': [
          {'assetType': 'LOGO', 'filePath': 'assets/company/l.png', 'fileUrl': 'https://s3/x?sig'},
          {'assetType': 'STAMP', 'filePath': 'assets/company/s.png'},
        ],
      });
      expect(c.logoUrlOrBase64, startsWith('${Urls.company}/assets/LOGO/content?v='));
      expect(c.assetViewUrl('STAMP'), startsWith('${Urls.company}/assets/STAMP/content?v='));
      expect(c.assetViewUrl('SIGNATURE'), isNull);
    });

    test('a new file gives a new URL so the old image is not reused', () {
      CompanyModel withKey(String key) => CompanyModel.fromJson({
            'companyName': 'Setu',
            'companyEmail': 'a@b.in',
            'assets': [
              {'assetType': 'LOGO', 'filePath': key}
            ],
          });
      expect(withKey('a.png').logoUrlOrBase64, isNot(withKey('b.png').logoUrlOrBase64));
    });

    test('falls back to fileUrl when no stored key', () {
      final c = CompanyModel.fromJson({
        'companyName': 'Setu',
        'companyEmail': 'a@b.in',
        'assets': [
          {'assetType': 'LOGO', 'fileUrl': 'https://cdn/logo.png'}
        ],
      });
      expect(c.logoUrlOrBase64, 'https://cdn/logo.png');
    });
  });

  test('profile photo loads through the API', () {
    final s = StaffModel.fromJson({
      'staffId': 7,
      'profileImageKey': 'profiles/2026/12/p.jpg',
      'profileImageUrl': 'https://s3/p.jpg?sig',
    });
    expect(s.photoUrl, startsWith('${Urls.staff}/7/image/content?v='));
    expect(StaffModel.fromJson({'staffId': 7}).photoUrl, isNull);
  });

  test('branch json round trip', () {
    final b = BranchModel.fromJson({
      'branchId': 3,
      'branchName': 'Head Office',
      'mobile': '9876543210',
      'city': 'Ahmedabad',
      'state': 'Gujarat',
      'headOffice': true,
    });
    expect(b.headOffice, isTrue);
    expect(b.cityLine, 'Ahmedabad, Gujarat');
    expect(b.toJson()['branchId'], 3);
    expect(b.toJson()['active'], isTrue);
  });
}
