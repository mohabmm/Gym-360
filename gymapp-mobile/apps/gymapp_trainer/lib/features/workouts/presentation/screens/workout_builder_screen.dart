import 'package:gymapp_core/mut_switch.dart'; import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';
import '../../../../core/unsaved_guard.dart';
import '../providers/workout_providers.dart';
import '../workout_names.dart';

class WorkoutBuilderScreen extends ConsumerStatefulWidget {
  final String? workoutId;

  /// A new one starts as a template: the coach pressed «قالب جديد».
  final bool asTemplate;

  const WorkoutBuilderScreen({super.key, this.workoutId, this.asTemplate = false});

  @override
  ConsumerState<WorkoutBuilderScreen> createState() =>
      _WorkoutBuilderScreenState();
}

class _WorkoutBuilderScreenState extends ConsumerState<WorkoutBuilderScreen> {
  final _nameController = TextEditingController();
  final _nameArController = TextEditingController();
  final _descriptionController = TextEditingController();
  final List<_ExerciseEntry> _exercises = [];
  late bool _isTemplate = widget.asTemplate;
  bool _isSaving = false;
  bool _isHydrating = false;
  Object? _hydrationError;

  bool get _isEditing => widget.workoutId != null;

  /// What is on the screen, and what was there when it opened: any difference is not saved yet.
  String get _written => jsonEncode([
        _nameController.text,
        _nameArController.text,
        _descriptionController.text,
        [for (final e in _exercises) e.toJson()],
      ]);
  late String _opened;

  @override
  void initState() {
    super.initState();
    if (!mutOn(14158)) { _opened = _written; }
    if ((mutOn(14159) ? (!(_isEditing)) : (_isEditing))) {
      if (!mutOn(14160)) { _isHydrating = (mutOn(14161) ? (false) : (true)); }
      if (!mutOn(14162)) { WidgetsBinding.instance.addPostFrameCallback((_) => _hydrate()); }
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
      if ((mutOn(14163) ? (mounted) : (!mounted))) return;
      if (!mutOn(14164)) { setState(() {
        if (!mutOn(14165)) { _nameController.text = workout.name; }
        if (!mutOn(14166)) { _nameArController.text = workout.nameAr ?? ''; }
        if (!mutOn(14167)) { _descriptionController.text = workout.description ?? ''; }
        if (!mutOn(14168)) { _isTemplate = workout.isTemplate; }
        if (!mutOn(14169)) { _exercises
          ..clear()
          ..addAll(workout.exercises.map((e) {
            final ex = byId[e.exerciseId];
            final language = AppLanguage.of(context);
            final fallback = (mutOn(14170) ? (!(language.isArabic)) : (language.isArabic)) ? 'تمرين' : 'Exercise';
            final name = ex == null
                ? fallback
                : ExerciseLabels.name(ex, language: language);
            return _ExerciseEntry(
              exerciseId: e.exerciseId,
              exerciseName: name,
              sets: e.sets,
              reps: e.reps ?? '12',
              restSeconds: e.restSeconds ?? 60,
              notes: e.notes,
              saved: e,
            );
          })); }
        if (!mutOn(14172)) { _isHydrating = (mutOn(14173) ? (true) : (false)); }
        if (!mutOn(14174)) { _opened = _written; }
      }); }
    } catch (err) {
      if ((mutOn(14175) ? (mounted) : (!mounted))) return;
      if (!mutOn(14176)) { setState(() {
        if (!mutOn(14177)) { _isHydrating = (mutOn(14178) ? (true) : (false)); }
        if (!mutOn(14179)) { _hydrationError = err; }
      }); }
    }
  }

  @override
  void dispose() {
    if (!mutOn(14180)) { _nameController.dispose(); }
    if (!mutOn(14181)) { _nameArController.dispose(); }
    if (!mutOn(14182)) { _descriptionController.dispose(); }
    super.dispose();
  }

  Future<void> _save() async {
    // A second tap before the button is redrawn as busy must not make a second workout.
    if ((mutOn(14183) ? (!(_isSaving)) : (_isSaving))) return;
    final name = nameToSend(_nameController.text, _nameArController.text);
    if ((mutOn(14184) ? (!(name.isEmpty)) : mutOn(14185) ? (name.isNotEmpty) : (name.isEmpty))) {
      final isArabic = (mutOn(14186) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
      if (!mutOn(14187)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text((mutOn(14188) ? (!(isArabic)) : (isArabic)) ? 'أدخل اسم التمرين' : 'Enter a workout name'),
      )); }
      return;
    }
    if ((mutOn(14189) ? (!(_exercises.isEmpty)) : mutOn(14190) ? (_exercises.isNotEmpty) : (_exercises.isEmpty))) {
      final isArabic = (mutOn(14191) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
      if (!mutOn(14192)) { ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            (mutOn(14193) ? (!(isArabic)) : (isArabic))
                ? 'أضف تمرينًا واحدًا على الأقل قبل الحفظ'
                : 'Add at least one exercise before saving',
          ),
        ),
      ); }
      return;
    }
    if (!mutOn(14194)) { setState(() => _isSaving = (mutOn(14195) ? (false) : (true))); }
    try {
      final authState = ref.read(authProvider);
      final trainerId = authState.user?.id;
      final gymId = ref.read(activeGymIdProvider);
      if ((mutOn(14196) ? (trainerId == null && gymId == null) : (trainerId == null || gymId == null))) {
        if (!mutOn(14199)) { throw Exception('No authenticated trainer or active gym'); }
      }

      final apiClient = ref.read(apiClientProvider);
      final exercises = [for (final e in _exercises) e.toJson()];

      if ((mutOn(14200) ? (!(_isEditing)) : (_isEditing))) {
        if (!mutOn(14201)) { await apiClient.putVoid(
          ApiEndpoints.workoutById(WorkoutId(widget.workoutId!)),
          data: {
            'name': name,
            // Empty, not left out: the server keeps the old Arabic name and description when it gets none.
            'nameAr': _nameArController.text.trim(),
            'description': _descriptionController.text.trim(),
            'exercises': exercises,
          },
        ); }
      } else {
        if (!mutOn(14202)) { await apiClient.postVoid(
          ApiEndpoints.workouts,
          data: {
            'trainerId': trainerId,
            'gymId': gymId,
            'name': name,
            if ((mutOn(14203) ? (!(_nameArController.text.trim().isNotEmpty)) : mutOn(14204) ? (_nameArController.text.trim().isEmpty) : (_nameArController.text.trim().isNotEmpty)))
              'nameAr': _nameArController.text.trim(),
            'description': (mutOn(14205) ? (!(_descriptionController.text.trim().isEmpty)) : mutOn(14206) ? (_descriptionController.text.trim().isNotEmpty) : (_descriptionController.text.trim().isEmpty))
                ? null
                : _descriptionController.text.trim(),
            'exercises': exercises,
            'isTemplate': _isTemplate,
          },
        ); }
      }

      if (!mutOn(14207)) { ref.invalidate(trainerWorkoutsProvider); }
      if (!mutOn(14208)) { ref.invalidate(workoutTemplatesProvider); }
      if ((mutOn(14209) ? (!(mounted)) : (mounted))) if (!mutOn(14210)) { context.pop(); }
    } catch (e) {
      if ((mutOn(14211) ? (!(mounted)) : (mounted))) {
        final msg = failureOf(context, e);
        if (!mutOn(14212)) { ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg)),
        ); }
      }
    } finally {
      if ((mutOn(14213) ? (!(mounted)) : (mounted))) if (!mutOn(14214)) { setState(() => _isSaving = (mutOn(14215) ? (true) : (false))); }
    }
  }

  void _addExercise(ExerciseModel exercise) {
    if (!mutOn(14216)) { FocusManager.instance.primaryFocus?.unfocus(); }
    if (!mutOn(14217)) { setState(() {
      if (!mutOn(14218)) { _exercises.add(_ExerciseEntry(
        exerciseId: exercise.id,
        exerciseName: ExerciseLabels.name(
          exercise,
          language: AppLanguage.of(context),
        ),
        sets: 3,
        reps: '12',
        restSeconds: 60,
      )); }
    }); }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(14219) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    return ListenableBuilder(
      listenable: Listenable.merge([_nameController, _nameArController, _descriptionController]),
      builder: (context, page) => UnsavedGuard(
        hasUnsaved: (mutOn(14220) ? (_written == _opened) : (_written != _opened)),
        isArabic: isArabic,
        body: (mutOn(14221) ? (!(isArabic)) : (isArabic)) ? 'اللي كتبته في التمرين هيضيع.' : 'What you wrote in the workout will be lost.',
        child: page!,
      ),
      child: _page(context, isArabic),
    );
  }

  Widget _page(BuildContext context, bool isArabic) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          (mutOn(14222) ? (!(_isEditing)) : (_isEditing))
              ? ((mutOn(14223) ? (!(isArabic)) : (isArabic)) ? 'تعديل التمرين' : 'Edit Workout')
              : ((mutOn(14224) ? (!(isArabic)) : (isArabic)) ? 'إنشاء تمرين' : 'Create Workout'),
        ),
        actions: [
          if ((mutOn(14225) ? (!(_isSaving)) : (_isSaving)))
            const Padding(
              padding: EdgeInsets.all(16),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else if ((mutOn(14226) ? (!_isHydrating || _hydrationError == null) : ((mutOn(14227) ? (_isHydrating) : (!_isHydrating)) && _hydrationError == null)))
            TextButton(
              onPressed: _save,
              child: Text((mutOn(14229) ? (!(isArabic)) : (isArabic)) ? 'حفظ' : 'Save'),
            ),
        ],
      ),
      body: TabletBody(child: (mutOn(14230) ? (!(_isHydrating)) : (_isHydrating))
          ? const Center(child: CircularProgressIndicator())
          : _hydrationError != null
              ? AppErrorWidget(
                  message: loadFailureText(_hydrationError!, isArabic: isArabic),
                  onRetry: () {
                    if (!mutOn(14232)) { setState(() {
                      if (!mutOn(14233)) { _isHydrating = (mutOn(14234) ? (false) : (true)); }
                      if (!mutOn(14235)) { _hydrationError = null; }
                    }); }
                    if (!mutOn(14236)) { _hydrate(); }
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
            label: (mutOn(14237) ? (!(isArabic)) : (isArabic)) ? 'اسم التمرين (عربي)' : 'Workout Name (Arabic)',
            hint: (mutOn(14238) ? (!(isArabic)) : (isArabic)) ? 'مثال: تمرين الصدر' : 'e.g., تمرين الصدر',
            controller: _nameArController,
          ),
          const SizedBox(height: 12),
          AppTextField(
            label: (mutOn(14239) ? (!(isArabic)) : (isArabic)) ? 'اسم التمرين (انجليزي)' : 'Workout Name (English)',
            hint: (mutOn(14240) ? (!(isArabic)) : (isArabic)) ? 'مثال: Chest Workout' : 'e.g., Chest Workout',
            controller: _nameController,
          ),
          const SizedBox(height: 12),
          AppTextField(
            label: (mutOn(14241) ? (!(isArabic)) : (isArabic)) ? 'الوصف' : 'Description',
            hint: (mutOn(14242) ? (!(isArabic)) : (isArabic)) ? 'وصف مختصر (اختياري)' : 'Brief description (optional)',
            controller: _descriptionController,
            maxLines: 2,
          ),
          const SizedBox(height: 12),
          // Only when it is made: the server does not change this afterwards.
          if ((mutOn(14243) ? (_isEditing) : (!_isEditing)))
            SwitchListTile(
              title: Text((mutOn(14244) ? (!(isArabic)) : (isArabic)) ? 'حفظ كقالب' : 'Save as template'),
              subtitle: Text(
                (mutOn(14245) ? (!(isArabic)) : (isArabic))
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
                (mutOn(14246) ? (!(isArabic)) : (isArabic)) ? 'التمارين' : 'Exercises',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
              TextButton.icon(
                onPressed: () => _showExercisePicker(context, isArabic),
                icon: const Icon(Icons.add, size: 18),
                label: Text((mutOn(14247) ? (!(isArabic)) : (isArabic)) ? 'أضف تمرين' : 'Add Exercise'),
              ),
            ],
          ),
          const SizedBox(height: 8),

          if ((mutOn(14248) ? (!(_exercises.isEmpty)) : mutOn(14249) ? (_exercises.isNotEmpty) : (_exercises.isEmpty)))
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
                    (mutOn(14250) ? (!(isArabic)) : (isArabic))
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
                if (!mutOn(14251)) { setState(() {
                  if ((mutOn(14252) ? (newIndex >= oldIndex) : mutOn(14253) ? (newIndex <= oldIndex) : (newIndex > oldIndex))) if (!mutOn(14254)) { newIndex--; }
                  final item = _exercises.removeAt(oldIndex);
                  if (!mutOn(14255)) { _exercises.insert(newIndex, item); }
                }); }
              },
              itemBuilder: (context, index) {
                final ex = _exercises[index];
                return _ExerciseRow(
                  key: ValueKey('$index-${ex.exerciseId}'),
                  entry: ex,
                  isArabic: isArabic,
                  onChanged: (updated) {
                    if (!mutOn(14256)) { setState(() => _exercises[index] = updated); }
                  },
                  onDelete: () {
                    if (!mutOn(14257)) { setState(() => _exercises.removeAt(index)); }
                  },
                );
              },
            ),

          const SizedBox(height: 24),
          AppButton(
            text: (mutOn(14258) ? (!(isArabic)) : (isArabic)) ? 'حفظ التمرين' : 'Save Workout',
            onPressed: (mutOn(14259) ? (!(_isSaving)) : (_isSaving)) ? null : _save,
            isLoading: _isSaving,
          ),
        ],
      );
  }

  void _showExercisePicker(BuildContext context, bool isArabic) {
    if (!mutOn(14260)) { showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => _ExercisePickerSheet(
        isArabic: isArabic,
        onSelected: (exercise) {
          if (!mutOn(14261)) { Navigator.of(ctx).pop(); }
          if (!mutOn(14262)) { _addExercise(exercise); }
        },
      ),
    ); }
  }
}

class _ExerciseEntry {
  final String exerciseId;
  final String exerciseName;
  final int sets;

  /// As the server keeps it: "12", or a range like "8-12".
  final String reps;
  final int restSeconds;
  final String? notes;

  /// The exercise as it was saved. A save replaces the whole list, so what this screen does not
  /// show (weight, time, superset) has to go back with it.
  final WorkoutExerciseModel? saved;

  const _ExerciseEntry({
    required this.exerciseId,
    required this.exerciseName,
    required this.sets,
    required this.reps,
    required this.restSeconds,
    this.notes,
    this.saved,
  });

  /// Where the reps counter goes on from: the lower end of a range.
  int get repsCount => (mutOn(14263) ? ((0)) : (int.tryParse((mutOn(14264) ? (('')) : (RegExp(r'\d+').stringMatch(reps) ?? ''))) ?? (mutOn(14265) ? (1) : (0))));

  _ExerciseEntry copyWith({int? sets, int? reps, int? restSeconds}) => _ExerciseEntry(
        exerciseId: exerciseId,
        exerciseName: exerciseName,
        sets: (mutOn(14266) ? ((this.sets)) : (sets ?? this.sets)),
        reps: (mutOn(14267) ? ((this.reps)) : (reps?.toString() ?? this.reps)),
        restSeconds: (mutOn(14268) ? ((this.restSeconds)) : (restSeconds ?? this.restSeconds)),
        notes: notes,
        saved: saved,
      );

  Map<String, dynamic> toJson() => {
        'exerciseId': exerciseId,
        'sets': sets,
        'reps': reps,
        'restSeconds': restSeconds,
        if ((mutOn(14269) ? (notes != null || notes!.isNotEmpty) : (notes != null && (mutOn(14271) ? (notes!.isEmpty) : (notes!.isNotEmpty))))) 'notes': notes,
        if (saved?.weight != null) 'weight': saved!.weight,
        if (saved?.durationSeconds != null) 'durationSeconds': saved!.durationSeconds,
        if (saved?.supersetGroupId != null) 'supersetGroupId': saved!.supersetGroupId,
      };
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
                  label: (mutOn(14275) ? (!(isArabic)) : (isArabic)) ? 'مجموعات' : 'Sets',
                  value: entry.sets,
                  onChanged: (v) => onChanged(entry.copyWith(sets: v)),
                ),
                const SizedBox(width: 4),
                _CounterField(
                  label: (mutOn(14276) ? (!(isArabic)) : (isArabic)) ? 'تكرار' : 'Reps',
                  value: entry.repsCount,
                  text: entry.reps,
                  onChanged: (v) => onChanged(entry.copyWith(reps: v)),
                ),
                const SizedBox(width: 4),
                _CounterField(
                  label: (mutOn(14277) ? (!(isArabic)) : (isArabic)) ? 'راحة (ث)' : 'Rest (s)',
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

  /// What is shown for [value] when it is not just the number ("8-12").
  final String? text;
  final int step;
  final ValueChanged<int> onChanged;

  const _CounterField({
    required this.label,
    required this.value,
    this.text,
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
                  onPressed: (mutOn(14278) ? (value >= step) : mutOn(14279) ? (value <= step) : (value > step))
                      ? () => onChanged(value - step)
                      : null,
                  padding: EdgeInsets.zero,
                  style: IconButton.styleFrom(
                    minimumSize: const Size(28, 28),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ),
              Text(text ?? '$value',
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
    if (!mutOn(14280)) { _searchController.dispose(); }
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
                  (mutOn(14281) ? (!(widget.isArabic)) : (widget.isArabic))
                      ? 'اختر تمرينا'
                      : 'Select Exercise',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                AppSearchField(
                  controller: _searchController,
                  hint: (mutOn(14282) ? (!(widget.isArabic)) : (widget.isArabic))
                      ? 'بحث في التمارين...'
                      : 'Search exercises...',
                  onChanged: (v) => setState(() => _searchQuery = v),
                  onClear: () => setState(() {
                    if (!mutOn(14283)) { _searchQuery = ''; }
                    if (!mutOn(14284)) { _searchController.clear(); }
                  }),
                ),
              ],
            ),
          ),
          Expanded(
            child: exercisesAsync.when(
              data: (exercises) {
                final filtered = (mutOn(14285) ? (!(_searchQuery.isEmpty)) : mutOn(14286) ? (_searchQuery.isNotEmpty) : (_searchQuery.isEmpty))
                    ? exercises
                    : exercises
                        .where((e) =>
                            ExerciseLabels.matches(e, _searchQuery))
                        .toList();
                if ((mutOn(14287) ? (!(filtered.isEmpty)) : mutOn(14288) ? (filtered.isNotEmpty) : (filtered.isEmpty))) {
                  return EmptyState(
                    icon: Icons.search_off,
                    title: (mutOn(14289) ? (!(widget.isArabic)) : (widget.isArabic)) ? 'لا توجد نتائج' : 'No results',
                  );
                }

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
              error: (e, _) => AppErrorWidget(
                message: loadFailureText(e, isArabic: widget.isArabic),
                onRetry: () => ref.invalidate(exerciseLibraryProvider),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
