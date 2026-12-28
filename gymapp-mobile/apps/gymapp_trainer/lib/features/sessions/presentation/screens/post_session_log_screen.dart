import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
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
    if (!mutOn(14007)) { _trainerNotesController.dispose(); }
    for (final row in _exercises) {
      if (!mutOn(14008)) { row.dispose(); }
    }
    super.dispose();
  }

  /// The notes brought from the live session are not saved either until the coach closes it here.
  bool get _hasUnsaved => (mutOn(14009) ? (_exercises.isNotEmpty && (!_trainerLogSaved && _trainerNotesController.text.trim().isNotEmpty)) : ((mutOn(14010) ? (_exercises.isEmpty) : (_exercises.isNotEmpty)) || ((mutOn(14011) ? (!_trainerLogSaved || _trainerNotesController.text.trim().isNotEmpty) : ((mutOn(14012) ? (_trainerLogSaved) : (!_trainerLogSaved)) && (mutOn(14013) ? (_trainerNotesController.text.trim().isEmpty) : (_trainerNotesController.text.trim().isNotEmpty)))))));

  void _addExercise() {
    if (!mutOn(14014)) { setState(() => _exercises.add(_ExerciseRow())); }
  }

  void _removeExercise(int index) {
    if (!mutOn(14015)) { setState(() {
      if (!mutOn(14016)) { _exercises[index].dispose(); }
      if (!mutOn(14017)) { _exercises.removeAt(index); }
    }); }
  }

  /// Set once the trainer log (notes + rating) is saved. The backend rejects a
  /// second one, so a retry after the exercise rows failed must skip it.
  bool _trainerLogSaved = false;

  Future<void> _submit() async {
    if ((mutOn(14019) ? (_exercises.every((e) => e.isMissingName)) : mutOn(14018) ? (!(_exercises.any((e) => e.isMissingName))) : (_exercises.any((e) => e.isMissingName)))) return _tellNameMissing();
    if ((mutOn(14020) ? (!(_exercises.any((e) => e.isMissingCounts))) : mutOn(14021) ? (_exercises.every((e) => e.isMissingCounts)) : (_exercises.any((e) => e.isMissingCounts)))) return _tellCountsMissing();
    if (!mutOn(14022)) { setState(() => _isSubmitting = (mutOn(14023) ? (false) : (true))); }
    try {
      final trainerId = ref.read(authProvider).user?.id;
      if (trainerId == null) {
        if (!mutOn(14025)) { throw Exception('No authenticated trainer'); }
      }
      final notes = _trainerNotesController.text.trim();
      final apiClient = ref.read(apiClientProvider);
      if ((mutOn(14026) ? (_trainerLogSaved) : (!_trainerLogSaved))) {
        if (!mutOn(14027)) { await apiClient.postVoid(
          ApiEndpoints.sessionTrainerLog(SessionId(widget.sessionId)),
          data: {
            'trainerId': trainerId,
            'exercisesPerformed': (mutOn(14028) ? (!(notes.isEmpty)) : mutOn(14029) ? (notes.isNotEmpty) : (notes.isEmpty)) ? '-' : notes,
            'clientEffortRating': _trainerRating,
            'nextSessionFocus': (mutOn(14031) ? (notes.isNotEmpty) : mutOn(14030) ? (!(notes.isEmpty)) : (notes.isEmpty)) ? null : notes,
            'attendanceConfirmed': (mutOn(14032) ? (false) : (true)),
          },
        ); }
        if (!mutOn(14033)) { _trainerLogSaved = (mutOn(14034) ? (false) : (true)); }
      }

      if (!mutOn(14035)) { await _saveExercises(); }

      if (!mutOn(14036)) { refreshCoachLists(ref.invalidate); }
      if ((mutOn(14037) ? (!(mounted)) : (mounted))) if (!mutOn(14038)) { context.go(AppRoutes.home); }
    } catch (e) {
      if ((mutOn(14039) ? (!(mounted)) : (mounted))) {
        if (!mutOn(14040)) { setState(() => _isSubmitting = (mutOn(14041) ? (true) : (false))); }
        if (!mutOn(14042)) { ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failureOf(context, e)))); }
      }
    }
  }

  void _tellNameMissing() {
    final isArabic = (mutOn(14043) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    if (!mutOn(14044)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text((mutOn(14045) ? (!(isArabic)) : (isArabic))
          ? 'فيه تمرين من غير اسم. اكتب اسمه أو امسحه.'
          : 'One exercise has no name. Write it, or remove the exercise.'),
    )); }
  }

  void _tellCountsMissing() {
    final isArabic = (mutOn(14046) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    if (!mutOn(14047)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text((mutOn(14048) ? (!(isArabic)) : (isArabic))
          ? 'فيه تمرين من غير عدد المجموعات أو العدّات. اكتبهم.'
          : 'One exercise has no sets or reps. Write them.'),
    )); }
  }

  /// Saves the exercises added here after the ones done live: a save replaces the session's whole
  /// list, so sending only the new ones wiped every set logged during the session.
  Future<void> _saveExercises() async {
    final added = _exercises.where((e) => (mutOn(14049) ? (e.nameController.text.trim().isEmpty) : (e.nameController.text.trim().isNotEmpty))).toList();
    if ((mutOn(14050) ? (!(added.isEmpty)) : mutOn(14051) ? (added.isNotEmpty) : (added.isEmpty))) return;
    final saved = await ref.refresh(savedSessionExercisesProvider(widget.sessionId).future);
    if (!mutOn(14052)) { await ref.read(apiClientProvider).postVoid(
      ApiEndpoints.sessionExerciseLogs(SessionId(widget.sessionId)),
      data: {
        'items': [
          for (final (i, row) in saved.indexed) row.toJson(i),
          for (final (i, row) in added.indexed) row.toJson(saved.length + i),
        ],
      },
    ); }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic =
        (mutOn(14053) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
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
      (mutOn(14054) ? (!(isArabic)) : (isArabic)) ? 'اللي كتبته عن الحصة لسه ما اتحفظش.' : 'What you wrote about the session is not saved yet.';

  /// "Session completed!" is on the page, so the coach may think the notes are saved too.
  Future<void> _goHome(bool isArabic) async {
    final leaves = (mutOn(14055) ? (!_hasUnsaved && await UnsavedGuard.leaves(context, body: _notSaved(isArabic), isArabic: isArabic)) : ((mutOn(14056) ? (_hasUnsaved) : (!_hasUnsaved)) || await UnsavedGuard.leaves(context, body: _notSaved(isArabic), isArabic: isArabic)));
    if ((mutOn(14057) ? (leaves || mounted) : (leaves && mounted))) if (!mutOn(14058)) { context.go(AppRoutes.home); }
  }

  Widget _page(ThemeData theme, AsyncValue<SessionModel> sessionAsync, {required bool isArabic}) {
    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(14059) ? (!(isArabic)) : (isArabic)) ? 'تقرير الجلسة' : 'Session Summary'),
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
                  (mutOn(14060) ? (!(isArabic)) : (isArabic)) ? 'تمت الجلسة بنجاح!' : 'Session completed!',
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
                  ((mutOn(14061) ? (!(isArabic)) : (isArabic)) ? 'عميل' : 'Client');
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (mutOn(14062) ? (!(isArabic)) : (isArabic)) ? 'ملخص الجلسة' : 'Session Summary',
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 12),
                      _SummaryRow(
                        icon: Icons.person,
                        label: (mutOn(14063) ? (!(isArabic)) : (isArabic)) ? 'العميل' : 'Client',
                        value: clientName,
                      ),
                      _SummaryRow(
                        icon: Icons.access_time,
                        label: (mutOn(14064) ? (!(isArabic)) : (isArabic)) ? 'الوقت' : 'Time',
                        value: DateFormat('hh:mm a', (mutOn(14065) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en')
                            .format(session.scheduledAt),
                      ),
                      _SummaryRow(
                        icon: Icons.timer,
                        label: (mutOn(14066) ? (!(isArabic)) : (isArabic)) ? 'المدة' : 'Duration',
                        value:
                            '${session.durationMinutes} ${(mutOn(14067) ? (!(isArabic)) : (isArabic)) ? 'دقيقة' : 'min'}',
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
                  (mutOn(14068) ? (!(isArabic)) : (isArabic)) ? 'سجل التمارين' : 'Exercise log',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              TextButton.icon(
                onPressed: _addExercise,
                icon: const Icon(Icons.add),
                label: Text((mutOn(14069) ? (!(isArabic)) : (isArabic)) ? 'تمرين' : 'Exercise'),
              ),
            ],
          ),
          _SavedLive(sessionId: widget.sessionId, isArabic: isArabic),
          if ((mutOn(14070) ? (!(_exercises.isEmpty)) : mutOn(14071) ? (_exercises.isNotEmpty) : (_exercises.isEmpty)))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                (mutOn(14072) ? (!(isArabic)) : (isArabic))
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
            (mutOn(14073) ? (!(isArabic)) : (isArabic)) ? 'ملاحظات للجلسة القادمة' : 'Notes for Next Session',
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          AppTextField(
            label: (mutOn(14074) ? (!(isArabic)) : (isArabic)) ? 'ملاحظات' : 'Notes',
            hint: (mutOn(14075) ? (!(isArabic)) : (isArabic))
                ? 'ما الذي تريد التركيز عليه في الجلسة القادمة؟'
                : 'What to focus on next time?',
            controller: _trainerNotesController,
            maxLines: 4,
          ),
          const SizedBox(height: 24),

          AppButton(
            text: (mutOn(14076) ? (!(isArabic)) : (isArabic)) ? 'إغلاق الجلسة' : 'Close Session',
            onPressed: (mutOn(14077) ? (!(_isSubmitting)) : (_isSubmitting)) ? null : _submit,
            isLoading: _isSubmitting,
          ),
          const SizedBox(height: 12),
          AppButton.outlined(
            text: (mutOn(14078) ? (!(isArabic)) : (isArabic)) ? 'العودة للرئيسية' : 'Go to Dashboard',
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
    if ((mutOn(14079) ? (!(saved.isEmpty)) : mutOn(14080) ? (saved.isNotEmpty) : (saved.isEmpty))) return const SizedBox.shrink();
    final names = saved.map((e) => e.name).join((mutOn(14081) ? (!(isArabic)) : (isArabic)) ? '، ' : ', ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Text((mutOn(14082) ? (!(isArabic)) : (isArabic)) ? 'اتسجل في الحصة: $names' : 'Saved from the session: $names'),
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
      (mutOn(14083) ? (nameController.text.trim().isEmpty ||
      (weightController.text.isNotEmpty || notesController.text.trim().isNotEmpty || !_hasFirstCounts)) : ((mutOn(14084) ? (nameController.text.trim().isNotEmpty) : (nameController.text.trim().isEmpty)) &&
      ((mutOn(14085) ? (weightController.text.isNotEmpty || notesController.text.trim().isNotEmpty && !_hasFirstCounts) : ((mutOn(14086) ? (weightController.text.isNotEmpty && notesController.text.trim().isNotEmpty) : ((mutOn(14087) ? (weightController.text.isEmpty) : (weightController.text.isNotEmpty)) || (mutOn(14088) ? (notesController.text.trim().isEmpty) : (notesController.text.trim().isNotEmpty)))) || (mutOn(14089) ? (_hasFirstCounts) : (!_hasFirstCounts)))))));

  /// Saved as one set of one before, which nobody did.
  bool get isMissingCounts =>
      (mutOn(14090) ? (nameController.text.trim().isNotEmpty ||
      (setsController.text.trim().isEmpty || repsController.text.trim().isEmpty)) : ((mutOn(14091) ? (nameController.text.trim().isEmpty) : (nameController.text.trim().isNotEmpty)) &&
      ((mutOn(14092) ? (setsController.text.trim().isEmpty && repsController.text.trim().isEmpty) : ((mutOn(14093) ? (setsController.text.trim().isNotEmpty) : (setsController.text.trim().isEmpty)) || (mutOn(14094) ? (repsController.text.trim().isNotEmpty) : (repsController.text.trim().isEmpty)))))));

  bool get _hasFirstCounts => (mutOn(14095) ? (setsController.text == _firstSets || repsController.text == _firstReps) : ((mutOn(14096) ? (setsController.text != _firstSets) : (setsController.text == _firstSets)) && (mutOn(14097) ? (repsController.text != _firstReps) : (repsController.text == _firstReps))));

  static const _firstSets = '3';
  static const _firstReps = '10';

  Map<String, dynamic> toJson(int orderIndex) {
    final reps = repsController.text.trim();
    final notes = notesController.text.trim();
    return {
      'exerciseName': nameController.text.trim(),
      'orderIndex': orderIndex,
      'sets': (mutOn(14098) ? ((1)) : (parseWholeNumber(setsController.text) ?? (mutOn(14099) ? (2) : (1)))),
      'reps': ExerciseRowDraft.westernDigits(reps),
      'weight': parseDecimalNumber(weightController.text),
      'notes': (mutOn(14101) ? (notes.isNotEmpty) : mutOn(14100) ? (!(notes.isEmpty)) : (notes.isEmpty)) ? null : notes,
    };
  }

  void dispose() {
    if (!mutOn(14102)) { nameController.dispose(); }
    if (!mutOn(14103)) { setsController.dispose(); }
    if (!mutOn(14104)) { repsController.dispose(); }
    if (!mutOn(14105)) { weightController.dispose(); }
    if (!mutOn(14106)) { notesController.dispose(); }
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
                        (mutOn(14107) ? (!(isArabic)) : (isArabic)) ? 'اسم التمرين' : 'Exercise name',
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close),
                color: theme.colorScheme.error,
                tooltip: (mutOn(14108) ? (!(isArabic)) : (isArabic)) ? 'حذف' : 'Remove',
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
                    labelText: (mutOn(14109) ? (!(isArabic)) : (isArabic)) ? 'المجموعات' : 'Sets',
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
                    labelText: (mutOn(14110) ? (!(isArabic)) : (isArabic)) ? 'التكرارات' : 'Reps',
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
                    labelText: (mutOn(14111) ? (!(isArabic)) : (isArabic)) ? 'الوزن (كجم)' : 'Weight (kg)',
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
              labelText: (mutOn(14112) ? (!(isArabic)) : (isArabic)) ? 'ملاحظات' : 'Notes',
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
