import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/router.dart';

import '../helpers/desk_app.dart';
import '../helpers/gym_answers.dart';
import '../integration/helpers/test_api_client.dart';

const _page = '/classes/$kClassId';
final _class = ApiEndpoints.gymClassById(kGym, const ClassId(kClassId));
final _classes = ApiEndpoints.gymClasses(kGym);

Json _yoga({int booked = 9, String start = '23:15:00'}) => {
      'id': kClassId,
      'gymId': kGymId,
      'name': 'يوجا',
      'description': null,
      'trainerId': kCoachId,
      'trainerName': 'عمر سعيد',
      'schedule': {'dayOfWeek': 'friday', 'startTime': start, 'durationMinutes': 90, 'isRecurring': true},
      'capacity': 12,
      'waitlistEnabled': true,
      'status': 'Active',
      'bookedCount': booked,
      'createdAt': '2026-12-01T09:00:00Z',
    };

extension on DeskApp {
  Future<void> cancelClass({String answer = 'نعم، إلغاء'}) async {
    await tapText('إلغاء');
    await tapText(answer);
  }
}

void main() {
  useDeskPhone();
  _detailTests();
  _cancelTests();
  _timeTests();
  _weekTests();
}

void _detailTests() {
  testWidgets('a class says who came, by name and phone, and its hours past midnight', (tester) async {
    final app = DeskApp(tester);
    app.server
      ..answersGet(_class, _yoga())
      ..answersGet(ApiEndpoints.gymClassAttendance(kGym, const ClassId(kClassId)), [memberJson(app.words)]);
    await app.open(_page);

    for (final text in ['عمر سعيد', '23:15 – 00:45', '9/12', 'منى علي']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.textContaining('+201001234567'), findsOneWidget);
    await app.close();
  });

  testWidgets('a list of who came that did not load is not "nobody came"', (tester) async {
    final app = DeskApp(tester)..server.refusesGet(ApiEndpoints.gymClassAttendance(kGym, const ClassId(kClassId)), 503, 'DOWN');
    await app.open(_page);
    expect(find.text('تعذر تحميل قائمة الحضور'), findsOneWidget);
    expect(find.text('لا يوجد حضور'), findsNothing);
    await app.close();
  });
}

void _cancelTests() {
  testWidgets('cancelling a class asks first; refused, it says why and the class stays', (tester) async {
    final app = DeskApp(tester, role: 'owner');
    app.server.api.adapter.onDelete(_class, respond: (_) => app.server.api.adapter.error(403, code: 'FORBIDDEN'));
    await app.open(_page);
    await app.cancelClass(answer: 'لا');
    expect(app.server.writes, isEmpty);
    await app.cancelClass();
    expect(find.text('ليس لديك صلاحية لتنفيذ هذا الإجراء.'), findsOneWidget);
    expect(app.address, _page);
    await app.close();
  });

  testWidgets('a cancelled class leaves the list', (tester) async {
    final app = DeskApp(tester, role: 'owner')..server.answersGet(_classes, [_yoga()]);
    app.server.api.adapter.onDelete(_class, respond: (_) => app.server.api.adapter.noContent());
    await app.open(RoutePaths.classes);
    await app.tapText('يوجا');
    app.server.api.adapter.instead(_classes).get(<Object>[]);
    await app.cancelClass();
    expect(app.address, RoutePaths.classes);
    expect(find.text('لا توجد حصص'), findsOneWidget);
    expect(find.text('تم إلغاء الحصة'), findsOneWidget);
    await app.close();
  });

  // It was cancelled, and the desk that had gone on to another page read "something went wrong".
  testWidgets('a class cancelled after the desk left its page is said to be cancelled', (tester) async {
    final app = DeskApp(tester, role: 'owner');
    app.server.api.adapter.onDelete(_class, respond: (_) => app.server.api.adapter.noContent());
    await app.open(_page);
    final held = app.hold('DELETE');
    await app.cancelClass();
    await app.go(RoutePaths.members);
    held.release();
    await tester.pumpAndSettle();
    expect(find.text('تم إلغاء الحصة'), findsOneWidget);
    await app.close();
  });
}

void _timeTests() {
  Future<void> pick(WidgetTester tester, DeskApp app, String row, String hour, String minute) async {
    await app.tap(find.byKey(Key(row)));
    await app.tap(find.byIcon(Icons.keyboard_outlined));
    final fields = find.descendant(of: find.byType(TimePickerDialog), matching: find.byType(TextField));
    await tester.enterText(fields.at(0), hour);
    await tester.enterText(fields.at(1), minute);
    await app.tapText('حسنًا');
  }

  testWidgets('a class never ends before it starts, and the hours picked are the ones saved', (tester) async {
    final app = DeskApp(tester, role: 'owner')..server.accepts(_classes);
    await app.open(RoutePaths.createClass);
    await tester.enterText(find.byType(TextFormField).at(0), 'يوجا');
    await app.tap(find.byType(DropdownButtonFormField<String>));
    await app.tapText('عمر سعيد');
    await pick(tester, app, 'class_end', '5', '30');
    expect(find.text('يجب أن يكون وقت الانتهاء بعد وقت البدء'), findsOneWidget, reason: 'it starts at six');
    await app.messageGone();
    await pick(tester, app, 'class_start', '8', '15');
    await app.tap(find.byType(AppButton));

    expect(app.sent('POST', _classes).single!['schedule'], containsPair('startTime', '20:15:00'));
    expect(app.sent('POST', _classes).single!['schedule'], containsPair('durationMinutes', 60));
    await app.close();
  });

  testWidgets('a class without a coach, a name or a seat is not sent', (tester) async {
    final app = DeskApp(tester, role: 'owner');
    await app.open(RoutePaths.createClass);
    await tester.enterText(find.byType(TextFormField).at(1), '٠');
    await app.tap(find.byType(AppButton));
    expect(find.text('مطلوب'), findsNWidgets(2));
    expect(find.text('يجب أن تكون السعة 1 على الأقل'), findsOneWidget);
    expect(app.server.writes, isEmpty);
    await app.close();
  });
}

void _weekTests() {
  Json at(String name, String day, String start) => {
        ..._yoga(),
        'id': 'class-$name',
        'name': name,
        'schedule': {'dayOfWeek': day, 'startTime': start, 'durationMinutes': 60, 'isRecurring': true},
      };

  // They came in the order they were created, each with an hour and no day.
  testWidgets('the classes are in the order of the week, from Saturday, each with its day and hour', (tester) async {
    final app = DeskApp(tester)
      ..server.answersGet(_classes, [
        at('زومبا', 'sunday', '19:30:00'),
        at('يوجا', 'friday', '10:00:00'),
        at('كارديو', 'sunday', '09:00:00'),
        at('بوكسينج', 'saturday', '20:00:00'),
      ]);
    await app.open(RoutePaths.classes);

    final top = {for (final name in ['بوكسينج', 'كارديو', 'زومبا', 'يوجا']) name: tester.getTopLeft(find.text(name)).dy};
    expect(top.values.toList(), [...top.values]..sort());
    for (final when in ['السبت · 20:00', 'الأحد · 09:00', 'الأحد · 19:30', 'الجمعة · 10:00']) {
      expect(find.text(when), findsOneWidget, reason: when);
    }
    await app.close();
  });

  testWidgets('a class page names the day it is on', (tester) async {
    final app = DeskApp(tester)..server.answersGet(_class, _yoga());
    await app.open(_page);
    expect(find.text('الجمعة'), findsOneWidget);
    await app.close();
  });
}
