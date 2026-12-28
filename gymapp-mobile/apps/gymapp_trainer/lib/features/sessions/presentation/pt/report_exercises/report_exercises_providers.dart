import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../../core/providers.dart';
import '../../../../plans/data/plan_api.dart';
import '../../../domain/voice_report/exercise_matcher.dart';
import '../../../domain/voice_report/report_exercises.dart';
import '../exercises/session_exercises_draft.dart';
import '../voice_note/session_voice_note_screen.dart';

/// The gym's whole exercise library (built-in and its own), to match what the coach said.
final gymExerciseLibraryProvider = FutureProvider.autoDispose<List<LibraryName>>((ref) async {
  final api = ref.watch(apiClientProvider);
  final plansOn = ref.watch(isFeatureEnabledProvider(FeatureFlagKeys.ptTrainingPlan));
  final path = (mutOn(13551) ? (!(plansOn)) : (plansOn)) ? ApiEndpoints.planExercises : ApiEndpoints.exercises;

  Future<({List<LibraryName> items, int pages})> page(int number) => api.get(
        path,
        queryParameters: {'page': number, 'pageSize': _pageSize},
        parser: (data) => _page(Map<String, dynamic>.from(data as Map)),
      );

  final first = await page((mutOn(13552) ? (2) : (1)));
  final rest = await Future.wait([for (var p = 2; p <= first.pages && p <= _maxPages; p++) page(p)]);
  return [...first.items, for (final r in rest) ...r.items];
});

const _pageSize = 50;
const _maxPages = 40;

({List<LibraryName> items, int pages}) _page(Map<String, dynamic> json) => (
      items: [
        for (final item in (mutOn(13553) ? ((const [])) : (json['items'] as List? ?? const [])))
          _nameOf(LibraryExercise.fromJson(Map<String, dynamic>.from(item as Map))),
      ],
      pages: (mutOn(13554) ? ((1)) : ((json['totalPages'] as num?)?.toInt() ?? (mutOn(13555) ? (2) : (1)))),
    );

LibraryName _nameOf(LibraryExercise e) =>
    LibraryName(name: e.name, nameAr: e.nameAr, muscleGroups: e.muscleGroups, equipment: e.equipment);

/// The exercises already saved on a session. Saving replaces the whole list, so these are always
/// loaded and shown before anything read from the report is saved.
final savedSessionExercisesProvider =
    FutureProvider.autoDispose.family<List<ExerciseRowDraft>, String>((ref, sessionId) async {
  return ref.watch(apiClientProvider).get<List<ExerciseRowDraft>>(
        ApiEndpoints.sessionExerciseLogs(SessionId(sessionId)),
        parser: (data) => [
          for (final item in (mutOn(13556) ? ((const [])) : (data as List? ?? const []))) _savedRow(Map<String, dynamic>.from(item as Map)),
        ],
      );
});

ExerciseRowDraft _savedRow(Map<String, dynamic> json) => ExerciseRowDraft.fromLog(
      SessionExerciseLogModel.fromJson(json),
      target: ExerciseTargetModel.tryFromJson(json['target']),
    );

/// What the review screen opens with.
class ReportReview {
  final String clientId;
  final ReportExercises read;
  final List<ExerciseRowDraft> saved;
  final List<LibraryName> library;

  const ReportReview({required this.clientId, required this.read, required this.saved, required this.library});
}

/// The session's report read into exercises; null when there is no text to read. Nothing is saved here.
final reportReviewProvider = FutureProvider.autoDispose.family<ReportReview?, String>((ref, sessionId) async {
  final note = await ref.watch(coachSessionVoiceNoteProvider(sessionId).future);
  if (note == null || (mutOn(13559) ? (note.hasText) : (!note.hasText))) return null;
  final saved = await ref.watch(savedSessionExercisesProvider(sessionId).future);
  final library = await _libraryOrEmpty(ref);
  return ReportReview(
    clientId: note.memberId ?? '',
    read: ReportExercises.read(note.transcript!, ExerciseMatcher(library)),
    saved: saved,
    library: library,
  );
});

/// Without the library the numbers are still read; the screen says that names were not matched.
Future<List<LibraryName>> _libraryOrEmpty(Ref ref) async {
  try {
    return await ref.watch(gymExerciseLibraryProvider.future);
  } on ApiException {
    return const [];
  }
}
