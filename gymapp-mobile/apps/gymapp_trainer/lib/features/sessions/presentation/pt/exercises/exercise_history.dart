import 'package:gymapp_core/gymapp_core.dart';

import '../../../domain/voice_report/library_names.dart';
import 'exercise_row_draft.dart';

/// What the client did the last time in one exercise, and what the coach asked for next.
class LastTime {
  final ExerciseEntryModel? entry;
  final ExerciseTargetModel? target;

  const LastTime({this.entry, this.target});

  /// The weight to start from today: the target's, else the heaviest of last time.
  double? get weightToday => target?.weight ?? entry?.weight;

  /// «آخر مرة: 12×60 · 10×72.5 كجم» over «الهدف: 3 × 8-10 @ 75 كجم»; null when there is neither.
  String? text({required bool isArabic}) {
    final s = ExerciseProgressStrings(isArabic);
    final last = entry == null ? '' : s.entryLine(entry!);
    final lines = [
      if (last.isNotEmpty) isArabic ? 'آخر مرة: $last' : 'Last time: $last',
      if (target case final next?) isArabic ? 'الهدف: ${s.target(next)}' : 'Target: ${s.target(next)}',
    ];
    return lines.isEmpty ? null : lines.join('\n');
  }
}

/// The client's board as the form of one session reads it: what is saved for this very session is
/// today, not last time.
class ExerciseHistory {
  final ExerciseProgressModel? _board;
  final String _sessionId;

  const ExerciseHistory(ExerciseProgressModel? board, {required String sessionId})
      : _board = board,
        _sessionId = sessionId;

  const ExerciseHistory.none() : this(null, sessionId: '');

  /// By name, in either language: a plan's exercise and the recorded one are the same to the coach.
  LastTime? of(ExerciseRowDraft row) {
    final names = {plainExerciseName(row.name), plainExerciseName(row.source?.nameAr)}..remove('');
    final exercise = _board?.exercises
        .where((e) => names.contains(plainExerciseName(e.name)) || names.contains(plainExerciseName(e.nameAr)))
        .firstOrNull;
    if (exercise == null) return null;
    final earlier = exercise.entries.where((e) => e.sessionId != _sessionId);
    final isToday = earlier.length < exercise.entries.length;
    final last = earlier.lastOrNull;
    return LastTime(entry: last, target: isToday ? last?.target : exercise.nextTarget);
  }
}
