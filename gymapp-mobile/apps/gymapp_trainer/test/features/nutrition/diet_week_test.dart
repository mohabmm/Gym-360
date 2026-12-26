import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/features/nutrition/diet/client_diet_strings.dart';
import 'package:gymapp_trainer/features/nutrition/diet/diet_week.dart';

/// A week that ends on Saturday 26 December: [done] meals of [planned] each day.
DietWeek week(List<int> done, {List<int> planned = const [3, 3, 3, 3, 3, 3, 3]}) => DietWeek([
      for (final (i, n) in done.indexed)
        DietDayAdherenceModel(date: DateTime(2026, 12, 20 + i), mealsDone: n, mealsPlanned: planned[i]),
    ]);

String talk(DietWeek w) => const ClientDietStrings(true).weekTalk(w);

void main() {
  test('the day with the fewest meals is the one to ask about', () {
    final w = week([3, 2, 3, 3, 1, 3, 3]);

    expect((w.done, w.planned), (18, 21));
    expect(talk(w), 'اسأله عن الخميس: علّم على وجبة واحدة من 3');
  });

  test('of two equal days, the latest', () {
    expect(week([3, 1, 3, 3, 1, 3, 3]).dayToAskAbout?.date.day, 24);
  });

  test('today does not count until its meals are all ticked', () {
    final going = week([3, 3, 3, 3, 3, 3, 1]);

    expect((going.done, going.planned), (18, 18));
    expect(going.markOf(going.days.last), DietDayMark.open);
    expect(talk(going), startsWith('علّم على كل وجباته'));
  });

  test('days before the plan are not held against the client', () {
    final w = week([0, 0, 0, 3, 3, 2, 0], planned: [0, 0, 0, 3, 3, 3, 3]);

    expect((w.done, w.planned), (8, 9));
    expect(w.markOf(w.days.first), DietDayMark.noPlan);
    expect(talk(w), 'اسأله عن الجمعة: علّم على وجبتين من 3');
  });

  test('nor is the day it was given: that may have been in the evening', () {
    final w = week([0, 0, 0, 0, 0, 1, 0], planned: [0, 0, 0, 0, 0, 3, 3]);

    expect(w.markOf(w.days[5]), DietDayMark.open);
    expect(talk(w), startsWith('الخطة لسه في أول يوم'));
  });

  test('on the first day there is nothing to read yet', () {
    final w = week([0, 0, 0, 0, 0, 0, 1], planned: [0, 0, 0, 0, 0, 0, 3]);
    expect(w.isEmpty, isTrue);
    expect(talk(w), startsWith('الخطة لسه في أول يوم'));
  });

  test('days in a row with nothing ticked ask about the plan, not about one day', () {
    expect(talk(week([3, 3, 3, 3, 0, 0, 0])), startsWith('بقاله يومين ماعلّمش على ولا وجبة'));
    expect(talk(week([3, 3, 3, 0, 0, 0, 1])), 'بقاله 3 أيام ماعلّمش، ورجع النهارده. اسأله إيه اللي وقّفه');
  });

  test('an empty answer from the server breaks nothing', () {
    const w = DietWeek([]);
    expect((w.isEmpty, w.dayToAskAbout, w.silentDays, w.isBackToday), (true, null, 0, false));
  });
}
