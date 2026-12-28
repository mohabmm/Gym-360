import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/features/billing/presentation/screens/revenue_dashboard_screen.dart';
import 'package:gymapp_gym/features/classes/presentation/screens/class_list_screen.dart';
import 'package:gymapp_gym/features/exercises/presentation/screens/custom_exercise_screen.dart';
import 'package:gymapp_gym/features/staff/presentation/screens/permission_matrix_screen.dart';
import 'package:gymapp_gym/features/staff/presentation/screens/staff_list_screen.dart';

import '../../helpers/desk_server.dart';
import '../../integration/helpers/test_api_client.dart';

final _classes = ApiEndpoints.gymClasses(kGym);
final _staff = ApiEndpoints.gymStaff(kGym);

void main() {
  _revenueTests();
  _peopleAndClassTests();
  _permissionTests();
  _exerciseTests();
}

/// PaymentDto. Written down on the 26th; [paidAt] is when the money came in.
Map<String, dynamic> _payment(String id, {String status = 'Completed', String? paidAt}) => {
      'id': id,
      'gymId': kGymId,
      'memberId': 'm-1',
      'amount': 3650,
      'currency': 'EGP',
      'paymentMethod': 'Cash',
      'purpose': 'SessionPackage',
      'referenceId': null,
      'status': status,
      'receiptNumber': 'R-1',
      'recordedBy': kDeskId,
      'voidReason': null,
      'paidAt': paidAt,
      'createdAt': '2026-12-26T09:00:00',
      'memberName': 'منى علي',
    };

DeskServer _revenue(Map<String, Object?> total) => DeskServer()
  ..answersGet(ApiEndpoints.payments, {
    'items': [_payment('p-1', paidAt: '2026-12-20T10:00:00'), _payment('p-2', status: 'Voided')],
    'page': 1,
    'pageSize': 100,
    'totalCount': 140,
    'totalPages': 2,
  })
  ..answersGet(ApiEndpoints.revenue, total);

void _revenueTests() {
  testWidgets('revenue shows the period total, every payment counted, and each by the day it was paid', (tester) async {
    await _revenue({'totalRevenue': 182500, 'currency': 'EGP', 'from': '2026-12-01', 'to': '2026-12-27'})
        .open(tester, const RevenueDashboardScreen(), role: 'owner');

    for (final text in ['182,500 ج.م', '140', '3,650 ج.م · باقة حصص · 20/12/2026', '3,650 ج.م · باقة حصص · 26/12/2026', 'مكتمل', 'ملغي']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
  });

  testWidgets('a total that did not come is a dash, not zero pounds', (tester) async {
    final refused = _revenue(const {});
    final missing = DeskServer()
      ..answersGet(ApiEndpoints.payments, {'items': <Object>[], 'totalCount': 0})
      ..refusesGet(ApiEndpoints.revenue, 500, 'SERVER_ERROR');
    for (final server in [refused, missing]) {
      await server.open(tester, RevenueDashboardScreen(key: UniqueKey()), role: 'owner');

      expect(find.text('—'), findsOneWidget);
      expect(find.text('0 ج.م'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('last month asks for the payments and the total of the same days', (tester) async {
    final server = _revenue({'totalRevenue': 10});
    await server.open(tester, const RevenueDashboardScreen(), role: 'owner');
    server.api.adapter.recorded.clear();
    await tester.tap(find.text('الشهر الماضي'));
    await tester.pumpAndSettle();

    final now = DateTime.now();
    String day(DateTime d) => d.toIso8601String().split('T').first;
    final asked = {for (final r in server.api.adapter.recorded) r.path: (r.q('from'), r.q('to'))};
    final lastMonth = (day(DateTime(now.year, now.month - 1)), day(DateTime(now.year, now.month, 0)));
    expect(asked, {ApiEndpoints.payments: lastMonth, ApiEndpoints.revenue: lastMonth});
  });
}

void _peopleAndClassTests() {
  testWidgets('a class shows its coach, its hour and its seats taken', (tester) async {
    final server = DeskServer()
      ..answersGet(_classes, [
        {
          'id': 'c-1',
          'gymId': kGymId,
          'name': 'يوجا',
          'description': null,
          'trainerId': 't-1',
          'trainerName': 'سارة محمد',
          'schedule': {'dayOfWeek': 'monday', 'startTime': '18:30:00', 'durationMinutes': 60, 'isRecurring': true},
          'capacity': 12,
          'waitlistEnabled': true,
          'status': 'Active',
          'bookedCount': 9,
          'createdAt': '2026-12-01T09:00:00Z',
        },
      ]);
    await server.open(tester, const ClassListScreen());

    for (final text in ['يوجا', 'سارة محمد', 'الإثنين · 18:30', '9/12']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.byIcon(Icons.add), findsNothing, reason: 'reception does not create classes');
  });

  testWidgets('staff are listed by name and by role, in Arabic', (tester) async {
    Map<String, dynamic> person(String id, String role, String name) =>
        {'id': id, 'gymId': kGymId, 'userId': 'u-$id', 'role': role, 'firstName': name, 'lastName': 'سمير', 'email': '$id@gym.eg'};
    final server = DeskServer()
      ..answersGet(_staff, [person('1', 'Owner', 'أحمد'), person('2', 'Manager', 'هبة'), person('3', 'Receptionist', 'نور')]);
    await server.open(tester, const StaffListScreen(), role: 'owner');

    for (final (name, role) in [('أحمد سمير', 'مالك'), ('هبة سمير', 'مدير'), ('نور سمير', 'موظف استقبال')]) {
      final row = find.widgetWithText(ListTile, name);
      expect(find.descendant(of: row, matching: find.text(role)), findsOneWidget, reason: name);
    }
  });

  testWidgets('classes and staff that did not load are an error, not an empty gym', (tester) async {
    for (final (path, screen, empty) in [
      (_classes, const ClassListScreen(), 'لا توجد حصص'),
      (_staff, const StaffListScreen(), 'لا يوجد موظفون'),
    ]) {
      await (DeskServer()..refusesGet(path, 500, 'SERVER_ERROR')).open(tester, screen, role: 'owner');

      expect(find.byType(AppErrorWidget), findsOneWidget, reason: path);
      expect(find.text(empty), findsNothing);
      await tester.pumpWidget(const SizedBox());
    }
  });
}

void _permissionTests() {
  testWidgets('the permission table says who may do what: owner, manager, reception', (tester) async {
    await DeskServer().open(tester, const PermissionMatrixScreen(), role: 'owner');

    final rows = tester.widget<DataTable>(find.byType(DataTable)).rows;
    final table = {
      for (final row in rows)
        ((row.cells.first.child) as Text).data: [
          for (final cell in row.cells.skip(1)) (cell.child as Icon).icon == Icons.check_circle,
        ],
    };
    expect(table['حذف عضو'], [true, false, false]);
    expect(table['عرض الإيرادات'], [true, true, false]);
    expect(table['تعيين باقة'], [true, true, true]);
    expect(table.keys.where((label) => RegExp('[A-Za-z]').hasMatch(label!)), isEmpty, reason: 'every row is in Arabic');
  });
}

void _exerciseTests() {
  const name = 'سكوات على بنش';
  final mine = {
    'id': 'e-1',
    'name': name,
    'nameAr': null,
    'description': 'نزول بطيء',
    'muscleGroups': ['Legs'],
    'equipment': 'Other',
    'category': 'Strength',
    'scope': 'GymSpecific',
    'gymId': kGymId,
    'isActive': true,
  };

  Future<void> add(WidgetTester tester, DeskServer server) async {
    await server.open(tester, const CustomExerciseScreen(), role: 'owner');
    await tester.enterText(find.byType(TextField).first, ' $name ');
    await tester.tap(find.widgetWithText(AppButton, 'إضافة تمرين'));
    await tester.pumpAndSettle();
  }

  testWidgets("a new exercise goes to this gym's own list, with values the server knows", (tester) async {
    final server = DeskServer()..answersGet(ApiEndpoints.customExercises, [mine]);
    server.api.adapter.onPost(ApiEndpoints.exercises, respond: (_) => server.api.adapter.created('e-1'));
    await add(tester, server);

    expect(server.lastSent, {
      'name': name,
      'description': '',
      'muscleGroups': ['FullBody'],
      'equipment': 'None',
      'category': 'Strength',
      'scope': 'GymSpecific',
      'gymId': kGymId,
    });
    expect(find.text(name), findsOneWidget, reason: 'in the list, and the form is empty again');
    expect(find.text('نزول بطيء'), findsOneWidget);
  });

  testWidgets('a refused exercise says why and stays in the form', (tester) async {
    final server = DeskServer()
      ..answersGet(ApiEndpoints.customExercises, <Object>[])
      ..refusesPost(ApiEndpoints.exercises, 500, 'SERVER_ERROR');
    await add(tester, server);

    expect(find.text('حصلت مشكلة في السيرفر. جرّب تاني بعد شوية.'), findsOneWidget);
    expect(find.text(' $name '), findsOneWidget);
  });
}
