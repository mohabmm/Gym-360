import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/providers.dart';
import 'package:gymapp_trainee/features/home/data/repositories/home_repository.dart';
import 'package:gymapp_trainee/features/home/presentation/providers/home_providers.dart';
import 'package:gymapp_trainee/features/nutrition/domain/meal_groups.dart';
import 'package:gymapp_trainee/features/nutrition/presentation/providers/nutrition_providers.dart';
import 'package:gymapp_trainee/features/nutrition/presentation/screens/nutrition_log_screen.dart';

import '../../phone/phone_harness.dart';

FoodLogEntryModel _entry(String id, String mealType) =>
    FoodLogEntryModel(id: id, mealType: mealType, name: id, quantity: 100, unit: 'g', calories: 100);

/// A clock the test moves by hand.
class _Clock {
  DateTime now = DateTime(2026, 12, 26, 23, 50);

  late final Override override = nutritionClockProvider.overrideWithValue(() => now);
}

/// Counts how often the server is asked for the water of the day.
class _WaterServer extends Fake implements HomeRepository {
  int asked = 0;

  @override
  Future<WaterLogModel> getTodaysWater({required String userId, required String gymId}) async {
    asked++;
    return WaterLogModel(id: 'w$asked', userId: userId, date: DateTime(2026, 12, 26), totalMl: 500, targetMl: 2000, entries: const []);
  }
}

void main() {
  _logScreenTests();
  _midnightTests();

  test('entries are listed under their meal however the server spells it, in eating order', () {
    final groups = entriesByMeal([
      _entry('tea', 'Snack'),
      _entry('eggs', 'Breakfast'),
      _entry('rice', 'LUNCH'),
      _entry('foul', 'breakfast'),
      _entry('shake', 'PostWorkout'),
    ]);

    expect(groups.keys, ['breakfast', 'lunch', 'snack', 'postworkout'], reason: 'an unknown meal is kept, last');
    expect(groups['breakfast']!.map((e) => e.id), ['eggs', 'foul']);
    expect(mealTypeLabel('Breakfast', true), 'الإفطار');
    expect(mealTypeLabel('PostWorkout', false), 'PostWorkout');
  });

  test('the food and water logs move to the new day when the member comes back the next morning', () {
    var now = DateTime(2026, 12, 26, 23, 50);
    final container = ProviderContainer(overrides: [nutritionClockProvider.overrideWithValue(() => now)]);
    addTearDown(container.dispose);
    container.listen(selectedNutritionDateProvider, (_, __) {});
    expect(container.read(selectedNutritionDateProvider), DateTime(2026, 12, 26));

    // Next morning the app is opened again: "today" is read again (it is one of the live providers).
    now = DateTime(2026, 12, 27, 8);
    container.invalidate(nutritionTodayProvider);

    expect(container.read(selectedNutritionDateProvider), DateTime(2026, 12, 27));
  });
}

void _logScreenTests() {
  // The server says "Breakfast" and the screen looked for 'breakfast': the log listed nothing.
  // The three figures under the calories ran off a small phone with large text.
  onEveryPhone('the nutrition log lists what was eaten and its figures fit the row', (tester, phone) async {
    final log = FoodLogModel(
      id: 'log',
      userId: 'm1',
      date: DateTime(2026, 12, 26),
      entries: [_entry('eggs', 'Breakfast'), _entry('rice', 'Lunch')],
      totalProtein: 1150,
      totalCarbs: 1310,
      totalFat: 1070,
    );
    await PhoneScene(const NutritionLogScreen(), overrides: [
      authProvider.overrideWith(SignedInMember.new),
      foodLogProvider.overrideWith((ref) async => log),
    ]).show(tester, phone);

    for (final text in ['الإفطار', 'eggs', 'الغداء', 'rice']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expectFits(tester);
  });
}

void _midnightTests() {
  testWidgets('an app left open over midnight moves to the new day by itself, and asks for its water', (tester) async {
    final clock = _Clock();
    final water = _WaterServer();
    final container = ProviderContainer(overrides: [
      clock.override,
      authProvider.overrideWith(SignedInMember.new),
      homeRepositoryProvider.overrideWithValue(water),
    ]);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: Consumer(builder: (_, ref, __) {
        ref.watch(todaysWaterProvider);
        return Text('${ref.watch(selectedNutritionDateProvider).day}', textDirection: TextDirection.ltr);
      }),
    ));
    await tester.pumpAndSettle();
    expect(find.text('26'), findsOneWidget);
    final askedBefore = water.asked;

    clock.now = DateTime(2026, 12, 27, 0, 0, 1);
    await tester.pump(const Duration(minutes: 11));
    await tester.pumpAndSettle();

    expect(find.text('27'), findsOneWidget);
    expect(water.asked, askedBefore + 1, reason: 'the water card on home was still yesterday\'s');
    container.dispose();
  });
}
