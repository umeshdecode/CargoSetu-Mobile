import 'package:cargo_setu/profile/model/staff_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('mobileNeedsUpdate is read from the profile and kept by copyWith', () {
    final flagged = StaffModel.fromJson({
      'staffId': 2,
      'firstName': 'A',
      'lastName': 'B',
      'mobileCode': '+91',
      'mobileNumber': '9876543210',
      'mobileNeedsUpdate': true,
    });
    expect(flagged.mobileNeedsUpdate, isTrue);
    expect(flagged.copyWith(firstName: 'C').mobileNeedsUpdate, isTrue);
    expect(StaffModel.fromJson({'staffId': 3}).mobileNeedsUpdate, isFalse);
  });
}
