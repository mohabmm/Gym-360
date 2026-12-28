import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart';

import '../../../../core/error_text.dart';
import '../../../../core/coach_lists.dart';
import '../../../../core/number_inputs.dart';
import '../../../../core/providers.dart';
import '../../../../core/router.dart';
import '../../../../core/unsaved_guard.dart';
import '../../../clients/presentation/providers/client_providers.dart';
import '../pt/exercises/session_exercises_draft.dart';
import '../pt/report_exercises/report_exercises_providers.dart';
import '../providers/session_providers.dart';

class PostSessionLogScreen extends ConsumerStatefulWidget {
  final String sessionId;
  final String? initialNotes;

  const PostSessionLogScreen({
    super.key,
    required this.sessionId,
    this.initialNotes,
  });

  @override
  ConsumerState<PostSessionLogScreen> createState() =>
      _PostSessionLogScreenState();
}

class _PostSessionLogScreenState
    extends ConsumerState<PostSessionLogScreen> {
  int _trainerRating = 5;
  late final TextEditingController _trainerNotesController =
      TextEditingController(text: widget.initialNotes ?? '');
  final List<_ExerciseRow> _exercises = <_ExerciseRow>[];
  bool _isSubmitting = false;

  @override
  void dispose() {
    _trainerNotesController.dispose();
    for (final row in _exercises) {
      row.dispose();
    }
    super.dispose();
  }

  /// The notes brought from the live session are not saved either until the coach closes it here.
  bool get _hasUnsaved => _exercises.isNotEmpty || (!_trainerLogSaved && _trainerNotesController.text.trim().isNotEmpty);

  void _addExercise() {
    setState(() => _exercises.add(_ExerciseRow()));
  }

  void _removeExercise(int index) {
    setState(() {
      _exercises[index].dispose();
      _exercises.removeAt(index);
    });
  }

  /// Set once the trainer log (notes + rating) is saved. The backend rejects a
  /// second one, so a retry after the exercise rows failed must skip it.
  bool _trainerLogSaved = false;

  Future<void> _submit() async {
    if (_exercises.any((e) => e.isMissingName)) return _tellNameMissing();
    if (_exercises.any((e) => e.isMissingCounts)) return _tellCountsMissing();
    setState(() => _isSubmitting = true);
    try {
      final trainerId = ref.read(authProvider).user?.id;
      if (trainerId == null) {
        throw Exception('No authenticated trainer');
      }
      final notes = _trainerNotesController.text.trim();
      final apiClient = ref.read(apiClientProvider);
      if (!_trainerLogSaved) {
        await apiClient.postVoid(
          ApiEndpoints.sessionTrainerLog(SessionId(widget.sessionId)),
          data: {
            'trainerId': trainerId,
            'exercisesPerformed': notes.isEmpty ? '-' : notes,
            'clientEffortRating': _trainerRating,
            'nextSessionFocus': notes.isEmpty ? null : notes,
            'attendanceConfirmed': true,
          },
        );
        _trainerLogSaved = true;
      }

      await _saveExercises();

      refreshCoachLists(ref.invalidate);
      if (mounted) context.go(AppRoutes.home);
    } catch (e) {
      if (mounted) {
        setState(() => _isSubmitting = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failureOf(context, e))));
      }
    }
  }

  void _tellNameMissing() {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(isArabic
          ? 'فيه تمرين من غير اسم. اكتب اسمه أو امسحه.'
          : 'One exercise has no name. Write it, or remove the exercise.'),
    ));
  }

  void _tellCountsMissing() {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(isArabic
          ? 'فيه تمرين من غير عدد المجموعات أو العدّات. اكتبهم.'
          : 'One exercise has no sets or reps. Write them.'),
    ));
  }

  /// Saves the exercises added here after the ones done live: a save replaces the session's whole
  /// list, so sending only the new ones wiped every set logged during the session.
  Future<void> _saveExercises() async {
    final added = _exercises.where((e) => e.nameController.text.trim().isNotEmpty).toList();
    if (added.isEmpty) return;
    final saved = await ref.refresh(savedSessionExercisesProvider(widget.sessionId).future);
    await ref.read(apiClientProvider).postVoid(
      ApiEndpoints.sessionExerciseLogs(SessionId(widget.sessionId)),
      data: {
        'items': [
          for (final (i, row) in saved.indexed) row.toJson(i),
          for (final (i, row) in added.indexed) row.toJson(saved.length + i),
        ],
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isArabic =
        Localizations.localeOf(context).languageCode == 'ar';
    final theme = Theme.of(context);
    final sessionAsync =
        ref.watch(sessionDetailProvider(widget.sessionId));

    return ListenableBuilder(
      listenable: _trainerNotesController,
      builder: (context, page) =>
          UnsavedGuard(hasUnsaved: _hasUnsaved, isArabic: isArabic, body: _notSaved(isArabic), child: page!),
      child: _page(theme, sessionAsync, isArabic: isArabic),
    );
  }

  static String _notSaved(bool isArabic) =>
      isArabic ? 'اللي كتبته عن الحصة لسه ما اتحفظش.' : 'What you wrote about the session is not saved yet.';

  /// "Session completed!" is on the page, so the coach may think the notes are saved too.
  Future<void> _goHome(bool isArabic) async {
    final leaves = !_hasUnsaved || await UnsavedGuard.leaves(context, body: _notSaved(isArabic), isArabic: isArabic);
    if (leaves && mounted) context.go(AppRoutes.home);
  }

  Widget _page(ThemeData theme, AsyncValue<SessionModel> sessionAsync, {required bool isArabic}) {
    return Scaffold(
      appBar: AppBar(
        title: Text(isArabic ? 'تقرير الجلسة' : 'Session Summary'),
        automaticallyImplyLeading: false,
      ),
      body: TabletBody(child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.success.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                const Icon(Icons.check_circle,
                    color: AppColors.success, size: 48),
                const SizedBox(height: 8),
                Text(
                  isArabic ? 'تمت الجلسة بنجاح!' : 'Session completed!',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.success,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          sessionAsync.when(
            data: (session) {
              final names = ref.watch(clientNameByIdProvider);
              final clientName = names[session.memberId] ??
                  (isArabic ? 'عميل' : 'Client');
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isArabic ? 'ملخص الجلسة' : 'Session Summary',
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 12),
                      _SummaryRow(
                        icon: Icons.person,
                        label: isArabic ? 'العميل' : 'Client',
                        value: clientName,
                      ),
                      _SummaryRow(
                        icon: Icons.access_time,
                        label: isArabic ? 'الوقت' : 'Time',
                        value: DateFormat('hh:mm a', isArabic ? 'ar' : 'en')
                            .format(session.scheduledAt),
                      ),
                      _SummaryRow(
                        icon: Icons.timer,
                        label: isArabic ? 'المدة' : 'Duration',
                        value:
                            '${session.durationMinutes} ${isArabic ? 'دقيقة' : 'min'}',
                      ),
                    ],
                  ),
                ),
              );
            },
            loading: () => const ShimmerCard(height: 150),
            error: (_, __) => const SizedBox.shrink(),
          ),
          const SizedBox(height: 16),

          // Per-exercise log
          Row(
            children: [
              Expanded(
                child: Text(
                  isArabic ? 'سجل التمارين' : 'Exercise log',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              TextButton.icon(
                onPressed: _addExercise,
                icon: const Icon(Icons.add),
                label: Text(isArabic ? 'تمرين' : 'Exercise'),
              ),
            ],
          ),
          _SavedLive(sessionId: widget.sessionId, isArabic: isArabic),
          if (_exercises.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                isArabic
                    ? 'اضغط على «+ تمرين» لإضافة تمارين الجلسة (اختياري)'
                    : 'Tap "+ Exercise" to record per-exercise actuals (optional)',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.hintColor),
              ),
            ),
          for (var i = 0; i < _exercises.length; i++) ...[
            _ExerciseEditor(
              row: _exercises[i],
              index: i,
              isArabic: isArabic,
              onRemove: () => _removeExercise(i),
            ),
            const SizedBox(height: 8),
          ],

          const SizedBox(height: 16),

          // Trainer notes for next time
          Text(
            isArabic ? 'ملاحظات للجلسة القادمة' : 'Notes for Next Session',
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          AppTextField(
            label: isArabic ? 'ملاحظات' : 'Notes',
            hint: isArabic
                ? 'ما الذي تريد التركيز عليه في الجلسة القادمة؟'
                : 'What to focus on next time?',
            controller: _trainerNotesController,
            maxLines: 4,
          ),
          const SizedBox(height: 24),

          AppButton(
            text: isArabic ? 'إغلاق الجلسة' : 'Close Session',
            onPressed: _isSubmitting ? null : _submit,
            isLoading: _isSubmitting,
          ),
          const SizedBox(height: 12),
          AppButton.outlined(
            text: isArabic ? 'العودة للرئيسية' : 'Go to Dashboard',
            onPressed: () => _goHome(isArabic),
          ),
        ],
      )),
    );
  }
}

/// The exercises already saved during the session, so the coach does not type them again.
class _SavedLive extends ConsumerWidget {
  final String sessionId;
  final bool isArabic;

  const _SavedLive({required this.sessionId, required this.isArabic});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(savedSessionExercisesProvider(sessionId)).valueOrNull ?? const <ExerciseRowDraft>[];
    if (saved.isEmpty) return const SizedBox.shrink();
    final names = saved.map((e) => e.name).join(isArabic ? '، ' : ', ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Text(isArabic ? 'اتسجل في الحصة: $names' : 'Saved from the session: $names'),
    );
  }
}

class _ExerciseRow {
  final TextEditingController nameController = TextEditingController();
  final TextEditingController setsController =
      TextEditingController(text: _firstSets);
  final TextEditingController repsController =
      TextEditingController(text: _firstReps);
  final TextEditingController weightController = TextEditingController();
  final TextEditingController notesController = TextEditingController();

  /// The coach wrote something in it, which would be lost without a word: only named ones are saved.
  bool get isMissingName =>
      nameController.text.trim().isEmpty &&
      (weightController.text.isNotEmpty || notesController.text.trim().isNotEmpty || !_hasFirstCounts);

  /// Saved as one set of one before, which nobody did.
  bool get isMissingCounts =>
      nameController.text.trim().isNotEmpty &&
      (setsController.text.trim().isEmpty || repsController.text.trim().isEmpty);

  bool get _hasFirstCounts => setsController.text == _firstSets && repsController.text == _firstReps;

  static const _firstSets = '3';
  static const _firstReps = '10';

  Map<String, dynamic> toJson(int orderIndex) {
    final reps = repsController.text.trim();
    final notes = notesController.text.trim();
    return {
      'exerciseName': nameController.text.trim(),
      'orderIndex': orderIndex,
      'sets': parseWholeNumber(setsController.text) ?? 1,
      'reps': ExerciseRowDraft.westernDigits(reps),
      'weight': parseDecimalNumber(weightController.text),
      'notes': notes.isEmpty ? null : notes,
    };
  }

  void dispose() {
    nameController.dispose();
    setsController.dispose();
    repsController.dispose();
    weightController.dispose();
    notesController.dispose();
  }
}

class _ExerciseEditor extends StatelessWidget {
  final _ExerciseRow row;
  final int index;
  final bool isArabic;
  final VoidCallback onRemove;

  const _ExerciseEditor({
    required this.row,
    required this.index,
    required this.isArabic,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 12,
                backgroundColor: theme.colorScheme.primary,
                child: Text(
                  '${index + 1}',
                  style: theme.textTheme.labelSmall
                      ?.copyWith(color: theme.colorScheme.onPrimary),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: row.nameController,
                  decoration: InputDecoration(
                    isDense: true,
                    border: const OutlineInputBorder(),
                    labelText:
                        isArabic ? 'اسم التمرين' : 'Exercise name',
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close),
                color: theme.colorScheme.error,
                tooltip: isArabic ? 'حذف' : 'Remove',
                onPressed: onRemove,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: row.setsController,
                  keyboardType: TextInputType.number,
                  inputFormatters: const [NumberInputFormatter(digits: 2)],
                  decoration: InputDecoration(
                    isDense: true,
                    border: const OutlineInputBorder(),
                    labelText: isArabic ? 'المجموعات' : 'Sets',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: row.repsController,
                  decoration: InputDecoration(
                    isDense: true,
                    border: const OutlineInputBorder(),
                    labelText: isArabic ? 'التكرارات' : 'Reps',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: row.weightController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: const [NumberInputFormatter(decimals: 2)],
                  decoration: InputDecoration(
                    isDense: true,
                    border: const OutlineInputBorder(),
                    labelText: isArabic ? 'الوزن (كجم)' : 'Weight (kg)',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: row.notesController,
            maxLines: 2,
            decoration: InputDecoration(
              isDense: true,
              border: const OutlineInputBorder(),
              labelText: isArabic ? 'ملاحظات' : 'Notes',
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _SummaryRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 16, color: AppColors.grey400),
          const SizedBox(width: 8),
          Text(
            '$label: ',
            style: theme.textTheme.bodySmall
                ?.copyWith(color: AppColors.grey500),
          ),
          Expanded(
            child: Text(
              value,
              style: theme.textTheme.bodySmall
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
