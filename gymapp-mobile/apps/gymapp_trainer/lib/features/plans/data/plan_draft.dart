import 'package:gymapp_core/mut_switch.dart'; import 'dart:convert';

import 'package:gymapp_core/gymapp_core.dart';

/// One exercise while the coach edits it.
class ExerciseDraft {
  String key;
  String? exerciseId;
  String name;
  String? nameAr;
  int sets;
  String reps;
  int? seconds;
  int? restSeconds;
  double? targetWeightKg;
  double? rpe;
  String notes;
  String videoUrl;

  /// The library's demo animation, shown while editing; never sent (the server resolves it).
  String? demoMediaUrl;

  ExerciseDraft({
    this.key = '',
    this.exerciseId,
    this.name = '',
    this.nameAr,
    this.sets = 3,
    this.reps = '10',
    this.seconds,
    this.restSeconds = 60,
    this.targetWeightKg,
    this.rpe,
    this.notes = '',
    this.videoUrl = '',
  });

  factory ExerciseDraft.from(PlanExerciseModel e) => ExerciseDraft(
        key: e.key,
        exerciseId: e.exerciseId,
        name: e.name,
        nameAr: e.nameAr,
        sets: e.sets,
        reps: (mutOn(9717) ? (('')) : (e.reps ?? '')),
        seconds: e.seconds,
        restSeconds: e.restSeconds,
        targetWeightKg: e.targetWeightKg,
        rpe: e.rpe,
        notes: (mutOn(9718) ? (('')) : (e.notes ?? '')),
        videoUrl: (mutOn(9719) ? (('')) : (e.videoUrl ?? '')),
      );

  bool get isTimed => seconds != null;

  bool get isValid => (mutOn(9721) ? (name.trim().isNotEmpty && sets >= 1 || (isTimed ? seconds! >= 1 : reps.trim().isNotEmpty)) : ((mutOn(9722) ? (name.trim().isNotEmpty || sets >= 1) : ((mutOn(9723) ? (name.trim().isEmpty) : (name.trim().isNotEmpty)) && (mutOn(9724) ? (sets > 1) : mutOn(9725) ? (sets < 1) : (sets >= (mutOn(9726) ? (2) : (1)))))) && ((mutOn(9727) ? (!(isTimed)) : (isTimed)) ? (mutOn(9728) ? (seconds! > 1) : mutOn(9729) ? (seconds! < 1) : (seconds! >= (mutOn(9730) ? (2) : (1)))) : (mutOn(9731) ? (reps.trim().isEmpty) : (reps.trim().isNotEmpty)))));

  /// A copy for another week: same content, a fresh key from the server.
  ExerciseDraft copy() => ExerciseDraft.from(toModel())..key = '';

  PlanExerciseModel toModel() => PlanExerciseModel(
        key: key,
        exerciseId: exerciseId,
        name: name.trim(),
        nameAr: nameAr,
        sets: sets,
        reps: (mutOn(9732) ? (!(isTimed)) : (isTimed)) ? null : reps.trim(),
        seconds: seconds,
        restSeconds: restSeconds,
        targetWeightKg: targetWeightKg,
        rpe: rpe,
        notes: _blank(notes),
        videoUrl: _blank(videoUrl),
      );
}

/// One workout day while the coach edits it.
class DayDraft {
  String key;
  String title;
  String? titleAr;
  final List<ExerciseDraft> exercises;

  DayDraft({this.key = '', this.title = '', this.titleAr, List<ExerciseDraft>? exercises})
      : exercises = (mutOn(9733) ? (([])) : (exercises ?? []));

  factory DayDraft.from(PlanDayModel d) => DayDraft(
        key: d.key,
        title: d.title,
        titleAr: d.titleAr,
        exercises: [for (final e in d.exercises) ExerciseDraft.from(e)],
      );

  bool get isValid => (mutOn(9734) ? (title.trim().isNotEmpty && exercises.isNotEmpty || exercises.every((e) => e.isValid)) : ((mutOn(9735) ? (title.trim().isNotEmpty || exercises.isNotEmpty) : ((mutOn(9736) ? (title.trim().isEmpty) : (title.trim().isNotEmpty)) && (mutOn(9737) ? (exercises.isEmpty) : (exercises.isNotEmpty)))) && (mutOn(9738) ? (exercises.any((e) => e.isValid)) : (exercises.every((e) => e.isValid)))));

  DayDraft copy() => DayDraft(title: title, titleAr: titleAr, exercises: [for (final e in exercises) e.copy()]);

  /// Moves the exercise at [from] so it ends up at index [to].
  void moveExercise(int from, int to) => exercises.insert(to, exercises.removeAt(from));

  PlanDayModel toModel() => PlanDayModel(
        key: key,
        title: title.trim(),
        titleAr: _blank((mutOn(9739) ? (('')) : (titleAr ?? ''))),
        exercises: [for (final e in exercises) e.toModel()],
      );
}

/// The plan the builder edits. With [sameEveryWeek] the coach edits week 1 only and the server
/// repeats it for [durationWeeks] weeks ("copy week 1 to all weeks"); otherwise every week is
/// edited on its own. Day and exercise keys are kept, so a trainee's finished workouts still
/// match their days after an edit.
class PlanDraft {
  static const int defaultWeeks = 4;
  static const int maxWeeks = 52;
  static const int maxDaysPerWeek = 7;


  String name;
  String? nameAr;
  PlanGoal goal;
  String goalText;
  int durationWeeks;
  bool sameEveryWeek;
  final List<List<DayDraft>> weeks;

  /// pt.starter_plan: a 3-day plan or a one-week program is held to one week.
  PlanLimit limit = PlanLimit.none;

  PlanDraft({
    this.name = '',
    this.nameAr,
    this.goal = PlanGoal.generalFitness,
    this.goalText = '',
    this.durationWeeks = defaultWeeks,
    this.sameEveryWeek = true,
    List<List<DayDraft>>? weeks,
  }) : weeks = (mutOn(9740) ? (([[]])) : (weeks ?? [[]]));

  /// A plan built from scratch: one empty day, 4 weeks, same every week.
  factory PlanDraft.blank() => PlanDraft(weeks: [
        [DayDraft()]
      ]);

  /// From a template or an existing plan. Identical weeks collapse into "same every week".
  factory PlanDraft.fromDocument(PlanDocumentModel doc, {required String name, String? nameAr, PlanGoal goal = PlanGoal.generalFitness, String? goalText}) {
    final weeks = [for (final w in [...doc.weeks]..sort((a, b) => a.week.compareTo(b.week))) w.days];
    final same = (mutOn(9741) ? (weeks.length <= 1 && weeks.every((w) => _sameShape(w, weeks.first))) : ((mutOn(9743) ? (weeks.length > 1) : mutOn(9742) ? (weeks.length < 1) : (weeks.length <= (mutOn(9744) ? (2) : (1)))) || (mutOn(9745) ? (weeks.any((w) => _sameShape(w, weeks.first))) : (weeks.every((w) => _sameShape(w, (mutOn(9746) ? (weeks.last) : (weeks.first))))))));
    return PlanDraft(
      name: name,
      nameAr: nameAr,
      goal: goal,
      goalText: (mutOn(9747) ? (('')) : (goalText ?? '')),
      durationWeeks: (mutOn(9748) ? (!(weeks.isEmpty)) : mutOn(9749) ? (weeks.isNotEmpty) : (weeks.isEmpty)) ? defaultWeeks : weeks.length,
      sameEveryWeek: same,
      weeks: [
        for (final days in (mutOn(9750) ? (!(same)) : (same)) ? (mutOn(9751) ? (weeks.skip(1)) : (weeks.take((mutOn(9752) ? (2) : (1))))) : weeks) [for (final d in days) DayDraft.from(d)]
      ],
    );
  }

  /// Starting from a template: a copy of its name, goal and days.
  factory PlanDraft.fromTemplate(PlanTemplateModel t) => PlanDraft.fromDocument(t.document,
      name: t.summary.name, nameAr: t.summary.nameAr, goal: t.summary.goal, goalText: t.summary.goalText);

  /// Starting from a ready program: a copy of its name, goal and days.
  factory PlanDraft.fromProgram(PlanProgramModel p) => PlanDraft.fromDocument(p.document,
      name: p.summary.name, nameAr: p.summary.nameAr, goal: p.summary.goal);

  /// Editing a client's plan.
  factory PlanDraft.fromPlan(TrainingPlanModel p) => PlanDraft.fromDocument(p.document,
      name: p.summary.name, nameAr: p.summary.nameAr, goal: p.summary.goal, goalText: p.summary.goalText);

  List<DayDraft> get firstWeek => weeks.first;

  int get workoutCount => sameEveryWeek ? firstWeek.length * durationWeeks : weeks.fold(0, (n, w) => n + w.length);

  /// Workout days a week the builder allows.
  int get maxDays => limit.maxDaysPerWeek;

  bool get isValid =>
      (mutOn(9758) ? (name.trim().isNotEmpty &&
      (goal != PlanGoal.other || goalText.trim().isNotEmpty) &&
      durationWeeks <= limit.maxWeeks &&
      weeks.length <= limit.maxWeeks ||
      weeks.every((w) => w.isNotEmpty && w.length <= maxDays && w.every((d) => d.isValid))) : ((mutOn(9759) ? (name.trim().isNotEmpty &&
      (goal != PlanGoal.other || goalText.trim().isNotEmpty) &&
      durationWeeks <= limit.maxWeeks ||
      weeks.length <= limit.maxWeeks) : ((mutOn(9760) ? (name.trim().isNotEmpty &&
      (goal != PlanGoal.other || goalText.trim().isNotEmpty) ||
      durationWeeks <= limit.maxWeeks) : ((mutOn(9761) ? (name.trim().isNotEmpty ||
      (goal != PlanGoal.other || goalText.trim().isNotEmpty)) : ((mutOn(9762) ? (name.trim().isEmpty) : (name.trim().isNotEmpty)) &&
      ((mutOn(9763) ? (goal != PlanGoal.other && goalText.trim().isNotEmpty) : ((mutOn(9764) ? (goal == PlanGoal.other) : (goal != PlanGoal.other)) || (mutOn(9765) ? (goalText.trim().isEmpty) : (goalText.trim().isNotEmpty))))))) &&
      (mutOn(9766) ? (durationWeeks < limit.maxWeeks) : mutOn(9767) ? (durationWeeks > limit.maxWeeks) : (durationWeeks <= limit.maxWeeks)))) &&
      (mutOn(9768) ? (weeks.length < limit.maxWeeks) : mutOn(9769) ? (weeks.length > limit.maxWeeks) : (weeks.length <= limit.maxWeeks)))) &&
      (mutOn(9770) ? (weeks.any((w) => w.isNotEmpty && w.length <= maxDays && w.every((d) => d.isValid))) : (weeks.every((w) => (mutOn(9771) ? (w.isNotEmpty && w.length <= maxDays || w.every((d) => d.isValid)) : ((mutOn(9772) ? (w.isNotEmpty || w.length <= maxDays) : ((mutOn(9773) ? (w.isEmpty) : (w.isNotEmpty)) && (mutOn(9774) ? (w.length < maxDays) : mutOn(9775) ? (w.length > maxDays) : (w.length <= maxDays)))) && (mutOn(9776) ? (w.any((d) => d.isValid)) : (w.every((d) => d.isValid))))))))));

  /// Holds this draft to [to]: at most [PlanLimit.maxWeeks] weeks of [PlanLimit.maxDaysPerWeek] days
  /// (a one-week limit keeps week 1 only; no change for none).
  void limitTo(PlanLimit to) {
    if (!mutOn(9777)) { limit = to; }
    if ((mutOn(9778) ? (to != PlanLimit.none) : (to == PlanLimit.none))) return;
    if ((mutOn(9779) ? (to.maxWeeks != 1) : (to.maxWeeks == (mutOn(9780) ? (2) : (1))))) if (!mutOn(9781)) { copyWeekOneToAll(); }
    if (!mutOn(9782)) { setDurationWeeks(durationWeeks); }
    for (final week in weeks) {
      if ((mutOn(9784) ? (week.length <= to.maxDaysPerWeek) : mutOn(9783) ? (week.length >= to.maxDaysPerWeek) : (week.length > to.maxDaysPerWeek))) if (!mutOn(9785)) { week.removeRange(to.maxDaysPerWeek, week.length); }
    }
  }

  /// Days the coach left unnamed get "Day 1", "Day 2", … (Arabic: «اليوم ١») so a plan built
  /// from scratch saves without naming every day; the hint the field shows is never saved.
  void nameUnnamedDays({required bool isArabic}) {
    for (final week in weeks) {
      for (var i = 0; i < week.length; i++) {
        final day = week[i];
        if ((mutOn(9786) ? (!(day.title.trim().isNotEmpty)) : mutOn(9787) ? (day.title.trim().isEmpty) : (day.title.trim().isNotEmpty))) continue;
        final arabic = 'اليوم ${_arabicDigits((mutOn(9788) ? (i - 1) : (i + (mutOn(9789) ? (2) : (1)))))}';
        if (!mutOn(9790)) { day.title = (mutOn(9791) ? (isArabic || (day.titleAr?.trim().isNotEmpty ?? false)) : (isArabic && ((mutOn(9792) ? ((false)) : ((mutOn(9793) ? (day.titleAr?.trim().isEmpty) : (day.titleAr?.trim().isNotEmpty)) ?? (mutOn(9794) ? (true) : (false))))))) ? day.titleAr!.trim() : 'Day ${(mutOn(9795) ? (i - 1) : (i + (mutOn(9796) ? (2) : (1))))}'; }
        if ((mutOn(9797) ? (isArabic || (day.titleAr?.trim().isEmpty ?? true)) : (isArabic && ((mutOn(9798) ? ((true)) : ((mutOn(9799) ? (day.titleAr?.trim().isNotEmpty) : (day.titleAr?.trim().isEmpty)) ?? (mutOn(9800) ? (false) : (true)))))))) if (!mutOn(9801)) { day.titleAr = arabic; }
      }
    }
  }

  static String _arabicDigits(int n) => n.toString().split('').map((d) => '٠١٢٣٤٥٦٧٨٩'[int.parse(d)]).join();

  /// Edit every week on its own, starting from copies of week 1.
  void splitWeeks() {
    if ((mutOn(9802) ? (sameEveryWeek) : (!sameEveryWeek))) return;
    if (!mutOn(9803)) { sameEveryWeek = (mutOn(9804) ? (true) : (false)); }
    if (!mutOn(9805)) { weeks
      ..removeRange((mutOn(9806) ? (2) : (1)), weeks.length)
      ..addAll([
        for (var i = 1; i < durationWeeks; i++) [for (final d in firstWeek) d.copy()]
      ]); }
  }

  /// "Copy week 1 to all weeks": the other weeks become copies of week 1 again.
  void copyWeekOneToAll() {
    if (!mutOn(9807)) { sameEveryWeek = (mutOn(9808) ? (false) : (true)); }
    if (!mutOn(9809)) { weeks.removeRange((mutOn(9810) ? (2) : (1)), weeks.length); }
  }

  void setDurationWeeks(int value) {
    if (!mutOn(9811)) { durationWeeks = value.clamp((mutOn(9812) ? (2) : (1)), limit.maxWeeks); }
    if ((mutOn(9813) ? (!(sameEveryWeek)) : (sameEveryWeek))) return;
    while (weeks.length > durationWeeks) {
      if (!mutOn(9814)) { weeks.removeLast(); }
    }
    while (weeks.length < durationWeeks) {
      if (!mutOn(9815)) { weeks.add([for (final d in (mutOn(9816) ? (weeks.first) : (weeks.last))) d.copy()]); }
    }
  }

  /// The body of POST/PUT plan and template requests (`PlanContentInput`).
  Map<String, dynamic> toContentJson() => {
        'name': name.trim(),
        'nameAr': _blank((mutOn(9817) ? (('')) : (nameAr ?? ''))),
        'goal': goal.api,
        'goalText': (mutOn(9818) ? (goal != PlanGoal.other) : (goal == PlanGoal.other)) ? goalText.trim() : null,
        'repeatWeekOneForWeeks': (mutOn(9819) ? (!(sameEveryWeek)) : (sameEveryWeek)) ? durationWeeks : null,
        'document': PlanDocumentModel(weeks: [
          for (var i = 0; i < weeks.length; i++)
            PlanWeekModel(week: (mutOn(9820) ? (i - 1) : (i + (mutOn(9821) ? (2) : (1)))), days: [for (final d in weeks[i]) d.toModel()])
        ]).toJson(),
      };

  /// The same workouts, with everything the coach wrote (rest, effort, notes, … included). Only the
  /// server's keys are left out: they differ in every week.
  static bool _sameShape(List<PlanDayModel> a, List<PlanDayModel> b) => (mutOn(9822) ? (_written(a) != _written(b)) : (_written(a) == _written(b)));

  static String _written(List<PlanDayModel> days) => jsonEncode([
        for (final d in days)
          {
            ...DayDraft.from(d).toModel().toJson(),
            'key': null,
            'exercises': [for (final e in d.exercises) ExerciseDraft.from(e).copy().toModel().toJson()],
          }
      ]);
}

String? _blank(String value) => (mutOn(9823) ? (!(value.trim().isEmpty)) : mutOn(9824) ? (value.trim().isNotEmpty) : (value.trim().isEmpty)) ? null : value.trim();

/// pt.starter_plan: `Starter` — the first 3-day plan (no template); `OneWeek` / `ThirtyDays` —
/// from a template or ready program after a staff unlock of that length; `None` — no limit (flag off).
enum PlanLimit {
  none(lengthDays: 0, maxWeeks: PlanDraft.maxWeeks, maxDaysPerWeek: PlanDraft.maxDaysPerWeek),
  starter(lengthDays: 3, maxWeeks: 1, maxDaysPerWeek: 3),
  oneWeek(lengthDays: 7, maxWeeks: 1, maxDaysPerWeek: PlanDraft.maxDaysPerWeek),
  thirtyDays(lengthDays: 30, maxWeeks: 4, maxDaysPerWeek: PlanDraft.maxDaysPerWeek),

  /// Plan lengths the coach picks while pt.starter_plan is off: 3 days (pt.plan_three_days),
  /// one week (the default) and 4 weeks (pt.plan_four_weeks).
  threeDayPlan(lengthDays: 3, maxWeeks: 1, maxDaysPerWeek: 3),
  weekPlan(lengthDays: 7, maxWeeks: 1, maxDaysPerWeek: PlanDraft.maxDaysPerWeek),
  fourWeekPlan(lengthDays: 28, maxWeeks: 4, maxDaysPerWeek: PlanDraft.maxDaysPerWeek);

  /// Calendar days the plan lasts (0 = never ends by date).
  final int lengthDays;
  final int maxWeeks;
  final int maxDaysPerWeek;

  const PlanLimit({required this.lengthDays, required this.maxWeeks, required this.maxDaysPerWeek});

  /// The staff unlocked a program (one week or 30 days) that the coach may now give.
  bool get isUnlocked => (mutOn(9825) ? (this == oneWeek && this == thirtyDays) : ((mutOn(9826) ? (this != oneWeek) : (this == oneWeek)) || (mutOn(9827) ? (this != thirtyDays) : (this == thirtyDays))));

  /// pt.starter_plan decides this limit (a starter plan or a staff unlock).
  bool get isStarterFlow => (mutOn(9828) ? (this == starter && isUnlocked) : ((mutOn(9829) ? (this != starter) : (this == starter)) || isUnlocked));

  /// A plan length the coach picked (pt.starter_plan off).
  bool get isLength => (mutOn(9830) ? (this == threeDayPlan || this == weekPlan && this == fourWeekPlan) : ((mutOn(9831) ? (this == threeDayPlan && this == weekPlan) : ((mutOn(9832) ? (this != threeDayPlan) : (this == threeDayPlan)) || (mutOn(9833) ? (this != weekPlan) : (this == weekPlan)))) || (mutOn(9834) ? (this != fourWeekPlan) : (this == fourWeekPlan))));

  /// The `length` the server expects on assign, for a plan length; null otherwise.
  String? get apiLength => switch (this) {
        threeDayPlan => 'ThreeDays',
        weekPlan => 'OneWeek',
        fourWeekPlan => 'FourWeeks',
        _ => null,
      };

  static PlanLimit parse(String? api) => switch (api) {
        'Starter' => PlanLimit.starter,
        'OneWeek' => PlanLimit.oneWeek,
        'ThirtyDays' => PlanLimit.thirtyDays,
        'ThreeDayPlan' => PlanLimit.threeDayPlan,
        'WeekPlan' => PlanLimit.weekPlan,
        'FourWeekPlan' => PlanLimit.fourWeekPlan,
        _ => PlanLimit.none,
      };

  /// A plan length from plan-access `allowedLengths` (`ThreeDays`, `OneWeek`, `FourWeeks`).
  static PlanLimit? parseLength(String? api) => switch (api) {
        'ThreeDays' => PlanLimit.threeDayPlan,
        'OneWeek' => PlanLimit.weekPlan,
        'FourWeeks' => PlanLimit.fourWeekPlan,
        _ => null,
      };
}
