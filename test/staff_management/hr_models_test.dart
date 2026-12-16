import 'package:cargo_setu/profile/model/staff_model.dart';
import 'package:cargo_setu/staff_management/models/hr_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('StaffModel reads the HR fields and sends the editable ones back', () {
    final s = StaffModel.fromJson({
      'staffId': 4,
      'firstName': 'Ramu',
      'employeeCode': 'AM-E0003',
      'designationCode': 'PACKER',
      'employmentStatus': 'EXITED',
      'joiningDate': '2026-12-01',
      'reportingManagerId': 3,
      'reportingManagerName': 'Sunil',
      'bankIfsc': 'SBIN0001234',
      'owner': false,
      'companyAdmin': true,
      'privateHidden': true,
      'roles': [
        {'roleId': 19, 'code': 'FIELD_WORKER', 'roleName': 'Field worker'}
      ],
    });
    expect(s.employeeCode, 'AM-E0003');
    expect(s.hasLeft, isTrue);
    expect(s.companyAdmin, isTrue);
    expect(s.privateHidden, isTrue);
    expect(s.joiningDate, DateTime(2026, 12, 1));
    final json = s.toJson();
    expect(json['designationCode'], 'PACKER');
    expect(json['joiningDate'], '2026-12-01');
    expect(json['reportingManagerId'], 3);
    expect(json['roleIds'], [19]);
    // Read-only fields are never sent.
    expect(json.containsKey('employeeCode'), isFalse);
    expect(json.containsKey('employmentStatus'), isFalse);
    // copyWith keeps the HR fields.
    expect(s.copyWith(firstName: 'Ram').employeeCode, 'AM-E0003');
  });

  test('RoleView reads permission scopes; missing scope means whole company', () {
    final r = RoleView.fromJson({
      'rolesId': 15,
      'roleName': 'Supervisor',
      'staffCount': 2,
      'permissions': [
        {'id': 7, 'code': 'STAFF_READ'},
        {'id': 9, 'code': 'TRIP_READ'},
      ],
      'permissionScopes': {'7': 'TEAM'},
    });
    expect(r.roleId, 15);
    expect(r.scopeOf(7), 'TEAM');
    expect(r.scopeOf(9), 'COMPANY');
  });

  test('AccessScopes.upTo never offers a wider scope than allowed', () {
    expect(AccessScopes.upTo('TEAM'), ['OWN', 'TEAM']);
    expect(AccessScopes.upTo(null), AccessScopes.all);
  });

  test('MyAccess holds what the server lists', () {
    final me = MyAccess.fromJson({
      'staffId': 2,
      'owner': true,
      'scopes': {'STAFF_READ': 'COMPANY'},
    });
    expect(me.owner, isTrue);
    expect(me.holds('STAFF_READ'), isTrue);
    expect(me.holds('ROLE_CREATE'), isFalse);
  });
}
