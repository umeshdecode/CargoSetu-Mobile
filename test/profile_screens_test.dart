import 'package:cargo_setu/company/company_controller.dart';
import 'package:cargo_setu/company/company_profile_screen.dart';
import 'package:cargo_setu/company/model/company_model.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/profile/model/staff_model.dart';
import 'package:cargo_setu/profile/profile_controller.dart';
import 'package:cargo_setu/profile/profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

class FakeProfileCtrl extends ProfileController {
  final StaffModel s;
  FakeProfileCtrl(this.s);
  @override
  void onInit() { profile.value = s; }
  @override
  Future<bool> fetchMyProfile({bool showLoader = true}) async => true;
}

class FakeCompanyCtrl extends CompanyController {
  final CompanyModel c;
  FakeCompanyCtrl(this.c);
  @override
  void onInit() { currentCompany.value = c; hasCompany.value = true; }
  @override
  Future<bool> fetchCurrentCompany() async => true;
}

final staff = StaffModel.fromJson({
  'staffId': 1, 'firstName': 'Umesh', 'lastName': 'Sharma', 'mobileCode': '+91', 'mobileNumber': '9876543210',
  'email': 'owner@shreemovers.in', 'staffType': 'PERMANENT', 'isActive': true,
  'alternateMobile': '9123456780', 'address': '12, Shanti Complex, Ring Road', 'city': 'Ahmedabad', 'state': 'Gujarat', 'pincode': '382405',
  'licenseNumber': 'GJ01 20190012345', 'licenseExpiryDate': '2027-02-10', 'lastLoginAt': '2026-12-12T08:30:00',
  'department': {'departmentId': 1, 'name': 'Operations'},
  'roles': [{'roleId': 1, 'code': 'COMPANY_ADMIN', 'roleName': 'Company Admin'}],
});

final company = CompanyModel.fromJson({
  'companyId': 1, 'companyUUID': 'CMP-7F3A21', 'companyName': 'Shree Ram Packers & Movers', 'companyEmail': 'info@shreemovers.in',
  'whatsappNumber': '919876543210', 'contactNo1': '919876543211', 'landlineNo': '079-26543210',
  'panNumber': 'ABCPS1234K', 'gstNumber': '24ABCPS1234K1Z5', 'address': '12, Shanti Complex, Ring Road', 'city': 'Ahmedabad',
  'state': 'Gujarat', 'country': 'India', 'pincode': '382405', 'mainBranch': 'Ahmedabad HO', 'website': 'www.shreemovers.in',
  'businessType': 'BOTH', 'legalName': 'Shree Ram Logistics Pvt Ltd', 'tradeName': 'Shree Ram Packers & Movers', 'gstRegType': 'REGULAR', 'stateCode': '24',
  'gtaTaxMode': 'RCM', 'upiId': 'shreemovers@hdfc', 'brandColor': '#1E40AF', 'signatoryName': 'Umesh Sharma', 'signatoryDesignation': 'Proprietor',
  'bankName': 'HDFC Bank', 'accountHolder': 'Shree Ram Logistics', 'accountNo': '50100234567890', 'ifscCode': 'HDFC0001234', 'bankBranch': 'Navrangpura',
  'defaultTerms': 'Goods are carried at owner\'s risk. Payment due within 7 days.',
  'missingProfileItems': ['SEAL', 'SIGNATURE'],
});

void main() {
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (call) async => '/tmp/gs_profile');
    await GetStorage.init();
  });
  setUp(() {
    final o = Get.put(OptionController());
    o.lists[OptionLists.businessType] = const [OptionItem(code: 'BOTH', label: 'Packers and Movers and Transport (Both)')];
    o.lists[OptionLists.gstRegType] = const [OptionItem(code: 'REGULAR', label: 'Regular (GST registered)')];
    o.lists[OptionLists.gtaTaxMode] = const [OptionItem(code: 'RCM', label: 'Reverse charge (5%)')];
  });
  tearDown(Get.reset);

  Future<void> pump(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(412 * 2, 5000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(GetMaterialApp(home: screen));
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('my profile shows real values and "Not added" instead of sample data', (tester) async {
    final bare = StaffModel.fromJson({'staffId': 2, 'firstName': 'Asha', 'lastName': 'Patel', 'mobileCode': '+91', 'mobileNumber': '9000000001'});
    Get.put<ProfileController>(FakeProfileCtrl(bare));
    await pump(tester, const ProfileScreen());
    expect(tester.takeException(), isNull);
    expect(find.text('Asha Patel'), findsOneWidget);
    expect(find.textContaining('Rakesh'), findsNothing);
    expect(find.textContaining('ferili'), findsNothing);
    expect(find.text('Not added'), findsWidgets);
    expect(find.text('Finish your profile'), findsOneWidget);
    // No licence and not a driver: no licence card.
    expect(find.text('Driving licence'), findsNothing);
  });

  testWidgets('my profile folds the address section until tapped', (tester) async {
    Get.put<ProfileController>(FakeProfileCtrl(staff));
    await pump(tester, const ProfileScreen());
    expect(find.text('Driving licence'), findsOneWidget);
    expect(find.text('Pincode'), findsNothing);
    await tester.tap(find.text('Address'));
    await tester.pumpAndSettle();
    expect(find.text('Pincode'), findsOneWidget);
  });

  testWidgets('company profile shows option labels and masks the account number', (tester) async {
    Get.put<CompanyController>(FakeCompanyCtrl(company));
    await pump(tester, const CompanyProfileScreen());
    expect(tester.takeException(), isNull);
    expect(find.text('Packers and Movers and Transport (Both)'), findsWidgets);
    expect(find.text('Reverse charge (5%)'), findsOneWidget);
    expect(find.text('Seal / stamp'), findsWidgets);
    await tester.tap(find.text('Bank & payments'));
    await tester.pumpAndSettle();
    expect(find.text('•••• 7890'), findsOneWidget);
    expect(find.text('50100234567890'), findsNothing);
    await tester.tap(find.byTooltip('Show account number'));
    await tester.pumpAndSettle();
    expect(find.text('50100234567890'), findsOneWidget);
  });
}
