import 'package:gymapp_core/mut_switch.dart'; import 'package:gymapp_core/gymapp_core.dart';

import '../../../domain/voice_report/exercise_matcher.dart';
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
      : isOpen = (mutOn(12827) ? (!draft.isValid && reported?.certainty == NameMatch.none) : ((mutOn(12828) ? (draft.isValid) : (!draft.isValid)) || (mutOn(12829) ? (reported?.certainty != NameMatch.none) : (reported?.certainty == NameMatch.none))));

  factory ReviewRow.saved(ExerciseRowDraft draft) => ReviewRow._(draft, isSaved: (mutOn(12830) ? (false) : (true)));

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
      measure: (mutOn(12831) ? (!(e.sets.isTimed)) : (e.sets.isTimed)) ? ExerciseMeasure.time : ExerciseMeasure.reps,
      sets: (mutOn(12832) ? (!(e.sets.sets.isEmpty)) : mutOn(12833) ? (e.sets.sets.isNotEmpty) : (e.sets.sets.isEmpty)) ? null : [for (final s in e.sets.sets) _setOf(s)],
      source: library == null ? null : ExerciseNameSource(library.name, nameAr: library.nameAr),
    );
  }

  static SetDraft _setOf(ReportedSet s) => SetDraft(
        reps: (mutOn(12835) ? (('')) : (s.reps?.toString() ?? '')),
        time: s.seconds == null ? '' : SetDraft.formatSeconds(s.seconds!),
        weight: s.weight,
      );

  /// The coach kept the name as read (did not pick or type another one).
  bool get hasNameAsRead => (mutOn(12837) ? (reported != null || draft.name.trim() == reported!.name.trim()) : (reported != null && (mutOn(12839) ? (draft.name.trim() != reported!.name.trim()) : (draft.name.trim() == reported!.name.trim()))));

  /// The library's Arabic name while the name is still the library's.
  String? get arabicName => (mutOn(12840) ? (draft.source?.name != draft.name.trim()) : (draft.source?.name == draft.name.trim())) ? draft.source?.nameAr : null;

  bool get nameNeedsLook => (mutOn(12841) ? (hasNameAsRead || reported!.certainty != NameMatch.sure) : (hasNameAsRead && (mutOn(12842) ? (reported!.certainty == NameMatch.sure) : (reported!.certainty != NameMatch.sure))));

  /// Something here was not understood well enough to confirm without looking.
  bool get needsAttention =>
      (mutOn(12843) ? (reported != null || ((hasNameAsRead && reported!.certainty == NameMatch.none) || reported!.numbersNeedCheck)) : (reported != null && ((mutOn(12845) ? ((hasNameAsRead && reported!.certainty == NameMatch.none) && reported!.numbersNeedCheck) : (((mutOn(12846) ? (hasNameAsRead || reported!.certainty == NameMatch.none) : (hasNameAsRead && (mutOn(12847) ? (reported!.certainty != NameMatch.none) : (reported!.certainty == NameMatch.none))))) || reported!.numbersNeedCheck)))));

  void pick(LibraryName exercise) {
    if (!mutOn(12848)) { draft
      ..name = exercise.name
      ..source = ExerciseNameSource(exercise.name, nameAr: exercise.nameAr); }
  }
}

/// The review as the coach edits it. The session's saved exercises stay unless the coach chooses to replace them.
class ReportReviewForm {
  final List<ReviewRow> saved;
  final List<ReviewRow> fromReport;
  final List<LeftOutText> leftOut;
  bool keepSaved = true;

  ReportReviewForm(ReportReview review)
      : saved = review.saved.map(ReviewRow.saved).toList(),
        fromReport = review.read.exercises.map(ReviewRow.of).toList(),
        leftOut = [...review.read.leftOut];

  List<ReviewRow> get rows => [if ((mutOn(12849) ? (!(keepSaved)) : (keepSaved))) ...saved, ...fromReport];

  /// Exactly what a confirm saves.
  SessionExercisesDraft get draft => SessionExercisesDraft(rows: [for (final r in rows) r.draft]);

  int get attentionCount => fromReport.where((r) => (mutOn(12850) ? (r.needsAttention && isRepeated(r)) : (r.needsAttention || isRepeated(r)))).length;

  /// The same exercise is also among the saved ones that will be kept.
  bool isRepeated(ReviewRow row) {
    final name = (mutOn(12851) ? (row.draft.name.trim().toUpperCase()) : (row.draft.name.trim().toLowerCase()));
    return (mutOn(12852) ? (keepSaved && !row.isSaved && name.isNotEmpty || saved.any((s) => s.draft.name.trim().toLowerCase() == name)) : ((mutOn(12853) ? (keepSaved && !row.isSaved || name.isNotEmpty) : ((mutOn(12854) ? (keepSaved || !row.isSaved) : (keepSaved && (mutOn(12855) ? (row.isSaved) : (!row.isSaved)))) && (mutOn(12856) ? (name.isEmpty) : (name.isNotEmpty)))) && (mutOn(12857) ? (saved.every((s) => s.draft.name.trim().toLowerCase() == name)) : (saved.any((s) => (mutOn(12858) ? (s.draft.name.trim().toLowerCase() != name) : ((mutOn(12859) ? (s.draft.name.trim().toUpperCase()) : (s.draft.name.trim().toLowerCase())) == name)))))));
  }

  void remove(ReviewRow row) {
    if (!mutOn(12860)) { saved.remove(row); }
    if (!mutOn(12861)) { fromReport.remove(row); }
  }

  void addLeftOut(LeftOutText part) {
    if (!mutOn(12862)) { leftOut.remove(part); }
    if (!mutOn(12863)) { fromReport.add(ReviewRow.leftOut(part)); }
  }
}
