import 'dart:io';

import 'package:cargo_setu/leave/models/leave_models.dart';
import 'package:cargo_setu/leave/screens/apply_leave_screen.dart';
import 'package:cargo_setu/leave/screens/comp_off_screen.dart';
import 'package:cargo_setu/leave/screens/leave_approvals_screen.dart';
import 'package:cargo_setu/leave/screens/leave_calendar_screen.dart';
import 'package:cargo_setu/leave/screens/leave_home_screen.dart';
import 'package:cargo_setu/leave/screens/leave_settings_screen.dart';
import 'package:cargo_setu/leave/services/leave_service.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/profile/model/staff_model.dart';
import 'package:cargo_setu/services/session_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

/// Set SHOTS=1 to also write screenshots to build/leave_shots.
final bool shots = Platform.environment['SHOTS'] == '1';

class FakeSession extends SessionService {
  // ignore: must_call_super
  @override
  void onInit() {
    roles.value = ['COMPANY_ADMIN'];
    currentStaffId.value = 3;
  }
}

final balances = [
  {'leaveTypeId': 1, 'code': 'CASUAL', 'name': 'Casual leave', 'short': 'CL', 'color': '#0EA5E9', 'paid': true,
    'accrued': 12, 'taken': 3, 'pending': 1, 'balance': 9, 'available': 8, 'halfDayAllowed': true},
  {'leaveTypeId': 2, 'code': 'SICK', 'name': 'Sick leave', 'short': 'SL', 'color': '#F43F5E', 'paid': true,
    'accrued': 7, 'taken': 1, 'balance': 6, 'available': 6, 'docAfterDays': 2},
  {'leaveTypeId': 3, 'code': 'EARNED', 'name': 'Earned leave', 'short': 'EL', 'color': '#16A34A', 'paid': true,
    'accrued': 11, 'carriedForward': 4, 'balance': 15, 'available': 15},
  {'leaveTypeId': 4, 'code': 'COMP_OFF', 'name': 'Comp off', 'short': 'CO', 'color': '#6366F1', 'paid': true, 'compOff': true,
    'earned': 2, 'taken': 1, 'balance': 1, 'available': 1, 'nextExpiry': '2027-02-10', 'nextExpiryDays': 1},
  {'leaveTypeId': 5, 'code': 'UNPAID', 'name': 'Unpaid leave (LOP)', 'short': 'LOP', 'color': '#DC2626', 'paid': false,
    'unlimited': true, 'taken': 2},
];

Map<String, dynamic> req(int id, String name, String type, String short, String color, String from, String to, double days,
        String status, String label, String statusColor,
        {double unpaid = 0, String? reason, String part = 'FULL'}) =>
    {
      'requestId': id, 'staffId': 4, 'staffName': name, 'leaveTypeId': 1, 'typeName': type, 'typeShort': short,
      'typeColor': color, 'fromDate': from, 'toDate': to, 'dayPart': part, 'dayPartLabel': part == 'FULL' ? 'Full day' : 'First half',
      'days': days, 'paidDays': days - unpaid, 'unpaidDays': unpaid, 'reason': reason, 'status': status, 'statusLabel': label,
      'statusColor': statusColor, 'canCancel': status == 'PENDING' || status == 'APPROVED',
      'dates': [
        for (var d = DateTime.parse(from); !d.isAfter(DateTime.parse(to)); d = d.add(const Duration(days: 1)))
          {'date': d.toIso8601String().substring(0, 10), 'fraction': part == 'FULL' ? 1 : 0.5, 'paid': 1},
      ],
    };

final myRequests = [
  req(11, 'Ramu Prasad', 'Casual leave', 'CL', '#0EA5E9', '2026-12-21', '2026-12-23', 3, 'APPROVED', 'Approved', '#16A34A',
      reason: 'Family function in village'),
  req(12, 'Ramu Prasad', 'Sick leave', 'SL', '#F43F5E', '2026-12-30', '2026-12-30', 0.5, 'PENDING', 'Waiting for approval',
      '#F59E0B', reason: 'Dentist', part: 'FIRST_HALF'),
  req(13, 'Ramu Prasad', 'Casual leave', 'CL', '#0EA5E9', '2026-11-02', '2026-11-06', 5, 'REJECTED', 'Rejected', '#DC2626',
      reason: 'Diwali trip', unpaid: 2),
];

class FakeLeave extends LeaveService {
  final List<String> calls = [];

  @override
  Future<LeaveHome> me() async => LeaveHome.fromJson({
        'year': 2026, 'balances': balances, 'requests': myRequests, 'canApprove': true, 'canRead': true, 'canConfig': true,
      });

  @override
  Future<LeavePreview> preview({required int leaveTypeId, required DateTime from, DateTime? to, String dayPart = 'FULL'}) async {
    calls.add('preview $leaveTypeId');
    return LeavePreview.fromJson({
      'days': 4, 'paidDays': 3, 'unpaidDays': 1, 'availableBefore': 3, 'availableAfter': 0, 'docRequired': false,
      'skippedOffDays': ['2026-12-27'],
      'warnings': ['Not enough balance: the extra days will be unpaid'],
    });
  }

  @override
  Future<(List<LeaveRequestItem>, int)> requests({required bool mine, String? status}) async => (
        [
          LeaveRequestItem.fromJson(req(21, 'Ramu Prasad', 'Casual leave', 'CL', '#0EA5E9', '2026-12-21', '2026-12-23', 3,
              'PENDING', 'Waiting for approval', '#F59E0B', reason: 'Family function')),
          LeaveRequestItem.fromJson({
            ...req(22, 'Mohan Lal', 'Sick leave', 'SL', '#F43F5E', '2026-12-14', '2026-12-16', 3, 'CANCEL_REQUESTED',
                'Cancel waiting for approval', '#EA580C', reason: 'Fever'),
            'cancelReason': 'Got well early, came back on 15th',
          }),
          LeaveRequestItem.fromJson(req(23, 'Geeta Devi', 'Casual leave', 'CL', '#0EA5E9', '2026-12-28', '2026-12-31', 4,
              'PENDING', 'Waiting for approval', '#F59E0B', unpaid: 2, reason: 'Wedding at home')),
        ],
        2,
      );

  @override
  Future<(List<CompOffRequestItem>, int)> compOffRequests({String? status}) async => (
        [
          CompOffRequestItem.fromJson({'requestId': 5, 'staffName': 'Raju Driver', 'workDate': '2026-12-13', 'days': 1,
            'reason': 'Sunday shifting job, Andheri to Thane', 'status': 'PENDING', 'statusLabel': 'Waiting for approval',
            'statusColor': '#F59E0B'}),
        ],
        1,
      );

  @override
  Future<CompOffMine> compOffMine() async => CompOffMine.fromJson({
        'enabled': true, 'validityDays': 60,
        'eligible': [
          {'workDate': '2026-12-13', 'days': 1, 'workedMinutes': 510},
          {'workDate': '2026-11-15', 'days': 0.5, 'workedMinutes': 250},
        ],
        'requests': [
          {'requestId': 2, 'workDate': '2026-10-02', 'days': 1, 'status': 'APPROVED', 'statusLabel': 'Approved',
            'statusColor': '#16A34A', 'expiresOn': '2026-12-01'},
          {'requestId': 3, 'workDate': '2026-11-22', 'days': 1, 'status': 'PENDING', 'statusLabel': 'Waiting for approval',
            'statusColor': '#F59E0B', 'canCancel': true},
        ],
      });

  @override
  Future<void> askCompOff(DateTime workDate, {String? reason}) async => calls.add('ask $workDate');

  @override
  Future<LeaveCalendar> calendar(DateTime month) async => LeaveCalendar.fromJson({
        'month': '2026-12', 'team': true,
        'requests': [
          req(21, 'Ramu Prasad', 'Casual leave', 'CL', '#0EA5E9', '2026-12-21', '2026-12-23', 3, 'APPROVED', 'Approved', '#16A34A'),
          req(24, 'Geeta Devi', 'Sick leave', 'SL', '#F43F5E', '2026-12-22', '2026-12-22', 1, 'APPROVED', 'Approved', '#16A34A'),
          req(25, 'Mohan Lal', 'Earned leave', 'EL', '#16A34A', '2026-12-28', '2026-12-31', 4, 'PENDING',
              'Waiting for approval', '#F59E0B'),
        ],
        'days': [
          {'date': '2026-12-21', 'onLeave': 1}, {'date': '2026-12-22', 'onLeave': 2}, {'date': '2026-12-23', 'onLeave': 1},
        ],
        'holidays': [{'date': '2026-12-25', 'name': 'Christmas'}],
      });

  @override
  Future<LeaveTypes> types() async => LeaveTypes.fromJson({
        'canEdit': true,
        'types': [
          {'leaveTypeId': 1, 'code': 'CASUAL', 'name': 'Casual leave', 'short': 'CL', 'color': '#0EA5E9', 'paid': true,
            'accrual': 'MONTHLY', 'quotaPerYear': 12, 'active': true},
          {'leaveTypeId': 2, 'code': 'SICK', 'name': 'Sick leave', 'short': 'SL', 'color': '#F43F5E', 'paid': true,
            'accrual': 'YEARLY', 'quotaPerYear': 7, 'docAfterDays': 2, 'active': true},
          {'leaveTypeId': 3, 'code': 'EARNED', 'name': 'Earned leave', 'short': 'EL', 'color': '#16A34A', 'paid': true,
            'accrual': 'PER_DAYS_WORKED', 'daysWorkedPerLeave': 20, 'carryForwardMax': 30, 'active': true},
          {'leaveTypeId': 4, 'code': 'COMP_OFF', 'name': 'Comp off', 'short': 'CO', 'color': '#6366F1', 'paid': true,
            'compOff': true, 'accrual': 'NONE', 'validityDays': 60, 'active': true},
          {'leaveTypeId': 5, 'code': 'UNPAID', 'name': 'Unpaid leave (LOP)', 'short': 'LOP', 'color': '#DC2626', 'paid': false,
            'unlimited': true, 'accrual': 'NONE', 'active': true},
          {'leaveTypeId': 6, 'code': 'MATERNITY', 'name': 'Maternity leave', 'short': 'ML', 'color': '#EC4899', 'paid': true,
            'accrual': 'YEARLY', 'quotaPerYear': 182, 'gender': 'FEMALE', 'active': false},
        ],
      });

  @override
  Future<LeaveRequestItem> request(int id) async => LeaveRequestItem.fromJson(myRequests.first);
}

void main() {
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (call) async => '/tmp/gs_leave');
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
    o.lists[OptionLists.leaveAccrual] = const [
      OptionItem(code: 'YEARLY', label: 'Full quota at the start of the year', isDefault: true),
      OptionItem(code: 'MONTHLY', label: 'A part every month'),
      OptionItem(code: 'PER_DAYS_WORKED', label: 'By days worked'),
      OptionItem(code: 'NONE', label: 'Not added automatically'),
    ];
    o.lists[OptionLists.gender] = const [OptionItem(code: 'MALE', label: 'Male'), OptionItem(code: 'FEMALE', label: 'Female')];
    o.lists[OptionLists.employmentType] = const [
      OptionItem(code: 'FULL_TIME', label: 'Full time'), OptionItem(code: 'DAILY_WAGE', label: 'Daily wage'),
    ];
  });
  tearDown(Get.reset);

  Future<void> pump(WidgetTester tester, Widget screen, String name, {double height = 1800}) async {
    tester.view.physicalSize = Size(412 * 2, height * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(GetMaterialApp(
      theme: ThemeData(fontFamily: 'Roboto', useMaterial3: true),
      home: RepaintBoundary(key: const ValueKey('shot'), child: screen),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    final ex = tester.takeException();
    if (ex != null) debugPrint('EX: $ex');
    expect(ex, isNull);
    if (shots) {
      await expectLater(find.byKey(const ValueKey('shot')), matchesGoldenFile('../../build/leave_shots/$name.png'));
    }
  }

  testWidgets('my leave shows balances, team tools and my requests', (tester) async {
    await pump(tester, LeaveHomeScreen(service: FakeLeave()), 'home');
    expect(find.text('Casual leave'), findsWidgets);
    expect(find.text('8'), findsOneWidget); // casual available
    expect(find.text('Approve leave'), findsOneWidget);
    expect(find.text('Team leave calendar'), findsOneWidget);
    expect(find.text('Leave settings'), findsOneWidget);
    expect(find.text('2 paid, 2 unpaid'), findsNothing);
    expect(find.text('3 paid, 2 unpaid'), findsOneWidget);
  });

  testWidgets('tapping my request opens its detail with cancel', (tester) async {
    await pump(tester, LeaveHomeScreen(service: FakeLeave()), 'home_tmp');
    await tester.tap(find.text('Family function in village'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 300));
    if (shots) {
      await expectLater(find.byKey(const ValueKey('shot')), matchesGoldenFile('../../build/leave_shots/request_sheet.png'));
    }
    expect(find.text('Cancel leave'), findsOneWidget);
  });

  testWidgets('apply shows the preview with unpaid days and skipped off days', (tester) async {
    final api = FakeLeave();
    await pump(
      tester,
      ApplyLeaveScreen(
        balances: [for (final b in balances) LeaveBalance.fromJson(b)],
        service: api,
        initialFrom: DateTime(2026, 12, 24),
        initialTo: DateTime(2026, 12, 28),
      ),
      'apply',
      height: 1500,
    );
    expect(api.calls, contains('preview 1'));
    expect(find.text('Not enough balance: the extra days will be unpaid'), findsOneWidget);
    expect(find.textContaining('27 Dec'), findsOneWidget);
    expect(find.text('Send for approval'), findsOneWidget);
  });

  testWidgets('approvals list leave and comp off with actions', (tester) async {
    await pump(tester, LeaveApprovalsScreen(service: FakeLeave()), 'approvals', height: 1500);
    expect(find.text('Ramu Prasad'), findsOneWidget);
    expect(find.text('Approve'), findsNWidgets(2));
    expect(find.text('Decide the cancel'), findsOneWidget);
    await tester.tap(find.text('Comp off (1)'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 300));
    if (shots) {
      await expectLater(find.byKey(const ValueKey('shot')), matchesGoldenFile('../../build/leave_shots/approvals_comp_off.png'));
    }
    expect(find.text('Raju Driver'), findsOneWidget);
  });

  testWidgets('comp off lists worked off days to ask for', (tester) async {
    final api = FakeLeave();
    await pump(tester, CompOffScreen(service: api), 'comp_off', height: 1300);
    expect(find.text('Ask'), findsNWidgets(2));
    expect(find.text('Waiting for approval'), findsOneWidget);
  });

  testWidgets('team calendar shows counts and who is on leave', (tester) async {
    await pump(tester, LeaveCalendarScreen(service: FakeLeave(), initialMonth: DateTime(2026, 12)), 'calendar', height: 1700);
    expect(find.text('Geeta Devi'), findsOneWidget);
    await tester.tap(find.text('22'));
    await tester.pump();
    expect(find.text('Mohan Lal'), findsNothing);
    expect(find.text('Ramu Prasad'), findsOneWidget);
  });

  testWidgets('settings list types with their rules', (tester) async {
    await pump(
      tester,
      LeaveSettingsScreen(service: FakeLeave(), staff: const [StaffModel(staffId: 4, firstName: 'Ramu', lastName: 'Prasad')]),
      'settings',
      height: 1300,
    );
    expect(find.text('12 a year, added monthly'), findsOneWidget);
    expect(find.text('1 for every 20 days worked · up to 30 carried forward'), findsOneWidget);
    expect(find.text('Add leave type'), findsOneWidget);
    expect(find.byType(Switch), findsNWidgets(6));
  });

  testWidgets('leave type form', (tester) async {
    await pump(
      tester,
      LeaveTypeFormScreen(
        service: FakeLeave(),
        type: LeaveTypeItem.fromJson({'leaveTypeId': 3, 'code': 'EARNED', 'name': 'Earned leave', 'short': 'EL', 'paid': true,
          'accrual': 'PER_DAYS_WORKED', 'daysWorkedPerLeave': 20, 'carryForwardMax': 30, 'encashable': true, 'active': true}),
      ),
      'type_form',
      height: 2000,
    );
    expect(find.text('Days worked for 1 leave'), findsOneWidget);
    expect(find.text('Can be encashed at exit'), findsOneWidget);
  });
}
