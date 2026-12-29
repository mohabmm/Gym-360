import '../utils/arabic_counts.dart';
import 'exercise_progress_model.dart';
import 'exercise_progress_strings.dart';

/// How sets are written, the same everywhere: "10×60", the reps and then the kilos.
extension SetLines on ExerciseProgressStrings {
  String get _kilos => isArabic ? 'كجم' : 'kg';

  /// What the member did, set by set: "12×60 · 10×70 · 8×80 kg", "45s · 40s · 30s", "12 · 10 reps".
  String entryLine(ExerciseEntryModel e) {
    final sets = e.setEntries.isEmpty ? _setsOf(e) : e.setEntries;
    if (sets.isEmpty) return _beside(['${e.sets} × ${e.reps}', if (e.weight != null) kg(e.weight)]);
    if (e.isTimed) return sets.map(_timedSet).join(' · ');
    return '${sets.map(_pair).join(' · ')} ${sets.any((s) => s.weight != null) ? _kilos : _repsBeside(sets.last)}';
  }

  String _repsBeside(ExerciseSetEntryModel last) => isArabic ? ArabicNoun.reps.beside(last.reps ?? 0) : 'reps';

  /// The sets of an old row, kept as "10,8,8" or as one count for all; none when it says a range.
  List<ExerciseSetEntryModel> _setsOf(ExerciseEntryModel e) {
    final counts = e.reps.split(',').map((r) => int.tryParse(r.trim())).toList();
    if (e.isTimed || counts.contains(null)) return const [];
    final each = counts.length == 1 ? List.filled(e.sets, counts.single) : counts;
    return [for (final reps in each) ExerciseSetEntryModel(reps: reps, weight: e.weight)];
  }

  /// The coach's per-set remarks: "S2 (10×70 kg): last 2 reps assisted" — one per set that has one.
  List<String> setNotes(ExerciseEntryModel e) => [
        for (final (i, s) in e.setEntries.indexed)
          if (s.hasNote) '${isArabic ? 'م' : 'S'}${i + 1} (${e.isTimed ? _timedSet(s) : _withUnit(s)}): ${s.note}',
      ];

  /// "3 × 8-10 · 60 kg", as the plan writes it too.
  String target(ExerciseTargetModel t) => _beside([_setsToDo(t), if (t.weight != null) kg(t.weight)]);

  String? _setsToDo(ExerciseTargetModel t) {
    final each = t.seconds != null ? duration(t.seconds!) : t.reps;
    if (t.sets == null && (each ?? '').isEmpty) return null;
    return '${t.sets ?? '-'} × ${each ?? '-'}';
  }

  /// The heaviest set, "6×80", or its kilos alone when nobody wrote the reps.
  String topSetValue(ExerciseSetEntryModel top) => top.reps == null ? kg(top.weight) : _pair(top);

  /// "6×80 kg": the same with its unit, for a line that stands on its own.
  String topSetWithUnit(ExerciseSetEntryModel top) => top.reps == null ? kg(top.weight) : _withUnit(top);

  String _withUnit(ExerciseSetEntryModel s) => s.weight == null ? _pair(s) : '${_pair(s)} $_kilos';

  /// On an Arabic screen two bare numbers around a "×" swap places, so the pair is kept together left
  /// to right there.
  String _pair(ExerciseSetEntryModel s) {
    final reps = '${s.reps ?? 0}';
    if (s.weight == null) return reps;
    final pair = '$reps×${number(s.weight!)}';
    return isArabic ? '\u2066$pair\u2069' : pair;
  }

  String _timedSet(ExerciseSetEntryModel s) => [duration(s.seconds ?? 0), if (s.weight != null) '+${kg(s.weight)}'].join(' ');

  static String _beside(List<String?> parts) => parts.nonNulls.join(' · ');
}
