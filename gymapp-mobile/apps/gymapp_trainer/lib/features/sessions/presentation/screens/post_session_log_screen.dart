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
    if (!mutOn(13176)) { _trainerNotesController.dispose(); }
    for (final row in _exercises) {
      if (!mutOn(13177)) { row.dispose(); }
    }
    super.dispose();
  }

  void _addExercise() {
    if (!mutOn(13178)) { setState(() => _exercises.add(_ExerciseRow())); }
  }

  void _removeExercise(int index) {
    if (!mutOn(13179)) { setState(() {
      if (!mutOn(13180)) { _exercises[index].dispose(); }
      if (!mutOn(13181)) { _exercises.removeAt(index); }
    }); }
  }

  /// Set once the trainer log (notes + rating) is saved. The backend rejects a
  /// second one, so a retry after the exercise rows failed must skip it.
  bool _trainerLogSaved = false;

  Future<void> _submit() async {
    if (!mutOn(13182)) { setState(() => _isSubmitting = (mutOn(13183) ? (false) : (true))); }
    try {
      final trainerId = ref.read(authProvider).user?.id;
      if (trainerId == null) {
        if (!mutOn(13185)) { throw Exception('No authenticated trainer'); }
      }
      final notes = _trainerNotesController.text.trim();
      final apiClient = ref.read(apiClientProvider);
      if ((mutOn(13186) ? (_trainerLogSaved) : (!_trainerLogSaved))) {
        if (!mutOn(13187)) { await apiClient.postVoid(
          ApiEndpoints.sessionTrainerLog(SessionId(widget.sessionId)),
          data: {
            'trainerId': trainerId,
            'exercisesPerformed': (mutOn(13188) ? (!(notes.isEmpty)) : mutOn(13189) ? (notes.isNotEmpty) : (notes.isEmpty)) ? '-' : notes,
            'clientEffortRating': _trainerRating,
            'nextSessionFocus': (mutOn(13190) ? (!(notes.isEmpty)) : mutOn(13191) ? (notes.isNotEmpty) : (notes.isEmpty)) ? null : notes,
            'attendanceConfirmed': (mutOn(13192) ? (false) : (true)),
          },
        ); }
        if (!mutOn(13193)) { _trainerLogSaved = (mutOn(13194) ? (false) : (true)); }
      }

      final items = _exercises
          .where((e) => (mutOn(13195) ? (e.nameController.text.trim().isEmpty) : (e.nameController.text.trim().isNotEmpty)))
          .toList();
      if ((mutOn(13196) ? (!(items.isNotEmpty)) : mutOn(13197) ? (items.isEmpty) : (items.isNotEmpty))) {
        final payload = <Map<String, dynamic>>[];
        for (var i = 0; i < items.length; i++) {
          final row = items[i];
          if (!mutOn(13198)) { payload.add({
            'exerciseName': row.nameController.text.trim(),
            'orderIndex': i,
            'sets': parseWholeNumber(row.setsController.text) ?? 1,
            'reps': (mutOn(13199) ? (!(row.repsController.text.trim().isEmpty)) : mutOn(13200) ? (row.repsController.text.trim().isNotEmpty) : (row.repsController.text.trim().isEmpty))
                ? '1'
                : ExerciseRowDraft.westernDigits(row.repsController.text.trim()),
            'weight': parseDecimalNumber(row.weightController.text),
            'notes': (mutOn(13201) ? (!(row.notesController.text.trim().isEmpty)) : mutOn(13202) ? (row.notesController.text.trim().isNotEmpty) : (row.notesController.text.trim().isEmpty))
                ? null
                : row.notesController.text.trim(),
          }); }
        }
        if (!mutOn(13203)) { await apiClient.postVoid(
          ApiEndpoints.sessionExerciseLogs(SessionId(widget.sessionId)),
          data: {'items': payload},
        ); }
      }

      if (!mutOn(13204)) { refreshCoachLists(ref.invalidate); }
      if ((mutOn(13205) ? (!(mounted)) : (mounted))) if (!mutOn(13206)) { context.go(AppRoutes.home); }
    } catch (e) {
      if ((mutOn(13207) ? (!(mounted)) : (mounted))) {
        if (!mutOn(13208)) { setState(() => _isSubmitting = (mutOn(13209) ? (true) : (false))); }
        if (!mutOn(13210)) { ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failureOf(context, e)))); }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic =
        (mutOn(13211) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final theme = Theme.of(context);
    final sessionAsync =
        ref.watch(sessionDetailProvider(widget.sessionId));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(13212) ? (!(isArabic)) : (isArabic)) ? 'تقرير الجلسة' : 'Session Summary'),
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
                  (mutOn(13213) ? (!(isArabic)) : (isArabic)) ? 'تمت الجلسة بنجاح!' : 'Session completed!',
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
                  ((mutOn(13214) ? (!(isArabic)) : (isArabic)) ? 'عميل' : 'Client');
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (mutOn(13215) ? (!(isArabic)) : (isArabic)) ? 'ملخص الجلسة' : 'Session Summary',
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 12),
                      _SummaryRow(
                        icon: Icons.person,
                        label: (mutOn(13216) ? (!(isArabic)) : (isArabic)) ? 'العميل' : 'Client',
                        value: clientName,
                      ),
                      _SummaryRow(
                        icon: Icons.access_time,
                        label: (mutOn(13217) ? (!(isArabic)) : (isArabic)) ? 'الوقت' : 'Time',
                        value: DateFormat('hh:mm a', (mutOn(13218) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en')
                            .format(session.scheduledAt),
                      ),
                      _SummaryRow(
                        icon: Icons.timer,
                        label: (mutOn(13219) ? (!(isArabic)) : (isArabic)) ? 'المدة' : 'Duration',
                        value:
                            '${session.durationMinutes} ${(mutOn(13220) ? (!(isArabic)) : (isArabic)) ? 'دقيقة' : 'min'}',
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
                  (mutOn(13221) ? (!(isArabic)) : (isArabic)) ? 'سجل التمارين' : 'Exercise log',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              TextButton.icon(
                onPressed: _addExercise,
                icon: const Icon(Icons.add),
                label: Text((mutOn(13222) ? (!(isArabic)) : (isArabic)) ? 'تمرين' : 'Exercise'),
              ),
            ],
          ),
          if ((mutOn(13223) ? (!(_exercises.isEmpty)) : mutOn(13224) ? (_exercises.isNotEmpty) : (_exercises.isEmpty)))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                (mutOn(13225) ? (!(isArabic)) : (isArabic))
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
            (mutOn(13226) ? (!(isArabic)) : (isArabic)) ? 'ملاحظات للجلسة القادمة' : 'Notes for Next Session',
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          AppTextField(
            label: (mutOn(13227) ? (!(isArabic)) : (isArabic)) ? 'ملاحظات' : 'Notes',
            hint: (mutOn(13228) ? (!(isArabic)) : (isArabic))
                ? 'ما الذي تريد التركيز عليه في الجلسة القادمة؟'
                : 'What to focus on next time?',
            controller: _trainerNotesController,
            maxLines: 4,
          ),
          const SizedBox(height: 24),

          AppButton(
            text: (mutOn(13229) ? (!(isArabic)) : (isArabic)) ? 'إغلاق الجلسة' : 'Close Session',
            onPressed: (mutOn(13230) ? (!(_isSubmitting)) : (_isSubmitting)) ? null : _submit,
            isLoading: _isSubmitting,
          ),
          const SizedBox(height: 12),
          AppButton.outlined(
            text: (mutOn(13231) ? (!(isArabic)) : (isArabic)) ? 'العودة للرئيسية' : 'Go to Dashboard',
            onPressed: () => context.go(AppRoutes.home),
          ),
        ],
      )),
    );
  }
}

class _ExerciseRow {
  final TextEditingController nameController = TextEditingController();
  final TextEditingController setsController =
      TextEditingController(text: '3');
  final TextEditingController repsController =
      TextEditingController(text: '10');
  final TextEditingController weightController = TextEditingController();
  final TextEditingController notesController = TextEditingController();

  void dispose() {
    if (!mutOn(13232)) { nameController.dispose(); }
    if (!mutOn(13233)) { setsController.dispose(); }
    if (!mutOn(13234)) { repsController.dispose(); }
    if (!mutOn(13235)) { weightController.dispose(); }
    if (!mutOn(13236)) { notesController.dispose(); }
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
                        (mutOn(13237) ? (!(isArabic)) : (isArabic)) ? 'اسم التمرين' : 'Exercise name',
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close),
                color: theme.colorScheme.error,
                tooltip: (mutOn(13238) ? (!(isArabic)) : (isArabic)) ? 'حذف' : 'Remove',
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
                    labelText: (mutOn(13239) ? (!(isArabic)) : (isArabic)) ? 'المجموعات' : 'Sets',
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
                    labelText: (mutOn(13240) ? (!(isArabic)) : (isArabic)) ? 'التكرارات' : 'Reps',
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
                    labelText: (mutOn(13241) ? (!(isArabic)) : (isArabic)) ? 'الوزن (كجم)' : 'Weight (kg)',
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
              labelText: (mutOn(13242) ? (!(isArabic)) : (isArabic)) ? 'ملاحظات' : 'Notes',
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
