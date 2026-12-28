import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/router.dart';

import '../integration/helpers/diet_day.dart';
import '../integration/helpers/sample_payloads.dart';
import 'member_app.dart';

/// The member's food and water in the whole app: what they press, what reaches the gym's server
/// and what they read when it does not.
void main() {
  MemberApp.setUpPhone();
  group('water', _waterTests);
  group('food', _foodTests);
}

/// Mona's water: [glasses] in ml, the first at 9:00 and one every hour after it.
void _drank(MemberApp app, List<int> glasses, {int target = 3000}) => app.server.answers[ApiEndpoints.waterLog] = {
      ...Samples.waterLog(),
      'totalMl': glasses.fold<int>(0, (sum, ml) => sum + ml),
      'targetMl': target,
      'entries': [
        for (final (i, ml) in glasses.indexed)
          {'id': 'w$i', 'amountMl': ml, 'loggedAt': DateTime(2026, 12, 20, 9 + i).toUtc().toIso8601String()},
      ],
    };

/// Water is on home for a member whose coach gave them a diet.
final _aDiet = {
  'planId': 'diet-1',
  'planName': 'تخسيس',
  'targetCalories': 1800,
  'eatenCalories': 0,
  'meals': [
    {'index': 0, 'meal': dietMeal('Breakfast', 'الفطار: فول', 520), 'alternative': null, 'done': false, 'ateAlternative': false},
  ],
};

void _drinkingTests() {
  memberTest('a glass added from the tracker is on the home card when the member goes back', (tester, app) async {
    _drank(app, [500]);
    app.server.answers[ApiEndpoints.myMealsToday] = _aDiet;
    await app.open(tester);
    await app.tap(tester, find.text('0.5 لتر'));
    expect(app.at, AppRoutes.waterTracker);

    app.server.replies['POST ${ApiEndpoints.waterLog}'] = 'w1';
    _drank(app, [500, 250]);
    await app.tap(tester, find.text('250 مل'));
    expect((app.server.sent('POST', ApiEndpoints.waterLog).single as Map)['amountMl'], 250);
    expect(find.text('0.75 لتر'), findsOneWidget);

    await app.tap(tester, find.byType(BackButton));
    expect(app.at, AppRoutes.home);
    expect(find.text('0.75 لتر'), findsOneWidget);
  });

  for (final (glasses, says) in [(0, 'لا أكواب اليوم'), (1, 'كوب واحد اليوم'), (3, '3 أكواب اليوم'), (10, '10 أكواب اليوم'), (11, '11 كوباً اليوم')]) {
    memberTest('$glasses glasses read "$says"', (tester, app) async {
      _drank(app, List.filled(glasses, 100));
      await app.open(tester);
      await app.go(tester, AppRoutes.waterTracker);

      expect(find.text(says), findsOneWidget);
      expect(find.text('السجل اليومي'), glasses == 0 ? findsNothing : findsOneWidget);
    });
  }

  memberTest('the last eight glasses are listed, the newest first, at the phone\'s time', (tester, app) async {
    _drank(app, [100, 110, 120, 130, 140, 150, 160, 170, 180]);
    await app.open(tester);
    await app.go(tester, AppRoutes.waterTracker);

    final rows = [
      for (final row in tester.widgetList<ListTile>(find.byType(ListTile))) '${(row.title! as Text).data} ${(row.subtitle! as Text).data}',
    ];
    const hours = ['5:00 م', '4:00 م', '3:00 م', '2:00 م', '1:00 م', '12:00 م', '11:00 ص', '10:00 ص'];
    expect(rows, [for (var i = 0; i < 8; i++) '${180 - i * 10} مل ${hours[i]}']);
  });
}

void _waterTroubleTests() {
  memberTest('a day with no goal set still opens', (tester, app) async {
    _drank(app, [500], target: 0);
    await app.open(tester);
    await app.go(tester, AppRoutes.waterTracker);

    expect(find.text('0.5 لتر'), findsOneWidget);
  });

  memberTest('a glass the server refused can be tapped again', (tester, app) async {
    _drank(app, [500]);
    await app.open(tester);
    await app.go(tester, AppRoutes.waterTracker);
    app.server.refuse(ApiEndpoints.waterLog, 500);
    await app.tap(tester, find.text('250 مل'));
    expect(find.text('تعذر حفظ الإضافة. يرجى المحاولة مرة أخرى.'), findsOneWidget);

    app.server.recover(ApiEndpoints.waterLog);
    await app.tap(tester, find.text('250 مل'));
    expect(app.server.sent('POST', ApiEndpoints.waterLog), hasLength(2));
  });

  memberTest('water that did not load can be asked for again, and pulled down later', (tester, app) async {
    _drank(app, [500]);
    app.server.refuse(ApiEndpoints.waterLog, 500);
    await app.open(tester);
    await app.go(tester, AppRoutes.waterTracker);
    expect(find.text('تعذر تحميل متابعة الماء. يرجى المحاولة مرة أخرى.'), findsOneWidget);

    app.server.recover(ApiEndpoints.waterLog);
    await app.tap(tester, find.text('إعادة المحاولة'));
    expect(find.text('0.5 لتر'), findsOneWidget);

    _drank(app, [500, 500]);
    await tester.fling(find.byType(SingleChildScrollView).last, const Offset(0, 2500), 4000);
    await MemberApp.settle(tester);
    expect(find.text('1 لتر'), findsOneWidget);
  });
}

void _waterTests() {
  _drinkingTests();
  _waterTroubleTests();
}

void _foodTests() {
  final delete = find.byIcon(Icons.delete_outline);

  memberTest('a food that could not be taken out says so, stays, and can be tried again', (tester, app) async {
    const food = '${ApiEndpoints.foodLog}/meals/meal-1/items/0';
    await app.open(tester);
    await app.go(tester, AppRoutes.nutrition);
    app.server.refuse(food, 500);
    await app.tap(tester, delete);
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.text('Ful medames'), findsOneWidget);

    app.server.recover(food);
    await app.tap(tester, delete);
    expect(app.server.sent('DELETE', food), hasLength(2));
  });

  memberTest('a food that could not be saved says so and keeps what was typed to try again', (tester, app) async {
    app.server.answers[ApiEndpoints.foodDatabase] = [Samples.foodItem()];
    await app.open(tester, language: 'en');
    await app.go(tester, AppRoutes.nutrition);
    await app.tap(tester, find.text('Add Food'));
    await tester.enterText(find.byType(TextField).first, 'r');
    await MemberApp.settle(tester);
    await app.tap(tester, find.byType(ListTile).last);
    app.server.refuse(ApiEndpoints.foodLog, 500);
    final add = find.widgetWithText(FilledButton, 'Add');
    await app.tap(tester, add);
    expect(find.byType(SnackBar), findsOneWidget);
    expect(add, findsOneWidget);

    app.server.recover(ApiEndpoints.foodLog);
    // The message lies over the button for a few seconds.
    await tester.pump(const Duration(seconds: 5));
    await MemberApp.settle(tester);
    await app.tap(tester, add);
    expect(app.server.sent('POST', ApiEndpoints.foodLog), hasLength(2));
    expect(add, findsNothing, reason: 'saved: the sheet closes');
  });

  memberTest('a day that did not load says so and can be asked for again', (tester, app) async {
    app.server.refuse(ApiEndpoints.foodLog, 500);
    await app.open(tester);
    await app.go(tester, AppRoutes.nutrition);
    expect(find.text('تعذر تحميل سجل التغذية. يرجى المحاولة مرة أخرى.'), findsOneWidget);

    app.server.recover(ApiEndpoints.foodLog);
    await app.tap(tester, find.text('إعادة المحاولة'));
    expect(find.text('Ful medames'), findsOneWidget);
  });
}
