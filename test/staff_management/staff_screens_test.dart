import 'dart:io';

import 'package:cargo_setu/company/branches/branch_controller.dart';
import 'package:cargo_setu/company/branches/branch_model.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/profile/model/staff_model.dart';
import 'package:cargo_setu/services/session_service.dart';
import 'package:cargo_setu/staff_management/controllers/staff_controller.dart';
import 'package:cargo_setu/staff_management/models/hr_models.dart';
import 'package:cargo_setu/staff_management/screens/role_editor_screen.dart';
import 'package:cargo_setu/staff_management/screens/staff_detail_screen.dart';
import 'package:cargo_setu/staff_management/screens/staff_form_screen.dart';
import 'package:cargo_setu/staff_management/services/hr_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

/// Set SHOTS=1 to also write screenshots to build/staff_shots.
final bool shots = Platform.environment['SHOTS'] == '1';

class FakeSession extends SessionService {
  @override
  void onInit() {
    roles.value = ['COMPANY_ADMIN'];
    currentStaffId.value = 2;
  }
}

class FakeStaffController extends StaffController {
  @override
  void onInit() {
    availableRoles.value = const [
      StaffRole(roleId: 15, code: 'SUPERVISOR', roleName: 'Supervisor'),
      StaffRole(roleId: 19, code: 'FIELD_WORKER', roleName: 'Field worker'),
    ];
    staffList.value = [sunil];
  }
}

class FakeBranches extends BranchController {
  @override
  void onInit() {
    branches.value = [BranchModel.fromJson({'branchId': 1, 'branchName': 'Ahmedabad HO', 'mobile': '9000000000'})];
  }
}

class FakeHr extends HrService {
  @override
  Future<StaffModel> staff(int staffId) async => ramu;
  @override
  Future<List<StaffDocument>> documents(int staffId) async => [
        StaffDocument.fromJson({
          'documentId': 1, 'docType': 'AADHAAR', 'docTypeLabel': 'Aadhaar card', 'docNumber': 'XXXX 1234',
          'fileName': 'aadhaar.pdf', 'contentType': 'application/pdf', 'hasFile': true,
        }),
        StaffDocument.fromJson({
          'documentId': 2, 'docType': 'POLICE_VERIFICATION', 'docTypeLabel': 'Police verification',
          'expiryDate': '2026-10-01', 'expired': true, 'hasFile': true, 'fileName': 'pv.jpg',
        }),
      ];
  @override
  Future<MyAccess> myAccess() async => const MyAccess(staffId: 2, owner: true, companyAdmin: true);
  @override
  Future<PermissionCatalog> catalog() async => PermissionCatalog.fromJson({
        'groups': [
          {
            'code': 'STAFF', 'label': 'Staff and roles',
            'permissions': [
              {'id': 7, 'code': 'STAFF_READ', 'label': 'View staff', 'grantable': true, 'maxScope': 'COMPANY'},
              {'id': 8, 'code': 'STAFF_CREATE', 'label': 'Add staff', 'grantable': true, 'maxScope': 'COMPANY'},
              {'id': 30, 'code': 'SALARY_VIEW', 'label': 'View salary', 'grantable': false},
            ],
          },
          {
            'code': 'TRIP', 'label': 'Trips and fleet',
            'permissions': [
              {'id': 9, 'code': 'TRIP_READ', 'label': 'View trips', 'grantable': true, 'maxScope': 'COMPANY'},
            ],
          },
        ],
        'scopes': [
          {'code': 'OWN', 'label': 'Own', 'description': 'only records they created'},
          {'code': 'TEAM', 'label': 'Team', 'description': 'their team'},
          {'code': 'BRANCH', 'label': 'Branch', 'description': 'their branch'},
          {'code': 'COMPANY', 'label': 'Company', 'description': 'whole company'},
        ],
      });
  @override
  Future<RoleView> role(int roleId) async => RoleView.fromJson({
        'rolesId': 15, 'roleName': 'Supervisor', 'staffCount': 3, 'description': 'Runs a packing crew',
        'permissions': [
          {'id': 7, 'code': 'STAFF_READ'},
          {'id': 9, 'code': 'TRIP_READ'},
        ],
        'permissionScopes': {'7': 'TEAM'},
      });
}

final sunil = StaffModel.fromJson({'staffId': 3, 'firstName': 'Sunil', 'lastName': 'Yadav', 'designationCode': 'SUPERVISOR'});

final ramu = StaffModel.fromJson({
  'staffId': 4, 'firstName': 'Ramu', 'lastName': 'Prasad', 'mobileCode': '+91', 'mobileNumber': '9876500012',
  'employeeCode': 'SR-E0003', 'designationCode': 'PACKER', 'employmentType': 'FULL_TIME', 'payType': 'DAILY',
  'salary': 750, 'joiningDate': '2025-04-01', 'reportingManagerId': 3, 'reportingManagerName': 'Sunil Yadav',
  'branchId': 1, 'employmentStatus': 'ACTIVE', 'gender': 'MALE', 'bloodGroup': 'B_POS',
  'emergencyContactName': 'Sita Devi', 'emergencyContactPhone': '9876500099', 'bankName': 'SBI',
  'bankAccountNumber': '30012345678', 'bankIfsc': 'SBIN0001234', 'aadhaarLast4': '1234', 'isActive': true,
  'roles': [{'roleId': 19, 'code': 'FIELD_WORKER', 'roleName': 'Field worker'}],
});

List<OptionItem> opts(List<List<String>> rows) =>
    [for (final r in rows) OptionItem(code: r[0], label: r[1], isDefault: r.length > 2)];

void main() {
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (call) async => '/tmp/gs_staff');
    await GetStorage.init();
    if (shots) {
      const dir = '/opt/flutter/bin/cache/artifacts/material_fonts';
      final roboto = FontLoader('Roboto');
      for (final w in ['Regular', 'Medium', 'Bold']) {
        roboto.addFont(File('$dir/Roboto-$w.ttf').readAsBytes().then((b) => ByteData.view(b.buffer)));
      }
      await roboto.load();
      final icons = FontLoader('MaterialIcons')
        ..addFont(File('$dir/MaterialIcons-Regular.otf').readAsBytes().then((b) => ByteData.view(b.buffer)));
      await icons.load();
    }
  });

  setUp(() {
    Get.put<SessionService>(FakeSession());
    final o = Get.put(OptionController());
    o.lists[OptionLists.designation] = [
      const OptionItem(code: 'SUPERVISOR', label: 'Supervisor', meta: {'template': 'SUPERVISOR'}),
      const OptionItem(code: 'PACKER', label: 'Packer', meta: {'template': 'FIELD_WORKER'}),
      const OptionItem(code: 'DRIVER', label: 'Driver', meta: {'driver': true}),
    ];
    o.lists[OptionLists.employmentType] = opts([['FULL_TIME', 'Full time', 'd'], ['PART_TIME', 'Part time']]);
    o.lists[OptionLists.payType] = opts([['MONTHLY', 'Monthly', 'd'], ['DAILY', 'Daily wage']]);
    o.lists[OptionLists.employmentStatus] = opts([['ACTIVE', 'Working'], ['EXITED', 'Left']]);
    o.lists[OptionLists.exitReason] = opts([['RESIGNED', 'Resigned']]);
    o.lists[OptionLists.gender] = opts([['MALE', 'Male'], ['FEMALE', 'Female']]);
    o.lists[OptionLists.bloodGroup] = opts([['B_POS', 'B+']]);
    o.lists[OptionLists.staffDocumentType] = opts([['AADHAAR', 'Aadhaar card']]);
    o.lists[OptionLists.permissionScope] = opts([['COMPANY', 'Company']]);
    o.lists[OptionLists.countryDialCode] = opts([['+91', 'India', 'd']]);
    Get.put<StaffController>(FakeStaffController());
    Get.put<BranchController>(FakeBranches());
  });
  tearDown(Get.reset);

  Future<void> pump(WidgetTester tester, Widget screen, String name, {double height = 2400}) async {
    tester.view.physicalSize = Size(412 * 2, height * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(GetMaterialApp(
      theme: ThemeData(fontFamily: 'Roboto', useMaterial3: true),
      home: RepaintBoundary(key: const ValueKey('shot'), child: screen),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    if (shots) {
      await expectLater(find.byKey(const ValueKey('shot')), matchesGoldenFile('../../build/staff_shots/$name.png'));
    }
  }

  testWidgets('add staff form shows all sections', (tester) async {
    await pump(tester, const StaffFormScreen(), 'staff_form_new', height: 3300);
    expect(find.text('Basic details'), findsOneWidget);
    expect(find.text('Job and access'), findsOneWidget);
    expect(find.text('Bank and IDs'), findsOneWidget);
  });

  testWidgets('edit form hides bank details when the server hid them', (tester) async {
    final hidden = StaffModel.fromJson({...{'staffId': 4, 'firstName': 'Ramu'}, 'privateHidden': true, 'salaryHidden': true});
    await pump(tester, StaffFormScreen(staff: hidden), 'staff_form_hidden');
    expect(find.text('Account number'), findsNothing);
    expect(find.text('Monthly salary'), findsNothing);
  });

  testWidgets('staff detail shows job, documents and owner actions', (tester) async {
    await pump(tester, StaffDetailScreen(staffId: 4, service: FakeHr()), 'staff_detail');
    expect(find.text('SR-E0003'), findsWidgets);
    expect(find.text('Mark as left'), findsOneWidget);
    expect(find.text('Aadhaar card'), findsOneWidget);
  });

  testWidgets('role editor shows scopes for chosen permissions', (tester) async {
    await pump(tester, RoleEditorScreen(roleId: 15, service: FakeHr()), 'role_editor');
    await tester.tap(find.text('Staff and roles'));
    await tester.pump(const Duration(milliseconds: 400));
    if (shots) {
      await expectLater(find.byKey(const ValueKey('shot')), matchesGoldenFile('../../build/staff_shots/role_editor_open.png'));
    }
    expect(find.text('Team'), findsWidgets);
    expect(find.text('You do not have this permission, so you cannot give it.'), findsOneWidget);
  });
}
