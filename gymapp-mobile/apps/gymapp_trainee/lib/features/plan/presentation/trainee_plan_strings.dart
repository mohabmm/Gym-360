import 'package:gymapp_core/gymapp_core.dart';

import '../data/plan_day_estimate.dart';

/// Arabic / English copy for the trainee's plan screens (Egyptian Arabic, like the rest of the app).
class TraineePlanStrings extends PlanStrings {
  const TraineePlanStrings(super.isArabic);

  String _t(String ar, String en) => isArabic ? ar : en;

  /// The home card's title. Never "today's workout": the member does not train from the app,
  /// the card only shows what the coach will take them through next.
  String get nextWithCoach => _t('حصتك الجاية مع الكابتن', 'Your next session with your coach');
  /// A logged session whose workout has no name. It was "a free workout", as if done alone.
  String get sessionWithCoach => _t('حصة مع مدربك', 'Session with your coach');
  /// The same card once every session of the plan is done: there is no next session to announce.
  String get planWithCoach => _t('خطتك مع الكابتن', 'Your plan with your coach');
  String cardTitle(PlanCursorModel c) => c.finished ? planWithCoach : nextWithCoach;
  /// The plan and the challenge count sessions with the coach. Never «تمرين» here: next to
  /// "6 exercises" it reads as exercises the member still has to do, alone.
  String _sessions(int n) => _t(sessionsAr(n), n == 1 ? '1 session' : '$n sessions');
  String get myPlan => _t('خطتي', 'My plan');
  String get planTab => _t('الخطة', 'Plan');
  String get progressTab => _t('تقدمي', 'Progress');
  String get seeExercises => _t('تفاصيل التمارين', 'Exercise details');
  String get coachLogsIt => _t('الكابتن هو اللي بيسجّل الحصة معاك. دي عشان تبقى عارف هتتمرن إيه.', 'Your coach logs the session with you. This is so you know what is coming.');
  /// The two lines of every empty list of sessions: the coach logs them, the member only sees
  /// the result.
  String get noSessionsYet => _t('لسه مفيش حصص متسجّلة', 'No sessions logged yet');
  String get resultsShowHere =>
      _t('مدربك هو اللي بيسجّل حصصك، ونتايجها هتظهر هنا.', 'Your coach logs your sessions. The results show up here.');
  String get doneToday => _t('الكابتن سجّل حصة النهارده 💪', "Your coach logged today's session 💪");
  /// "Week 1 · Day A – Upper body".
  String slotTitle(PlanSlot slot) => '${weekLabel(slot.week)} · ${slot.day.displayTitle(isArabic)}';
  String nextTime(PlanSlot slot) => _t('المرة الجاية: ${slotTitle(slot)}', 'Next time: ${slotTitle(slot)}');
  String get planFinished => _t('خلّصت الخطة كلها! كلّم مدربك على الخطة الجاية.', 'You finished the whole plan! Ask your coach for the next one.');
  String doneOf(PlanCursorModel c) => _t('خلّصت ${c.doneCount} من ${_sessions(c.total)}', '${c.doneCount} of ${_sessions(c.total)} done');
  String thisWeek(PlanWeekStatsModel w) => _t('الأسبوع ده: ${w.thisWeek} من ${w.weekTarget}', 'This week: ${w.thisWeek} of ${w.weekTarget}');
  String get thisWeekLabel => _t('الأسبوع ده', 'This week');
  String get thisMonthLabel => _t('الشهر ده', 'This month');
  String get planDoneLabel => _t('من الخطة', 'Of the plan');
  String exerciseCount(PlanDayModel day) {
    final n = day.exercises.length;
    return _t(ArabicNoun.exercises.of(n), n == 1 ? '1 exercise' : '$n exercises');
  }
  /// "Squat · Bench press · Row and 2 more" (first three names).
  String exerciseNames(PlanDayModel day) {
    final names = day.exercises.take(3).map((e) => e.displayName(isArabic)).join(' · ');
    final more = day.exercises.length - 3;
    return more > 0 ? '$names ${_t('و$more كمان', '+$more more')}' : names;
  }
  static const _minutes = ArabicNoun(one: 'دقيقة', two: 'دقيقتين', few: 'دقايق', many: 'دقيقة');

  String exercisesAndMinutes(PlanDayModel day) {
    final minutes = estimatedPlanDayMinutes(day);
    return '${exerciseCount(day)} · ${_t('حوالي ${_minutes.of(minutes)}', 'about $minutes min')}';
  }
  String get offlineCopy => _t('من غير نت – دي آخر نسخة من خطتك', 'Offline – showing the last copy of your plan');
  String get noPlan => _t('مدربك لسه ما بعتلكش خطة', 'Your coach has not sent you a plan yet');
  String get noPlanHint => _t('أول ما يبعتها هتلاقيها هنا وهيجيلك إشعار.', "When they do, it shows up here and you'll get a notification.");
  String get next => _t('التالي', 'Next');
  String lastTime(double kg) => _t('آخر مرة: ${kgText(kg)} كجم', 'Last time: ${kgText(kg)} kg');
  String get history => _t('التمارين اللي خلصتها', 'Workouts done');
  String get noHistory => _t('لسه ما خلصتش تمرين من الخطة', 'No plan workouts done yet');
  String get weights => _t('الأوزان', 'Weights');
  String get noWeights => _t('أول ما الكابتن يسجّل أوزانك في الحصص هتشوف تقدمك هنا', 'Once your coach logs your weights in sessions, your progress shows here');
  String weightChange(PlanExerciseTrendModel t) {
    final first = kgText(t.first ?? 0);
    final latest = kgText(t.latest ?? 0);
    return _t('$first ← $latest كجم', '$first → $latest kg');
  }
  String best(PlanExerciseTrendModel t) => _t('أعلى: ${kgText(t.best ?? 0)} كجم', 'Best: ${kgText(t.best ?? 0)} kg');
  String get withCoach => _t('مع المدرب', 'With coach');
  String setsDone(PlanWorkoutModel w) => setCount(w.setsDone);
  String setCount(int n) => _t(ArabicNoun.sets.of(n), n == 1 ? '1 set' : '$n sets');
  String get dayNotFound => _t('اليوم ده مش في خطتك دلوقتي', 'This day is no longer in your plan');
  String get retry => _t('حاول تاني', 'Try again');
  String get loadError => _t('مش قادرين نجيب خطتك دلوقتي', "Couldn't load your plan right now");

  // ---- First-month challenge (mem.first_month_challenge)
  String get challengeTitle => _t('تحدي الشهر الأول', 'First-month challenge');
  String challengeCount(ChallengeStatusModel c) => '${c.count} / ${_sessions(c.target)}';
  String challengeLeft(ChallengeStatusModel c) {
    final left = (c.target - c.count).clamp(0, c.target);
    final days = c.daysLeft;
    return _t('فاضل ${_sessions(left)} · باقي ${ArabicNoun.days.of(days)}',
        '${_sessions(left)} to go · $days ${days == 1 ? 'day' : 'days'} left');
  }
  String challengeReward(ChallengeStatusModel c) => _t('المكافأة: ${c.reward(true)}', 'Reward: ${c.reward(false)}');
  String get challengeWon => _t('مبروك! كسبت التحدي 🎉', 'You won the challenge 🎉');
  String get challengeClaim => _t('كلّم الاستقبال أو الكابتن عشان تاخد مكافأتك.', 'Ask the desk or your coach for your reward.');

  static String kgText(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);
}
