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
  group('food', _dayAndSearchTests);
  group('leaving before the answer comes', _leavingTests);
}

/// The day's log with these foods in one breakfast; the server knows each by its place in it.
void _ate(MemberApp app, List<String> foods) => app.server.answers[ApiEndpoints.foodLog] = {
      ...Samples.foodLog(),
      'meals': [
        {
          'id': 'meal-1',
          'mealType': 'Breakfast',
          'foodItems': [
            for (final name in foods) {'name': name, 'quantity': 100, 'unit': 'g', 'calories': 100, 'protein': 1, 'carbs': 1, 'fat': 1},
          ],
        },
      ],
    };

/// The member saved it, went to another screen on a slow line and came back: a log without it
/// had them write it twice.
void _leavingTests() {
  memberTest('a glass of water is in the day when the member comes back', (tester, app) async {
    _drank(app, [500]);
    await app.open(tester);
    await app.go(tester, AppRoutes.waterTracker);
    final answer = app.server.hold('POST', ApiEndpoints.waterLog);
    await app.tap(tester, find.text('250 مل'));
    await app.go(tester, AppRoutes.home);

    _drank(app, [500, 250]);
    answer();
    await MemberApp.settle(tester);
    await app.go(tester, AppRoutes.waterTracker);

    expect(find.text('0.75 لتر'), findsOneWidget);
  });

  memberTest('a food is in the day once saved, also when the member touches beside the sheet meanwhile', (tester, app) async {
    app.server.answers[ApiEndpoints.foodDatabase] = [Samples.foodItem()];
    await app.open(tester, language: 'en');
    await app.go(tester, AppRoutes.nutrition);
    await app.tap(tester, find.text('Add Food'));
    await tester.enterText(find.byType(TextField).first, 'r');
    await MemberApp.settle(tester);
    await app.tap(tester, find.byType(ListTile).last);
    final answer = app.server.hold('POST', ApiEndpoints.foodLog);
    await app.tap(tester, find.widgetWithText(FilledButton, 'Add'));
    await tester.tapAt(const Offset(300, 20));
    await MemberApp.settle(tester);
    expect(find.byType(TextField), findsWidgets, reason: 'it waits for its answer, and says so if it is refused');

    _ate(app, ['Rice']);
    answer();
    await MemberApp.settle(tester);

    expect(find.text('Rice'), findsOneWidget);
  });

  memberTest('a food taken out is gone when the member comes back, so the next one cannot be taken out by mistake',
      (tester, app) async {
    _ate(app, ['Rice', 'Eggs']);
    await app.open(tester, language: 'en');
    await app.go(tester, AppRoutes.nutrition);
    final answer = app.server.hold('DELETE', '${ApiEndpoints.foodLog}/meals/meal-1/items/0');
    await app.tap(tester, find.byIcon(Icons.delete_outline).first);
    await app.go(tester, AppRoutes.home);

    _ate(app, ['Eggs']);
    answer();
    await MemberApp.settle(tester);
    await app.go(tester, AppRoutes.nutrition);

    expect(find.text('Rice'), findsNothing);
    expect(find.text('Eggs'), findsOneWidget);
  });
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
  memberTest('a glass pressed by mistake is taken back, on home too', (tester, app) async {
    _drank(app, [500, 250]);
    app.server.answers[ApiEndpoints.myMealsToday] = _aDiet;
    await app.open(tester);
    await app.tap(tester, find.text('0.75 لتر'));
    final takeBack = find.byTooltip('امسح الكوباية');
    app.server.refuse(ApiEndpoints.waterEntry('w1'), 500);
    await app.tap(tester, takeBack.first);
    expect(find.text('حصلت مشكلة. جرّب تاني بعد شوية.'), findsOneWidget);

    app.server.recover(ApiEndpoints.waterEntry('w1'));
    _drank(app, [500]);
    await app.tap(tester, takeBack.first);
    expect(app.server.sent('DELETE', ApiEndpoints.waterEntry('w1')), hasLength(2), reason: 'the newest glass is on top');
    expect(find.text('0.5 لتر'), findsOneWidget);

    await app.tap(tester, find.byType(BackButton));
    expect(find.text('0.5 لتر'), findsOneWidget);
  });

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
    expect(find.text('ماقدرناش نحفظ الإضافة. جرّب تاني.'), findsOneWidget);

    app.server.recover(ApiEndpoints.waterLog);
    await app.tap(tester, find.text('250 مل'));
    expect(app.server.sent('POST', ApiEndpoints.waterLog), hasLength(2));
  });

  memberTest('water that did not load can be asked for again, and pulled down later', (tester, app) async {
    _drank(app, [500]);
    app.server.refuse(ApiEndpoints.waterLog, 500);
    await app.open(tester);
    await app.go(tester, AppRoutes.waterTracker);
    expect(find.text('ماقدرناش نحمّل متابعة الماء. جرّب تاني.'), findsOneWidget);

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
  memberTest('the diet pulled down with no signal says so and stays', (tester, app) async {
    app.server.answers[ApiEndpoints.myMealPlan] = DietDay.three().plan();
    await app.open(tester);
    await app.go(tester, AppRoutes.mealPlan);
    expect(find.text('تخسيس بأكل مصري'), findsWidgets);
    app.server.refuse(ApiEndpoints.myMealPlan, 503);

    await tester.fling(find.byType(ListView).last, const Offset(0, 2500), 4000);
    await MemberApp.settle(tester);

    expect(find.text('معرفناش نحدّث دلوقتي. دي آخر بيانات اتحمّلت.'), findsOneWidget);
    expect(find.text('تخسيس بأكل مصري'), findsWidgets);
  });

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
    expect(find.text('Something went wrong. Please try again in a bit.'), findsOneWidget);
    expect(add, findsOneWidget);

    app.server.recover(ApiEndpoints.foodLog);
    await app.tap(tester, add);
    expect(app.server.sent('POST', ApiEndpoints.foodLog), hasLength(2));
    expect(add, findsNothing, reason: 'saved: the sheet closes');
  });
}

void _dayAndSearchTests() {
  memberTest('a new search lets go of the food picked before it: Add would have logged that one', (tester, app) async {
    app.server.answers[ApiEndpoints.foodDatabase] = [Samples.foodItem()];
    await app.open(tester, language: 'en');
    await app.go(tester, AppRoutes.nutrition);
    await app.tap(tester, find.text('Add Food'));
    await tester.enterText(find.byType(TextField).first, 'rice');
    await MemberApp.settle(tester);
    await app.tap(tester, find.byType(ListTile).last);
    final add = find.widgetWithText(FilledButton, 'Add');
    expect(add, findsOneWidget);

    app.server.answers[ApiEndpoints.foodDatabase] = <dynamic>[];
    await tester.enterText(find.byType(TextField).first, 'eggs');
    await MemberApp.settle(tester);

    expect(add, findsNothing);
  });

  memberTest('a day that did not load says so and can be asked for again', (tester, app) async {
    app.server.refuse(ApiEndpoints.foodLog, 500);
    await app.open(tester);
    await app.go(tester, AppRoutes.nutrition);
    expect(find.text('ماقدرناش نحمّل سجل التغذية. جرّب تاني.'), findsOneWidget);

    app.server.recover(ApiEndpoints.foodLog);
    await app.tap(tester, find.text('إعادة المحاولة'));
    expect(find.text('Ful medames'), findsOneWidget);
  });
}
