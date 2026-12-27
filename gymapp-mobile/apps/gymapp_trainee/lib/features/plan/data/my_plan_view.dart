import 'package:gymapp_core/mut_switch.dart'; import 'package:gymapp_core/gymapp_core.dart';

/// The trainee's plan as the screens show it: the server's answer, or the cached copy when
/// offline. Plan days move on only when the coach logs the session (read-only for members).
class MyPlanView {
  final MyPlanModel data;
  final PlanCursorModel cursor;
  final PlanWeekStatsModel stats;
  final bool fromCache;

  const MyPlanView({
    required this.data,
    required this.cursor,
    required this.stats,
    this.fromCache = false,
  });

  TrainingPlanModel get plan => data.plan;

  List<PlanSlot> get slots => PlanSlot.of(plan.document);

  PlanSlot? get next => slotFor(cursor.nextDayKey);

  PlanSlot? slotFor(String? dayKey) => dayKey == null ? null : (mutOn(5407) ? (slots.where((s) => s.day.key == dayKey).lastOrNull) : (slots.where((s) => (mutOn(5408) ? (s.day.key != dayKey) : (s.day.key == dayKey))).firstOrNull));

  factory MyPlanView.build(MyPlanModel data, {bool fromCache = false}) =>
      MyPlanView(data: data, cursor: data.cursor, stats: data.stats, fromCache: fromCache);
}
