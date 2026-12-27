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
    if (!mutOn(13654)) { _trainerNotesController.dispose(); }
    for (final row in _exercises) {
      if (!mutOn(13655)) { row.dispose(); }
    }
    super.dispose();
  }

  void _addExercise() {
    if (!mutOn(13656)) { setState(() => _exercises.add(_ExerciseRow())); }
  }

  void _removeExercise(int index) {
    if (!mutOn(13657)) { setState(() {
      if (!mutOn(13658)) { _exercises[index].dispose(); }
      if (!mutOn(13659)) { _exercises.removeAt(index); }
    }); }
  }

  /// Set once the trainer log (notes + rating) is saved. The backend rejects a
  /// second one, so a retry after the exercise rows failed must skip it.
  bool _trainerLogSaved = false;

  Future<void> _submit() async {
    if ((mutOn(13660) ? (!(_exercises.any((e) => e.isMissingName))) : mutOn(13661) ? (_exercises.every((e) => e.isMissingName)) : (_exercises.any((e) => e.isMissingName)))) return _tellNameMissing();
    if (!mutOn(13662)) { setState(() => _isSubmitting = (mutOn(13663) ? (false) : (true))); }
    try {
      final trainerId = ref.read(authProvider).user?.id;
      if (trainerId == null) {
        if (!mutOn(13665)) { throw Exception('No authenticated trainer'); }
      }
      final notes = _trainerNotesController.text.trim();
      final apiClient = ref.read(apiClientProvider);
      if ((mutOn(13666) ? (_trainerLogSaved) : (!_trainerLogSaved))) {
        if (!mutOn(13667)) { await apiClient.postVoid(
          ApiEndpoints.sessionTrainerLog(SessionId(widget.sessionId)),
          data: {
            'trainerId': trainerId,
            'exercisesPerformed': (mutOn(13668) ? (!(notes.isEmpty)) : mutOn(13669) ? (notes.isNotEmpty) : (notes.isEmpty)) ? '-' : notes,
            'clientEffortRating': _trainerRating,
            'nextSessionFocus': (mutOn(13670) ? (!(notes.isEmpty)) : mutOn(13671) ? (notes.isNotEmpty) : (notes.isEmpty)) ? null : notes,
            'attendanceConfirmed': (mutOn(13672) ? (false) : (true)),
          },
        ); }
        if (!mutOn(13673)) { _trainerLogSaved = (mutOn(13674) ? (false) : (true)); }
      }

      if (!mutOn(13675)) { await _saveExercises(); }

      if (!mutOn(13676)) { refreshCoachLists(ref.invalidate); }
      if ((mutOn(13677) ? (!(mounted)) : (mounted))) if (!mutOn(13678)) { context.go(AppRoutes.home); }
    } catch (e) {
      if ((mutOn(13679) ? (!(mounted)) : (mounted))) {
        if (!mutOn(13680)) { setState(() => _isSubmitting = (mutOn(13681) ? (true) : (false))); }
        if (!mutOn(13682)) { ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failureOf(context, e)))); }
      }
    }
  }

  void _tellNameMissing() {
    final isArabic = (mutOn(13683) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    if (!mutOn(13684)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text((mutOn(13685) ? (!(isArabic)) : (isArabic))
          ? 'فيه تمرين من غير اسم. اكتب اسمه أو امسحه.'
          : 'One exercise has no name. Write it, or remove the exercise.'),
    )); }
  }

  /// Saves the exercises added here after the ones done live: a save replaces the session's whole
  /// list, so sending only the new ones wiped every set logged during the session.
  Future<void> _saveExercises() async {
    final added = _exercises.where((e) => (mutOn(13686) ? (e.nameController.text.trim().isEmpty) : (e.nameController.text.trim().isNotEmpty))).toList();
    if ((mutOn(13687) ? (!(added.isEmpty)) : mutOn(13688) ? (added.isNotEmpty) : (added.isEmpty))) return;
    final saved = await ref.refresh(savedSessionExercisesProvider(widget.sessionId).future);
    if (!mutOn(13689)) { await ref.read(apiClientProvider).postVoid(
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
        (mutOn(13690) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final theme = Theme.of(context);
    final sessionAsync =
        ref.watch(sessionDetailProvider(widget.sessionId));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(13691) ? (!(isArabic)) : (isArabic)) ? 'تقرير الجلسة' : 'Session Summary'),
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
                  (mutOn(13692) ? (!(isArabic)) : (isArabic)) ? 'تمت الجلسة بنجاح!' : 'Session completed!',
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
                  ((mutOn(13693) ? (!(isArabic)) : (isArabic)) ? 'عميل' : 'Client');
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (mutOn(13694) ? (!(isArabic)) : (isArabic)) ? 'ملخص الجلسة' : 'Session Summary',
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 12),
                      _SummaryRow(
                        icon: Icons.person,
                        label: (mutOn(13695) ? (!(isArabic)) : (isArabic)) ? 'العميل' : 'Client',
                        value: clientName,
                      ),
                      _SummaryRow(
                        icon: Icons.access_time,
                        label: (mutOn(13696) ? (!(isArabic)) : (isArabic)) ? 'الوقت' : 'Time',
                        value: DateFormat('hh:mm a', (mutOn(13697) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en')
                            .format(session.scheduledAt),
                      ),
                      _SummaryRow(
                        icon: Icons.timer,
                        label: (mutOn(13698) ? (!(isArabic)) : (isArabic)) ? 'المدة' : 'Duration',
                        value:
                            '${session.durationMinutes} ${(mutOn(13699) ? (!(isArabic)) : (isArabic)) ? 'دقيقة' : 'min'}',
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
                  (mutOn(13700) ? (!(isArabic)) : (isArabic)) ? 'سجل التمارين' : 'Exercise log',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              TextButton.icon(
                onPressed: _addExercise,
                icon: const Icon(Icons.add),
                label: Text((mutOn(13701) ? (!(isArabic)) : (isArabic)) ? 'تمرين' : 'Exercise'),
              ),
            ],
          ),
          _SavedLive(sessionId: widget.sessionId, isArabic: isArabic),
          if ((mutOn(13702) ? (!(_exercises.isEmpty)) : mutOn(13703) ? (_exercises.isNotEmpty) : (_exercises.isEmpty)))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                (mutOn(13704) ? (!(isArabic)) : (isArabic))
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
            (mutOn(13705) ? (!(isArabic)) : (isArabic)) ? 'ملاحظات للجلسة القادمة' : 'Notes for Next Session',
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          AppTextField(
            label: (mutOn(13706) ? (!(isArabic)) : (isArabic)) ? 'ملاحظات' : 'Notes',
            hint: (mutOn(13707) ? (!(isArabic)) : (isArabic))
                ? 'ما الذي تريد التركيز عليه في الجلسة القادمة؟'
                : 'What to focus on next time?',
            controller: _trainerNotesController,
            maxLines: 4,
          ),
          const SizedBox(height: 24),

          AppButton(
            text: (mutOn(13708) ? (!(isArabic)) : (isArabic)) ? 'إغلاق الجلسة' : 'Close Session',
            onPressed: (mutOn(13709) ? (!(_isSubmitting)) : (_isSubmitting)) ? null : _submit,
            isLoading: _isSubmitting,
          ),
          const SizedBox(height: 12),
          AppButton.outlined(
            text: (mutOn(13710) ? (!(isArabic)) : (isArabic)) ? 'العودة للرئيسية' : 'Go to Dashboard',
            onPressed: () => context.go(AppRoutes.home),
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
    if ((mutOn(13711) ? (!(saved.isEmpty)) : mutOn(13712) ? (saved.isNotEmpty) : (saved.isEmpty))) return const SizedBox.shrink();
    final names = saved.map((e) => e.name).join((mutOn(13713) ? (!(isArabic)) : (isArabic)) ? '، ' : ', ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Text((mutOn(13714) ? (!(isArabic)) : (isArabic)) ? 'اتسجل في الحصة: $names' : 'Saved from the session: $names'),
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
      (mutOn(13715) ? (nameController.text.trim().isEmpty ||
      (weightController.text.isNotEmpty || notesController.text.trim().isNotEmpty || !_hasFirstCounts)) : ((mutOn(13716) ? (nameController.text.trim().isNotEmpty) : (nameController.text.trim().isEmpty)) &&
      ((mutOn(13717) ? (weightController.text.isNotEmpty || notesController.text.trim().isNotEmpty && !_hasFirstCounts) : ((mutOn(13718) ? (weightController.text.isNotEmpty && notesController.text.trim().isNotEmpty) : ((mutOn(13719) ? (weightController.text.isEmpty) : (weightController.text.isNotEmpty)) || (mutOn(13720) ? (notesController.text.trim().isEmpty) : (notesController.text.trim().isNotEmpty)))) || (mutOn(13721) ? (_hasFirstCounts) : (!_hasFirstCounts)))))));

  bool get _hasFirstCounts => (mutOn(13722) ? (setsController.text == _firstSets || repsController.text == _firstReps) : ((mutOn(13723) ? (setsController.text != _firstSets) : (setsController.text == _firstSets)) && (mutOn(13724) ? (repsController.text != _firstReps) : (repsController.text == _firstReps))));

  static const _firstSets = '3';
  static const _firstReps = '10';

  Map<String, dynamic> toJson(int orderIndex) {
    final reps = repsController.text.trim();
    final notes = notesController.text.trim();
    return {
      'exerciseName': nameController.text.trim(),
      'orderIndex': orderIndex,
      'sets': (mutOn(13725) ? ((1)) : (parseWholeNumber(setsController.text) ?? (mutOn(13726) ? (2) : (1)))),
      'reps': (mutOn(13727) ? (!(reps.isEmpty)) : mutOn(13728) ? (reps.isNotEmpty) : (reps.isEmpty)) ? '1' : ExerciseRowDraft.westernDigits(reps),
      'weight': parseDecimalNumber(weightController.text),
      'notes': (mutOn(13729) ? (!(notes.isEmpty)) : mutOn(13730) ? (notes.isNotEmpty) : (notes.isEmpty)) ? null : notes,
    };
  }

  void dispose() {
    if (!mutOn(13731)) { nameController.dispose(); }
    if (!mutOn(13732)) { setsController.dispose(); }
    if (!mutOn(13733)) { repsController.dispose(); }
    if (!mutOn(13734)) { weightController.dispose(); }
    if (!mutOn(13735)) { notesController.dispose(); }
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
                        (mutOn(13736) ? (!(isArabic)) : (isArabic)) ? 'اسم التمرين' : 'Exercise name',
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close),
                color: theme.colorScheme.error,
                tooltip: (mutOn(13737) ? (!(isArabic)) : (isArabic)) ? 'حذف' : 'Remove',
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
                    labelText: (mutOn(13738) ? (!(isArabic)) : (isArabic)) ? 'المجموعات' : 'Sets',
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
                    labelText: (mutOn(13739) ? (!(isArabic)) : (isArabic)) ? 'التكرارات' : 'Reps',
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
                    labelText: (mutOn(13740) ? (!(isArabic)) : (isArabic)) ? 'الوزن (كجم)' : 'Weight (kg)',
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
              labelText: (mutOn(13741) ? (!(isArabic)) : (isArabic)) ? 'ملاحظات' : 'Notes',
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
