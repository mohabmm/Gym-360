import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';
import '../providers/workout_providers.dart';

class WorkoutBuilderScreen extends ConsumerStatefulWidget {
  final String? workoutId;

  const WorkoutBuilderScreen({super.key, this.workoutId});

  @override
  ConsumerState<WorkoutBuilderScreen> createState() =>
      _WorkoutBuilderScreenState();
}

class _WorkoutBuilderScreenState extends ConsumerState<WorkoutBuilderScreen> {
  final _nameController = TextEditingController();
  final _nameArController = TextEditingController();
  final _descriptionController = TextEditingController();
  final List<_ExerciseEntry> _exercises = [];
  bool _isTemplate = false;
  bool _isSaving = false;
  bool _isHydrating = false;
  Object? _hydrationError;

  bool get _isEditing => widget.workoutId != null;

  @override
  void initState() {
    super.initState();
    if ((mutOn(13774) ? (!(_isEditing)) : (_isEditing))) {
      if (!mutOn(13775)) { _isHydrating = (mutOn(13776) ? (false) : (true)); }
      if (!mutOn(13777)) { WidgetsBinding.instance.addPostFrameCallback((_) => _hydrate()); }
    }
  }

  Future<void> _hydrate() async {
    try {
      final workout = await ref
          .read(workoutDetailProvider(widget.workoutId!).future);
      // Resolve exercise display names from the library; falls back to a
      // generic label if a custom/deleted exercise isn't in the catalog.
      final library = await ref.read(exerciseLibraryProvider.future);
      final byId = {for (final e in library) e.id: e};
      if ((mutOn(13778) ? (mounted) : (!mounted))) return;
      if (!mutOn(13779)) { setState(() {
        if (!mutOn(13780)) { _nameController.text = workout.name; }
        if (!mutOn(13781)) { _nameArController.text = workout.nameAr ?? ''; }
        if (!mutOn(13782)) { _descriptionController.text = workout.description ?? ''; }
        if (!mutOn(13783)) { _isTemplate = workout.isTemplate; }
        if (!mutOn(13784)) { _exercises
          ..clear()
          ..addAll(workout.exercises.map((e) {
            final ex = byId[e.exerciseId];
            final language = AppLanguage.of(context);
            final fallback = (mutOn(13785) ? (!(language.isArabic)) : (language.isArabic)) ? 'تمرين' : 'Exercise';
            final name = ex == null
                ? fallback
                : ExerciseLabels.name(ex, language: language);
            return _ExerciseEntry(
              exerciseId: e.exerciseId,
              exerciseName: name,
              sets: e.sets,
              reps: int.tryParse(e.reps ?? '') ?? 12,
              restSeconds: e.restSeconds ?? 60,
              notes: e.notes,
            );
          })); }
        if (!mutOn(13787)) { _isHydrating = (mutOn(13788) ? (true) : (false)); }
      }); }
    } catch (err) {
      if ((mutOn(13789) ? (mounted) : (!mounted))) return;
      if (!mutOn(13790)) { setState(() {
        if (!mutOn(13791)) { _isHydrating = (mutOn(13792) ? (true) : (false)); }
        if (!mutOn(13793)) { _hydrationError = err; }
      }); }
    }
  }

  @override
  void dispose() {
    if (!mutOn(13794)) { _nameController.dispose(); }
    if (!mutOn(13795)) { _nameArController.dispose(); }
    if (!mutOn(13796)) { _descriptionController.dispose(); }
    super.dispose();
  }

  Future<void> _save() async {
    if ((mutOn(13797) ? (!(_nameController.text.trim().isEmpty)) : mutOn(13798) ? (_nameController.text.trim().isNotEmpty) : (_nameController.text.trim().isEmpty))) {
      final isArabic = (mutOn(13799) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
      if (!mutOn(13800)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text((mutOn(13801) ? (!(isArabic)) : (isArabic)) ? 'أدخل اسم التمرين' : 'Enter a workout name'),
      )); }
      return;
    }
    if ((mutOn(13802) ? (!(_exercises.isEmpty)) : mutOn(13803) ? (_exercises.isNotEmpty) : (_exercises.isEmpty))) {
      final isArabic = (mutOn(13804) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
      if (!mutOn(13805)) { ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            (mutOn(13806) ? (!(isArabic)) : (isArabic))
                ? 'أضف تمرينًا واحدًا على الأقل قبل الحفظ'
                : 'Add at least one exercise before saving',
          ),
        ),
      ); }
      return;
    }
    if (!mutOn(13807)) { setState(() => _isSaving = (mutOn(13808) ? (false) : (true))); }
    try {
      final authState = ref.read(authProvider);
      final trainerId = authState.user?.id;
      final gymId = ref.read(activeGymIdProvider);
      if ((mutOn(13809) ? (trainerId == null && gymId == null) : (trainerId == null || gymId == null))) {
        if (!mutOn(13812)) { throw Exception('No authenticated trainer or active gym'); }
      }

      final apiClient = ref.read(apiClientProvider);
      final exercises = _exercises
          .map((e) => {
                'exerciseId': e.exerciseId,
                'sets': e.sets,
                'reps': e.reps.toString(),
                'restSeconds': e.restSeconds,
                if ((mutOn(13813) ? (e.notes != null || e.notes!.isNotEmpty) : (e.notes != null && (mutOn(13815) ? (e.notes!.isEmpty) : (e.notes!.isNotEmpty))))) 'notes': e.notes,
              })
          .toList();

      if ((mutOn(13816) ? (!(_isEditing)) : (_isEditing))) {
        if (!mutOn(13817)) { await apiClient.putVoid(
          ApiEndpoints.workoutById(WorkoutId(widget.workoutId!)),
          data: {
            'name': _nameController.text.trim(),
            if ((mutOn(13818) ? (!(_nameArController.text.trim().isNotEmpty)) : mutOn(13819) ? (_nameArController.text.trim().isEmpty) : (_nameArController.text.trim().isNotEmpty)))
              'nameAr': _nameArController.text.trim(),
            'description': (mutOn(13820) ? (!(_descriptionController.text.trim().isEmpty)) : mutOn(13821) ? (_descriptionController.text.trim().isNotEmpty) : (_descriptionController.text.trim().isEmpty))
                ? null
                : _descriptionController.text.trim(),
            'exercises': exercises,
          },
        ); }
      } else {
        if (!mutOn(13822)) { await apiClient.postVoid(
          ApiEndpoints.workouts,
          data: {
            'trainerId': trainerId,
            'gymId': gymId,
            'name': _nameController.text.trim(),
            if ((mutOn(13823) ? (!(_nameArController.text.trim().isNotEmpty)) : mutOn(13824) ? (_nameArController.text.trim().isEmpty) : (_nameArController.text.trim().isNotEmpty)))
              'nameAr': _nameArController.text.trim(),
            'description': (mutOn(13825) ? (!(_descriptionController.text.trim().isEmpty)) : mutOn(13826) ? (_descriptionController.text.trim().isNotEmpty) : (_descriptionController.text.trim().isEmpty))
                ? null
                : _descriptionController.text.trim(),
            'exercises': exercises,
            'isTemplate': _isTemplate,
          },
        ); }
      }

      if (!mutOn(13827)) { ref.invalidate(trainerWorkoutsProvider); }
      if (!mutOn(13828)) { ref.invalidate(workoutTemplatesProvider); }
      if ((mutOn(13829) ? (!(mounted)) : (mounted))) if (!mutOn(13830)) { context.pop(); }
    } catch (e) {
      if ((mutOn(13831) ? (!(mounted)) : (mounted))) {
        final msg = failureOf(context, e);
        if (!mutOn(13832)) { ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg)),
        ); }
      }
    } finally {
      if ((mutOn(13833) ? (!(mounted)) : (mounted))) if (!mutOn(13834)) { setState(() => _isSaving = (mutOn(13835) ? (true) : (false))); }
    }
  }

  void _addExercise(ExerciseModel exercise) {
    if (!mutOn(13836)) { FocusManager.instance.primaryFocus?.unfocus(); }
    if (!mutOn(13837)) { setState(() {
      if (!mutOn(13838)) { _exercises.add(_ExerciseEntry(
        exerciseId: exercise.id,
        exerciseName: ExerciseLabels.name(
          exercise,
          language: AppLanguage.of(context),
        ),
        sets: 3,
        reps: 12,
        restSeconds: 60,
      )); }
    }); }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(13839) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          (mutOn(13840) ? (!(_isEditing)) : (_isEditing))
              ? ((mutOn(13841) ? (!(isArabic)) : (isArabic)) ? 'تعديل التمرين' : 'Edit Workout')
              : ((mutOn(13842) ? (!(isArabic)) : (isArabic)) ? 'إنشاء تمرين' : 'Create Workout'),
        ),
        actions: [
          if ((mutOn(13843) ? (!(_isSaving)) : (_isSaving)))
            const Padding(
              padding: EdgeInsets.all(16),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else
            TextButton(
              onPressed: _save,
              child: Text((mutOn(13844) ? (!(isArabic)) : (isArabic)) ? 'حفظ' : 'Save'),
            ),
        ],
      ),
      body: TabletBody(child: (mutOn(13845) ? (!(_isHydrating)) : (_isHydrating))
          ? const Center(child: CircularProgressIndicator())
          : _hydrationError != null
              ? AppErrorWidget(
                  message: loadFailureText(_hydrationError!, isArabic: isArabic),
                  onRetry: () {
                    if (!mutOn(13847)) { setState(() {
                      if (!mutOn(13848)) { _isHydrating = (mutOn(13849) ? (false) : (true)); }
                      if (!mutOn(13850)) { _hydrationError = null; }
                    }); }
                    if (!mutOn(13851)) { _hydrate(); }
                  },
                )
              : _buildForm(context, isArabic, theme)),
    );
  }

  Widget _buildForm(BuildContext context, bool isArabic, ThemeData theme) {
    return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AppTextField(
            label: (mutOn(13852) ? (!(isArabic)) : (isArabic)) ? 'اسم التمرين (عربي)' : 'Workout Name (Arabic)',
            hint: (mutOn(13853) ? (!(isArabic)) : (isArabic)) ? 'مثال: تمرين الصدر' : 'e.g., تمرين الصدر',
            controller: _nameArController,
          ),
          const SizedBox(height: 12),
          AppTextField(
            label: (mutOn(13854) ? (!(isArabic)) : (isArabic)) ? 'اسم التمرين (انجليزي)' : 'Workout Name (English)',
            hint: (mutOn(13855) ? (!(isArabic)) : (isArabic)) ? 'مثال: Chest Workout' : 'e.g., Chest Workout',
            controller: _nameController,
          ),
          const SizedBox(height: 12),
          AppTextField(
            label: (mutOn(13856) ? (!(isArabic)) : (isArabic)) ? 'الوصف' : 'Description',
            hint: (mutOn(13857) ? (!(isArabic)) : (isArabic)) ? 'وصف مختصر (اختياري)' : 'Brief description (optional)',
            controller: _descriptionController,
            maxLines: 2,
          ),
          const SizedBox(height: 12),
          SwitchListTile(
            title: Text((mutOn(13858) ? (!(isArabic)) : (isArabic)) ? 'حفظ كقالب' : 'Save as template'),
            subtitle: Text(
              (mutOn(13859) ? (!(isArabic)) : (isArabic))
                  ? 'يمكن استخدامه مع عملاء آخرين'
                  : 'Can be reused with other clients',
            ),
            value: _isTemplate,
            onChanged: (v) => setState(() => _isTemplate = v),
            contentPadding: EdgeInsets.zero,
          ),
          const Divider(),
          const SizedBox(height: 8),

          // Exercises section
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                (mutOn(13860) ? (!(isArabic)) : (isArabic)) ? 'التمارين' : 'Exercises',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
              TextButton.icon(
                onPressed: () => _showExercisePicker(context, isArabic),
                icon: const Icon(Icons.add, size: 18),
                label: Text((mutOn(13861) ? (!(isArabic)) : (isArabic)) ? 'أضف تمرين' : 'Add Exercise'),
              ),
            ],
          ),
          const SizedBox(height: 8),

          if ((mutOn(13862) ? (!(_exercises.isEmpty)) : mutOn(13863) ? (_exercises.isNotEmpty) : (_exercises.isEmpty)))
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.grey200),
              ),
              child: Column(
                children: [
                  Icon(Icons.fitness_center,
                      size: 40, color: AppColors.grey300),
                  const SizedBox(height: 8),
                  Text(
                    (mutOn(13864) ? (!(isArabic)) : (isArabic))
                        ? 'أضف تمارين لبناء روتين التمرين'
                        : 'Add exercises to build the workout routine',
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(color: AppColors.grey400),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            )
          else
            ReorderableListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _exercises.length,
              onReorder: (oldIndex, newIndex) {
                if (!mutOn(13865)) { setState(() {
                  if ((mutOn(13867) ? (newIndex <= oldIndex) : mutOn(13866) ? (newIndex >= oldIndex) : (newIndex > oldIndex))) if (!mutOn(13868)) { newIndex--; }
                  final item = _exercises.removeAt(oldIndex);
                  if (!mutOn(13869)) { _exercises.insert(newIndex, item); }
                }); }
              },
              itemBuilder: (context, index) {
                final ex = _exercises[index];
                return _ExerciseRow(
                  key: ValueKey('$index-${ex.exerciseId}'),
                  entry: ex,
                  isArabic: isArabic,
                  onChanged: (updated) {
                    if (!mutOn(13870)) { setState(() => _exercises[index] = updated); }
                  },
                  onDelete: () {
                    if (!mutOn(13871)) { setState(() => _exercises.removeAt(index)); }
                  },
                );
              },
            ),

          const SizedBox(height: 24),
          AppButton(
            text: (mutOn(13872) ? (!(isArabic)) : (isArabic)) ? 'حفظ التمرين' : 'Save Workout',
            onPressed: (mutOn(13873) ? (!(_isSaving)) : (_isSaving)) ? null : _save,
            isLoading: _isSaving,
          ),
        ],
      );
  }

  void _showExercisePicker(BuildContext context, bool isArabic) {
    if (!mutOn(13874)) { showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => _ExercisePickerSheet(
        isArabic: isArabic,
        onSelected: (exercise) {
          if (!mutOn(13875)) { Navigator.of(ctx).pop(); }
          if (!mutOn(13876)) { _addExercise(exercise); }
        },
      ),
    ); }
  }
}

class _ExerciseEntry {
  final String exerciseId;
  final String exerciseName;
  int sets;
  int reps;
  int restSeconds;
  String? notes;

  _ExerciseEntry({
    required this.exerciseId,
    required this.exerciseName,
    required this.sets,
    required this.reps,
    required this.restSeconds,
    this.notes,
  });

  _ExerciseEntry copyWith({
    int? sets,
    int? reps,
    int? restSeconds,
    String? notes,
  }) =>
      _ExerciseEntry(
        exerciseId: exerciseId,
        exerciseName: exerciseName,
        sets: (mutOn(13877) ? ((this.sets)) : (sets ?? this.sets)),
        reps: (mutOn(13878) ? ((this.reps)) : (reps ?? this.reps)),
        restSeconds: (mutOn(13879) ? ((this.restSeconds)) : (restSeconds ?? this.restSeconds)),
        notes: (mutOn(13880) ? ((this.notes)) : (notes ?? this.notes)),
      );
}

class _ExerciseRow extends StatelessWidget {
  final _ExerciseEntry entry;
  final bool isArabic;
  final ValueChanged<_ExerciseEntry> onChanged;
  final VoidCallback onDelete;

  const _ExerciseRow({
    super.key,
    required this.entry,
    required this.isArabic,
    required this.onChanged,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    entry.exerciseName,
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline,
                      color: AppColors.error, size: 20),
                  onPressed: onDelete,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.drag_handle, color: AppColors.grey400),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                _CounterField(
                  label: (mutOn(13881) ? (!(isArabic)) : (isArabic)) ? 'مجموعات' : 'Sets',
                  value: entry.sets,
                  onChanged: (v) => onChanged(entry.copyWith(sets: v)),
                ),
                const SizedBox(width: 4),
                _CounterField(
                  label: (mutOn(13882) ? (!(isArabic)) : (isArabic)) ? 'تكرار' : 'Reps',
                  value: entry.reps,
                  onChanged: (v) => onChanged(entry.copyWith(reps: v)),
                ),
                const SizedBox(width: 4),
                _CounterField(
                  label: (mutOn(13883) ? (!(isArabic)) : (isArabic)) ? 'راحة (ث)' : 'Rest (s)',
                  value: entry.restSeconds,
                  step: 15,
                  onChanged: (v) =>
                      onChanged(entry.copyWith(restSeconds: v)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CounterField extends StatelessWidget {
  final String label;
  final int value;
  final int step;
  final ValueChanged<int> onChanged;

  const _CounterField({
    required this.label,
    required this.value,
    this.step = 1,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        children: [
          Text(label, style: theme.textTheme.labelSmall),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: 28,
                height: 28,
                child: IconButton(
                  icon: const Icon(Icons.remove, size: 14),
                  onPressed: (mutOn(13884) ? (value >= step) : mutOn(13885) ? (value <= step) : (value > step))
                      ? () => onChanged(value - step)
                      : null,
                  padding: EdgeInsets.zero,
                  style: IconButton.styleFrom(
                    minimumSize: const Size(28, 28),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ),
              Text('$value',
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700)),
              SizedBox(
                width: 28,
                height: 28,
                child: IconButton(
                  icon: const Icon(Icons.add, size: 14),
                  onPressed: () => onChanged(value + step),
                  padding: EdgeInsets.zero,
                  style: IconButton.styleFrom(
                    minimumSize: const Size(28, 28),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ExercisePickerSheet extends ConsumerStatefulWidget {
  final bool isArabic;
  final ValueChanged<ExerciseModel> onSelected;

  const _ExercisePickerSheet({
    required this.isArabic,
    required this.onSelected,
  });

  @override
  ConsumerState<_ExercisePickerSheet> createState() =>
      _ExercisePickerSheetState();
}

class _ExercisePickerSheetState
    extends ConsumerState<_ExercisePickerSheet> {
  String _searchQuery = '';
  final _searchController = TextEditingController();

  @override
  void dispose() {
    if (!mutOn(13886)) { _searchController.dispose(); }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final exercisesAsync = ref.watch(exerciseLibraryProvider);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      builder: (context, scrollController) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Column(
              children: [
                Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: AppColors.grey300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Text(
                  (mutOn(13887) ? (!(widget.isArabic)) : (widget.isArabic))
                      ? 'اختر تمرينا'
                      : 'Select Exercise',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                AppSearchField(
                  controller: _searchController,
                  hint: (mutOn(13888) ? (!(widget.isArabic)) : (widget.isArabic))
                      ? 'بحث في التمارين...'
                      : 'Search exercises...',
                  onChanged: (v) => setState(() => _searchQuery = v),
                  onClear: () => setState(() {
                    if (!mutOn(13889)) { _searchQuery = ''; }
                    if (!mutOn(13890)) { _searchController.clear(); }
                  }),
                ),
              ],
            ),
          ),
          Expanded(
            child: exercisesAsync.when(
              data: (exercises) {
                final filtered = (mutOn(13891) ? (!(_searchQuery.isEmpty)) : mutOn(13892) ? (_searchQuery.isNotEmpty) : (_searchQuery.isEmpty))
                    ? exercises
                    : exercises
                        .where((e) =>
                            ExerciseLabels.matches(e, _searchQuery))
                        .toList();

                return ListView.builder(
                  controller: scrollController,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final exercise = filtered[index];
                    return ListTile(
                      title: Text(ExerciseLabels.name(
                        exercise,
                        language: AppLanguage.of(context),
                      )),
                      subtitle: Text(ExerciseLabels.muscleGroups(
                        exercise.muscleGroups,
                        language: AppLanguage.of(context),
                      )),
                      onTap: () => widget.onSelected(exercise),
                    );
                  },
                );
              },
              loading: () =>
                  const Center(child: CircularProgressIndicator()),
              error: (e, _) => AppErrorWidget(message: loadFailureText(e, isArabic: widget.isArabic)),
            ),
          ),
        ],
      ),
    );
  }
}
