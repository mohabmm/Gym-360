import 'package:gymapp_core/gymapp_core.dart';

/// How a day of the client's week went.
enum DietDayMark {
  /// Every meal ticked.
  full,

  /// Some meals, or none, of a day that is over.
  short,

  /// Before the client's first plan.
  noPlan,

  /// Today, while there are still meals to eat: nothing to judge yet.
  open,
}

/// The client's last seven days read as their coach would: which days went well, and the one to
/// ask about. The last day the server sends is today; it counts only once all its meals are ticked.
class DietWeek {
  final List<DietDayAdherenceModel> days;

  const DietWeek(this.days);

  DietDayMark markOf(DietDayAdherenceModel day) {
    if (day.mealsPlanned == 0) return DietDayMark.noPlan;
    if (day.mealsDone >= day.mealsPlanned) return DietDayMark.full;
    return isToday(day) ? DietDayMark.open : DietDayMark.short;
  }

  bool isToday(DietDayAdherenceModel day) => identical(day, days.lastOrNull);

  /// The days that count: over, or already complete.
  Iterable<DietDayAdherenceModel> get _counted =>
      days.where((d) => const {DietDayMark.full, DietDayMark.short}.contains(markOf(d)));

  int get done => _counted.fold(0, (n, d) => n + d.mealsDone);

  int get planned => _counted.fold(0, (n, d) => n + d.mealsPlanned);

  /// The first day of the plan is still going: there is no week to read.
  bool get isEmpty => planned == 0;

  Iterable<DietDayAdherenceModel> get _short => days.where((d) => markOf(d) == DietDayMark.short);

  /// The day to ask about: the smallest share of its meals; of equal ones, the latest.
  DietDayAdherenceModel? get dayToAskAbout {
    DietDayAdherenceModel? worst;
    for (final day in _short) {
      if (worst == null || _share(day) <= _share(worst)) worst = day;
    }
    return worst;
  }

  static double _share(DietDayAdherenceModel day) => day.mealsDone / day.mealsPlanned;

  /// How many days in a row, up to yesterday, the client ticked nothing; 0 once they tick today.
  int get silentDays {
    final before = days.reversed.skip(1).takeWhile((d) => d.mealsPlanned > 0 && d.mealsDone == 0);
    return days.isEmpty || days.last.mealsDone > 0 ? 0 : before.length;
  }
}
