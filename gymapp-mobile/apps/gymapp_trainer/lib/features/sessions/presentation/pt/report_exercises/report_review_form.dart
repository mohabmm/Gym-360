import 'package:gymapp_core/gymapp_core.dart';

import '../../../domain/voice_report/exercise_matcher.dart';
import '../../../domain/voice_report/library_names.dart';
import '../../../domain/voice_report/report_exercises.dart';
import '../../../domain/voice_report/report_sets.dart';
import '../exercises/session_exercises_draft.dart';
import 'report_exercises_providers.dart';

/// One exercise on the review screen: the editable row and, when it came from the report, what was heard.
class ReviewRow {
  final ExerciseRowDraft draft;
  final ReportedExercise? reported;
  final bool isSaved;

  /// All its fields are shown; closed, it is one short card. Anything the coach has to fill or name opens by itself.
  bool isOpen;

  ReviewRow._(this.draft, {this.reported, this.isSaved = false})
      : isOpen = !draft.isValid || reported?.certainty == NameMatch.none;

  factory ReviewRow.saved(ExerciseRowDraft draft) => ReviewRow._(draft, isSaved: true);

  factory ReviewRow.blank() => ReviewRow._(ExerciseRowDraft());

  factory ReviewRow.of(ReportedExercise e) => ReviewRow._(_draftOf(e), reported: e);

  /// A part of the report the coach wants as an exercise after all.
  factory ReviewRow.leftOut(LeftOutText part) => ReviewRow.of(ReportedExercise(
        heard: part.text,
        name: '',
        certainty: NameMatch.none,
        sets: const ReportedSets([ReportedSet(), ReportedSet(), ReportedSet()]),
      ));

  static ExerciseRowDraft _draftOf(ReportedExercise e) {
    final library = e.library;
    return ExerciseRowDraft(
      name: e.name,
      measure: e.sets.isTimed ? ExerciseMeasure.time : ExerciseMeasure.reps,
      sets: e.sets.sets.isEmpty ? null : [for (final s in e.sets.sets) _setOf(s)],
      source: library == null ? null : ExerciseNameSource(library.name, nameAr: library.nameAr),
    );
  }

  static SetDraft _setOf(ReportedSet s) => SetDraft(
        reps: s.reps?.toString() ?? '',
        time: s.seconds == null ? '' : SetDraft.formatSeconds(s.seconds!),
        weight: s.weight,
      );

  /// The coach kept the name as read (did not pick or type another one).
  bool get hasNameAsRead => reported != null && draft.name.trim() == reported!.name.trim();

  /// The library's Arabic name while the name is still the library's.
  String? get arabicName => draft.source?.name == draft.name.trim() ? draft.source?.nameAr : null;

  bool get nameNeedsLook => hasNameAsRead && reported!.certainty != NameMatch.sure;

  /// Something here was not understood well enough to confirm without looking.
  bool get needsAttention =>
      reported != null && ((hasNameAsRead && reported!.certainty == NameMatch.none) || reported!.numbersNeedCheck);

  void pick(LibraryName exercise) => draft.take(exercise);
}

/// The review as the coach edits it. The session's saved exercises stay unless the coach chooses to replace them.
class ReportReviewForm {
  final List<ReviewRow> saved;
  final List<ReviewRow> fromReport;
  final List<LeftOutText> leftOut;
  final LibraryNames _names;
  bool keepSaved = true;

  ReportReviewForm(ReportReview review)
      : saved = review.saved.map(ReviewRow.saved).toList(),
        fromReport = review.read.exercises.map(ReviewRow.of).toList(),
        leftOut = [...review.read.leftOut],
        _names = LibraryNames(review.library);

  List<ReviewRow> get rows => [if (keepSaved) ...saved, ...fromReport];

  /// Exactly what a confirm saves.
  SessionExercisesDraft get draft => SessionExercisesDraft(rows: [for (final r in rows) r.draft]);

  int get attentionCount => fromReport.where((r) => r.needsAttention || isRepeated(r)).length;

  /// The same exercise is also among the saved ones that will be kept, whichever way it was written
  /// there: «سحب عالي» typed by hand is the library's «السحب العالي».
  bool isRepeated(ReviewRow row) {
    if (!keepSaved || row.isSaved || row.draft.name.trim().isEmpty) return false;
    final exercise = _names.keyOf(row.draft.name);
    return saved.any((s) => _names.keyOf(s.draft.name) == exercise);
  }

  void remove(ReviewRow row) {
    saved.remove(row);
    fromReport.remove(row);
  }

  void addLeftOut(LeftOutText part) {
    leftOut.remove(part);
    fromReport.add(ReviewRow.leftOut(part));
  }
}
