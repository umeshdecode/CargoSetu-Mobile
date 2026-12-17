import 'dart:io';

import 'package:cargo_setu/attendance/models/attendance_models.dart';
import 'package:cargo_setu/attendance/screens/approvals_screen.dart';
import 'package:cargo_setu/attendance/screens/attendance_home_screen.dart';
import 'package:cargo_setu/attendance/screens/attendance_settings_screen.dart';
import 'package:cargo_setu/attendance/screens/holidays_screen.dart';
import 'package:cargo_setu/attendance/screens/mark_attendance_screen.dart';
import 'package:cargo_setu/attendance/screens/my_attendance_screen.dart';
import 'package:cargo_setu/attendance/screens/team_board_screen.dart';
import 'package:cargo_setu/attendance/services/attendance_service.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/services/session_service.dart';
import 'package:cargo_setu/staff_management/models/hr_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

/// Set SHOTS=1 to also write screenshots to build/attendance_shots.
final bool shots = Platform.environment['SHOTS'] == '1';

class FakeSession extends SessionService {
  @override
  void onInit() {
    roles.value = ['COMPANY_ADMIN'];
    currentStaffId.value = 3;
  }
}

Map<String, dynamic> st(String code, String label, String color, String short) =>
    {'code': code, 'label': label, 'color': color, 'short': short};

final present = st('PRESENT', 'Present', '#16A34A', 'P');
final absent = st('ABSENT', 'Absent', '#DC2626', 'A');
final half = st('HALF_DAY', 'Half day', '#F59E0B', 'HD');
final weekOff = st('WEEK_OFF', 'Week off', '#94A3B8', 'WO');
final holiday = st('HOLIDAY', 'Holiday', '#8B5CF6', 'H');
final notMarked = st('NOT_MARKED', 'Not punched yet', '#64748B', '-');
final onDuty = st('ON_DUTY', 'On duty (travel / site)', '#0EA5E9', 'OD');

final shift = {
  'shiftId': 1, 'name': 'General shift', 'startTime': '09:30:00', 'endTime': '18:30:00', 'graceMinutes': 15,
  'halfDayMinutes': 240, 'fullDayMinutes': 480, 'weekOffs': ['SUN'], 'weekOffLabels': ['Sunday'], 'isDefault': true,
};

class FakeAttendance extends AttendanceService {
  FakeAttendance({this.punchedIn = true});
  final bool punchedIn;
  final List<String> calls = [];

  @override
  List<PunchDraft> queued() => const [];
  @override
  Future<List<String>> flushQueue() async => const [];

  @override
  Future<TodayInfo> today() async => TodayInfo.fromJson({
        'date': '2026-12-16', 'now': DateTime.now().toIso8601String(),
        'status': present, 'punchedIn': punchedIn, 'canPunchIn': !punchedIn, 'canPunchOut': punchedIn,
        'openSince': '2026-12-16T09:52:00', 'firstIn': '2026-12-16T09:52:00', 'workedMinutes': 245, 'lateMinutes': 22,
        'outsideSite': false, 'shift': shift, 'selfieRequired': false, 'pendingRequests': 1,
        'nextHoliday': {'holidayId': 9, 'date': '2026-12-25', 'name': 'Christmas', 'type': 'FESTIVAL', 'typeLabel': 'Festival'},
        'punches': [
          {'punchId': 1, 'type': 'IN', 'time': '2026-12-16T09:52:00', 'source': 'APP', 'siteName': 'Andheri godown',
            'latitude': 19.11, 'longitude': 72.86, 'address': 'Marol, Andheri East, Mumbai'},
        ],
      });

  @override
  Future<MonthInfo> month({int? staffId, required DateTime month}) async {
    final days = <Map<String, dynamic>>[];
    for (var d = 1; d <= 31; d++) {
      final date = DateTime(2026, 12, d);
      Map<String, dynamic>? s;
      if (d > 16) {
        s = d == 25 ? holiday : (date.weekday == DateTime.sunday ? weekOff : null);
      } else if (date.weekday == DateTime.sunday) {
        s = weekOff;
      } else if (d == 16) {
        s = present;
      } else if (d == 4) {
        s = absent;
      } else if (d == 10) {
        s = half;
      } else if (d == 11) {
        s = onDuty;
      } else {
        s = present;
      }
      days.add({'date': dayKey(date), 'status': s, 'lateMinutes': d == 8 ? 25 : 0, 'missedOut': d == 9,
        if (d == 25) 'holidayName': 'Christmas'});
    }
    return MonthInfo.fromJson({
      'staff': {'staffId': staffId ?? 4, 'name': 'Ramu Prasad', 'employeeCode': 'SR-E0003'},
      'month': '2026-12', 'shift': shift, 'days': days,
      'summary': {
        'counts': [
          {...present, 'count': 11}, {...half, 'count': 1}, {...onDuty, 'count': 1}, {...absent, 'count': 1},
          {...weekOff, 'count': 2},
        ],
        'paidDays': 15.5, 'workedMinutes': 6120, 'lateDays': 1, 'missedOutDays': 1,
      },
    });
  }

  @override
  Future<DayDetail> day({int? staffId, required DateTime date}) async => DayDetail.fromJson({
        'staff': {'staffId': 4, 'name': 'Ramu Prasad'},
        'date': dayKey(date), 'status': present, 'firstIn': '2026-12-09T09:31:00', 'lastOut': '2026-12-09T18:30:00',
        'workedMinutes': 539, 'missedOut': true, 'canRequestCorrection': true,
        'punches': [
          {'punchId': 3, 'type': 'IN', 'time': '2026-12-09T09:31:00', 'source': 'APP', 'address': 'Marol, Mumbai',
            'latitude': 19.1, 'longitude': 72.8, 'hasSelfie': true},
          {'punchId': 4, 'type': 'OUT', 'time': '2026-12-09T18:30:00', 'source': 'SYSTEM', 'sourceLabel': 'Closed by system',
            'note': 'Punch-out missed'},
        ],
        'requests': [],
      });

  @override
  Future<BoardInfo> board({DateTime? date}) async => BoardInfo.fromJson({
        'date': '2026-12-16',
        'counts': {'total': 5, 'in': 2, 'present': 3, 'notMarked': 1, 'absent': 0, 'off': 1, 'late': 1, 'outside': 1},
        'canMark': true, 'canApprove': true,
        'staff': [
          {'staffId': 6, 'name': 'Raju Driver', 'designation': 'Driver', 'mobile': '+919876500013', 'status': notMarked},
          {'staffId': 4, 'name': 'Ramu Prasad', 'designation': 'Packer', 'status': present, 'in': true,
            'firstIn': '2026-12-16T09:52:00', 'lateMinutes': 22, 'outsideSite': true,
            'lastPunch': {'type': 'IN', 'time': '2026-12-16T09:52:00', 'latitude': 19.2, 'longitude': 72.9}},
          {'staffId': 5, 'name': 'Mohan Lal', 'designation': 'Helper', 'status': onDuty, 'manual': true},
          {'staffId': 3, 'name': 'Sunil Yadav', 'designation': 'Supervisor', 'status': present, 'in': true,
            'firstIn': '2026-12-16T09:20:00'},
          {'staffId': 7, 'name': 'Geeta Devi', 'designation': 'Accountant', 'status': st('ON_LEAVE', 'On leave', '#14B8A6', 'L')},
        ],
      });

  @override
  Future<(List<CorrectionRequest>, int)> requests({required bool mine, String? status}) async => ([
        CorrectionRequest.fromJson({
          'requestId': 1, 'staffId': 4, 'staffName': 'Ramu Prasad', 'workDate': '2026-12-15', 'inTime': '09:30:00',
          'outTime': '18:45:00', 'reason': 'Phone battery was dead', 'status': 'PENDING',
          'statusLabel': 'Waiting for approval', 'color': '#F59E0B',
        }),
      ], 1);

  @override
  Future<HolidayYear> holidays(int year) async => HolidayYear.fromJson({
        'year': 2026, 'canEdit': true,
        'holidays': [
          {'holidayId': 1, 'date': '2026-01-26', 'name': 'Republic Day', 'type': 'NATIONAL', 'typeLabel': 'National holiday', 'color': '#EA580C'},
          {'holidayId': 2, 'date': '2026-03-04', 'name': 'Holi', 'type': 'FESTIVAL', 'typeLabel': 'Festival', 'color': '#8B5CF6'},
          {'holidayId': 3, 'date': '2026-08-15', 'name': 'Independence Day', 'type': 'NATIONAL', 'typeLabel': 'National holiday', 'color': '#EA580C'},
          {'holidayId': 4, 'date': '2026-10-02', 'name': 'Gandhi Jayanti', 'type': 'NATIONAL', 'typeLabel': 'National holiday', 'color': '#EA580C'},
          {'holidayId': 5, 'date': '2026-11-08', 'name': 'Diwali', 'type': 'FESTIVAL', 'typeLabel': 'Festival', 'color': '#8B5CF6'},
          {'holidayId': 6, 'date': '2026-12-25', 'name': 'Christmas', 'type': 'OPTIONAL', 'typeLabel': 'Optional (restricted)', 'color': '#0EA5E9', 'counts': false},
        ],
      });

  @override
  Future<AttendanceSetup> setup() async => AttendanceSetup.fromJson({
        'settings': {'selfieRequired': true, 'geofenceOn': true, 'autoCloseAfterMinutes': 240},
        'canEdit': true,
        'shifts': [
          shift,
          {'shiftId': 2, 'name': 'Night loading', 'startTime': '22:00:00', 'endTime': '06:00:00', 'overnight': true,
            'weekOffs': ['SAT', 'SUN'], 'weekOffLabels': ['Saturday', 'Sunday']},
        ],
        'sites': [
          {'siteId': 1, 'name': 'Andheri godown', 'address': 'Marol, Andheri East', 'latitude': 19.11, 'longitude': 72.87, 'radiusM': 200},
        ],
      });

  @override
  Future<MarkResult> mark({required DateTime date, required String status, required List<int> staffIds,
      String? note, double? latitude, double? longitude}) async {
    calls.add('mark:$status:${staffIds.join(',')}');
    return const MarkResult(1, []);
  }
}

void main() {
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (call) async => '/tmp/gs_att');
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
    o.lists[OptionLists.attendanceStatus] = [
      const OptionItem(code: 'PRESENT', label: 'Present', meta: {'markable': true, 'color': '#16A34A'}),
      const OptionItem(code: 'HALF_DAY', label: 'Half day', meta: {'markable': true, 'color': '#F59E0B'}),
      const OptionItem(code: 'ABSENT', label: 'Absent', meta: {'markable': true, 'color': '#DC2626'}),
      const OptionItem(code: 'ON_DUTY', label: 'On duty', meta: {'markable': true, 'color': '#0EA5E9'}),
      const OptionItem(code: 'WEEK_OFF', label: 'Week off'),
    ];
    o.lists[OptionLists.holidayType] = const [
      OptionItem(code: 'NATIONAL', label: 'National holiday'),
      OptionItem(code: 'FESTIVAL', label: 'Festival', isDefault: true),
    ];
    o.lists[OptionLists.weekDay] = const [
      OptionItem(code: 'MON', label: 'Monday'), OptionItem(code: 'SAT', label: 'Saturday'),
      OptionItem(code: 'SUN', label: 'Sunday', isDefault: true),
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
    final ex = tester.takeException(); if (ex != null) { debugPrint("EX: $ex"); } expect(ex, isNull);
    if (shots) {
      await expectLater(find.byKey(const ValueKey('shot')), matchesGoldenFile('../../build/attendance_shots/$name.png'));
    }
  }

  const manager = MyAccess(staffId: 3, scopes: {
    'ATTENDANCE_READ': 'TEAM', 'ATTENDANCE_APPROVE': 'TEAM', 'ATTENDANCE_MARK': 'TEAM', 'ATTENDANCE_SETTINGS': 'COMPANY',
  });

  testWidgets('home shows the punch card and team tools for a manager', (tester) async {
    await pump(tester, AttendanceHomeScreen(service: FakeAttendance(), access: manager), 'home_manager');
    expect(find.text('Punch out'), findsOneWidget);
    expect(find.text('Team today'), findsOneWidget);
    expect(find.text('Mark crew attendance'), findsOneWidget);
    expect(find.text('Andheri godown'), findsOneWidget);
  });

  testWidgets('home for a field worker has no team tools', (tester) async {
    await pump(tester, AttendanceHomeScreen(service: FakeAttendance(punchedIn: false), access: const MyAccess(staffId: 4)),
        'home_worker');
    expect(find.text('Punch in'), findsWidgets);
    expect(find.text('Team today'), findsNothing);
    expect(find.text('My attendance'), findsOneWidget);
  });

  testWidgets('month calendar shows statuses and summary', (tester) async {
    await pump(tester, MyAttendanceScreen(service: FakeAttendance(), initialMonth: DateTime(2026, 12)), 'month');
    expect(find.text('15.5'), findsOneWidget);
    expect(find.text('HD'), findsOneWidget);
    await tester.tap(find.text('9'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 300));
    if (shots) {
      await expectLater(find.byKey(const ValueKey('shot')), matchesGoldenFile('../../build/attendance_shots/day_sheet.png'));
    }
    expect(find.text('Ask for correction'), findsOneWidget);
    expect(find.text('Punch-out missed'), findsWidgets);
  });

  testWidgets('team board counts and rows', (tester) async {
    await pump(tester, TeamBoardScreen(service: FakeAttendance()), 'team_board');
    expect(find.text('Raju Driver'), findsOneWidget);
    expect(find.text('Outside site'), findsWidgets);
    await tester.tap(find.text('Not punched'));
    await tester.pump();
    expect(find.text('Ramu Prasad'), findsNothing);
  });

  testWidgets('mark crew sends the chosen staff', (tester) async {
    final api = FakeAttendance();
    await pump(tester, MarkAttendanceScreen(service: api), 'mark_crew');
    expect(find.text('Punched from the app'), findsWidgets);
    await tester.tap(find.text('Present').first);
    await tester.tap(find.text('Raju Driver'));
    await tester.pump();
    expect(find.text('Mark 1 staff'), findsOneWidget);
  });

  testWidgets('approvals list shows approve and reject', (tester) async {
    await pump(tester, ApprovalsScreen(mine: false, service: FakeAttendance()), 'approvals', height: 1000);
    expect(find.text('Ramu Prasad'), findsOneWidget);
    expect(find.text('Approve'), findsOneWidget);
    expect(find.text('Reject'), findsOneWidget);
  });

  testWidgets('holidays list with manage actions', (tester) async {
    await pump(tester, HolidaysScreen(service: FakeAttendance()), 'holidays', height: 1200);
    expect(find.text('Diwali'), findsOneWidget);
    expect(find.text('Add holiday'), findsOneWidget);
  });

  testWidgets('settings show rules, shifts and sites', (tester) async {
    await pump(tester, AttendanceSettingsScreen(service: FakeAttendance()), 'settings', height: 1400);
    expect(find.text('Selfie with every punch'), findsOneWidget);
    expect(find.text('Night loading'), findsOneWidget);
    expect(find.text('Andheri godown'), findsOneWidget);
  });
}
