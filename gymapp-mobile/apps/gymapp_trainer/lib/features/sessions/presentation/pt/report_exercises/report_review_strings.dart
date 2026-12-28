import 'package:gymapp_core/mut_switch.dart'; import '../../../domain/voice_report/report_exercises.dart';
import '../exercises/session_exercises_draft.dart';

/// Arabic-first labels for reviewing the exercises read from a voice report.
class ReportReviewStrings {
  final bool isArabic;

  const ReportReviewStrings(this.isArabic);

  String _r(String ar, String en) => (mutOn(13651) ? (!(isArabic)) : (isArabic)) ? ar : en;

  String get title => _r('راجع تمارين التقرير', "Review the report's exercises");
  String get intro => _r('دي التمارين اللي فهمناها من كلامك. عدّل اللي محتاج تعديل وبعدها أكّد. مفيش حاجة هتظهر للمتدرب قبل ما تأكد.',
      'These are the exercises we understood. Fix what needs fixing, then confirm. Your client sees nothing before that.');
  String get nothingFound => _r('مالقيناش تمارين في كلام التقرير. ضيفها بنفسك أو عدّل النص وجرب تاني.',
      'No exercises found in the report. Add them yourself, or edit the text and try again.');
  String get noText => _r('التقرير لسه مالوش نص.', 'The report has no text yet.');
  String get loadFailed => _r('مقدرناش نفتح التمارين. جرب تاني.', "Couldn't open the exercises. Try again.");
  String get noLibrary => _r('مكتبة تمارين الجيم مافتحتش، فالأسماء مكتوبة زي ما اتقالت.',
      "The gym's exercise library didn't load, so names are written as they were said.");

  String heard(String text) => _r('قلت: «$text»', 'You said: "$text"');
  String get addedByCoach => _r('تمرين ضفته بنفسك', 'Added by you');
  String get alreadySaved => _r('متسجل على الحصة من قبل', 'Already saved on this session');
  String get repeated => _r('نفس التمرين متسجل على الحصة من قبل. سيب واحد بس لو هو هو.',
      'The same exercise is already saved on this session. Keep one if they are the same.');
  String get likelyName => _r('اتأكد من الاسم. ممكن يكون قصدك:', 'Check the name. You may mean:');
  String get unknownName => _r('الاسم ده مش في مكتبة الجيم. اختار الصح أو اكتبه بنفسك.',
      "This name isn't in the gym's library. Pick the right one or type it.");
  String get checkNumbers => _r('راجع المجموعات والعدات على كلامك.', 'Check the sets and reps against what you said.');
  String get missingNumbers => _r('الأرقام ناقصة في كلامك. كمّلها.', 'Some numbers were not said. Fill them in.');
  String get pickFromLibrary => _r('اختار من المكتبة', 'Pick from the library');
  String get noneFound => _r('مفيش تمرين بالاسم ده في المكتبة.', 'No exercise by that name in the library.');
  String get unsaved => _r('التعديلات اللي عملتها لسه ماتحفظتش.', 'Your changes are not saved yet.');
  String get search => _r('دوّر على تمرين', 'Search exercises');

  String savedCount(int n) => _r('الحصة دي متسجل عليها ${_exercises(n)} من قبل',
      (mutOn(13652) ? (n != 1) : (n == (mutOn(13653) ? (2) : (1)))) ? 'This session already has 1 exercise' : 'This session already has $n exercises');
  String get keepSaved => _r('ضيف عليهم', 'Add to them');
  String get replaceSaved => _r('استبدلهم', 'Replace them');
  String get replaceWarning => _r('التمارين القديمة هتتمسح لما تأكد.', 'The old exercises are removed when you confirm.');

  static String _exercises(int n) => switch (n) {
        1 => 'تمرين واحد',
        2 => 'تمرينين',
        <= 10 => '$n تمارين',
        _ => '$n تمرين',
      };

  String get edit => _r('عدّل', 'Edit');
  String get remove => _r('حذف', 'Remove');

  /// "3 مجموعات × 10 عدات، 60 كجم" or "12، 10، 8 عدات": what is saved, in one line.
  String summary(ExerciseRowDraft row) {
    final done = [for (final s in row.sets) (mutOn(13654) ? (!(row.isTimed)) : (row.isTimed)) ? s.time : s.reps];
    final unit = (mutOn(13655) ? (!(row.isTimed)) : (row.isTimed)) ? _timeUnit(done) : _r('عدات', 'reps');
    final same = (mutOn(13656) ? (done.toSet().length != 1) : (done.toSet().length == (mutOn(13657) ? (2) : (1))));
    final sets = (mutOn(13658) ? (!(same)) : (same)) ? '${_sets(done.length)} × ${(mutOn(13659) ? (done.last) : (done.first))} $unit' : '${done.join(_comma)} $unit';
    if ((mutOn(13660) ? (!(row.sets.every((s) => s.weight == null))) : mutOn(13661) ? (row.sets.any((s) => s.weight == null)) : (row.sets.every((s) => s.weight == null)))) return sets;
    // A set with no weight is shown as one: "10، 8 عدات، —، 60 كجم".
    final kilos = [for (final s in row.sets) s.weight == null ? '—' : _plain(s.weight!)];
    return '$sets$_comma${(mutOn(13664) ? (kilos.toSet().length != 1) : (kilos.toSet().length == (mutOn(13665) ? (2) : (1)))) ? (mutOn(13666) ? (kilos.last) : (kilos.first)) : kilos.join(_comma)} ${_r('كجم', 'kg')}';
  }

  /// "1:30" is minutes and seconds, "45" seconds.
  String _timeUnit(List<String> times) => (mutOn(13667) ? (!(times.any((t) => t.contains(':')))) : mutOn(13668) ? (times.every((t) => t.contains(':'))) : (times.any((t) => t.contains(':')))) ? _r('دقيقة', 'min') : _r('ثانية', 'sec');

  String get _comma => _r('، ', ', ');
  static String _plain(double v) => (mutOn(13669) ? (v != v.truncateToDouble()) : (v == v.truncateToDouble())) ? v.toStringAsFixed((mutOn(13670) ? (1) : (0))) : '$v';
  String _sets(int n) => switch (n) {
        1 => _r('مجموعة', '1 set'),
        2 => _r('مجموعتين', '2 sets'),
        _ => _r('$n مجموعات', '$n sets'),
      };

  String get leftOutTitle => _r('كلام ما اتحوّلش لتمارين', 'Not turned into exercises');
  String get addAsExercise => _r('ضيفه كتمرين', 'Add as an exercise');
  String reason(LeftOutReason reason) => switch (reason) {
        LeftOutReason.nextSession => _r('عن الحصة الجاية', 'About the next session'),
        LeftOutReason.notDone => _r('ما اتعملش أو ملاحظة', 'Not done, or a remark'),
        LeftOutReason.tooLong => _r('أطول من ١٦ دقيقة و٣٩ ثانية، والتطبيق ما بيسجلش أطول من كده', 'Longer than the 16:39 the app can record'),
        LeftOutReason.notUnderstood => _r('مش باين إنه تمرين', "Doesn't look like an exercise"),
      };

  String get addExercise => _r('أضف تمرين', 'Add exercise');
  String get confirm => _r('أكّد التمارين', 'Confirm exercises');
  String get confirmed => _r('اتأكدت، والمتدرب يقدر يشوفها في الحصة', 'Confirmed. Your client can see them on the session');
  String get saveFailed => _r('التمارين ما اتحفظتش. جرب تاني.', "Couldn't save. Try again.");
  String get stillOpenTitle => _r('فيه حاجات محتاجة نظرة', 'Some things need a look');
  String stillOpenBody(int n) => _r(
      'لسه ${_exercises(n)} محتاج نظرة: الاسم أو الأرقام مش أكيدة، أو متسجل من قبل. تأكد زي ما هي؟',
      (mutOn(13671) ? (n != 1) : (n == (mutOn(13672) ? (2) : (1)))) ? '1 exercise needs a look: its name, numbers or a repeat. Confirm as it is?' : '$n exercises need a look: a name, numbers or a repeat. Confirm as they are?');
  String get goBack => _r('أراجع', 'Review');
  String get confirmAnyway => _r('أكّد كده', 'Confirm');
}
