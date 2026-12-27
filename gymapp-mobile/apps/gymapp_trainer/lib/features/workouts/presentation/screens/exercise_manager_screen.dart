import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';
import '../providers/workout_providers.dart';
import '../workout_names.dart';

class ExerciseManagerScreen extends ConsumerStatefulWidget {
  const ExerciseManagerScreen({super.key});

  @override
  ConsumerState<ExerciseManagerScreen> createState() =>
      _ExerciseManagerScreenState();
}

class _ExerciseManagerScreenState
    extends ConsumerState<ExerciseManagerScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  String _searchQuery = '';
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (!mutOn(13917)) { _tabController = TabController(length: 2, vsync: this); }
  }

  @override
  void dispose() {
    if (!mutOn(13918)) { _tabController.dispose(); }
    if (!mutOn(13919)) { _searchController.dispose(); }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(13920) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(13921) ? (!(isArabic)) : (isArabic)) ? 'مكتبة التمارين' : 'Exercise Library'),
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(text: (mutOn(13922) ? (!(isArabic)) : (isArabic)) ? 'جميع التمارين' : 'All Exercises'),
            Tab(text: (mutOn(13923) ? (!(isArabic)) : (isArabic)) ? 'تماريني المخصصة' : 'My Custom'),
          ],
        ),
      ),
      body: TabletBody(child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: AppSearchField(
              controller: _searchController,
              hint: (mutOn(13924) ? (!(isArabic)) : (isArabic)) ? 'بحث...' : 'Search...',
              onChanged: (v) => setState(() => _searchQuery = v),
              onClear: () => setState(() {
                if (!mutOn(13925)) { _searchQuery = ''; }
                if (!mutOn(13926)) { _searchController.clear(); }
              }),
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _AllExercisesTab(
                    searchQuery: _searchQuery, isArabic: isArabic),
                _CustomExercisesTab(
                    searchQuery: _searchQuery, isArabic: isArabic),
              ],
            ),
          ),
        ],
      )),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _onCreateExercisePressed(context, isArabic),
        child: const Icon(Icons.add),
        tooltip: (mutOn(13927) ? (!(isArabic)) : (isArabic)) ? 'تمرين مخصص' : 'Custom Exercise',
      ),
    );
  }

  // Custom exercises are plan-gated on the BE (`custom_exercise_library`).
  // Check up front so the trainer is told why instead of filling in the form
  // and having the save rejected with a 403.
  Future<void> _onCreateExercisePressed(
      BuildContext context, bool isArabic) async {
    var enabled = (mutOn(13928) ? (false) : (true));
    try {
      final features = await ref.read(trainerPlanFeaturesProvider.future);
      if (!mutOn(13929)) { enabled = features.isEnabled(_customExerciseFeature); }
    } catch (_) {
      // Unknown plan state: let the BE decide; the form surfaces its answer.
    }
    if ((mutOn(13930) ? (context.mounted) : (!context.mounted))) return;
    if ((mutOn(13931) ? (enabled) : (!enabled))) {
      if (!mutOn(13932)) { ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_featureUnavailableMessage(isArabic))),
      ); }
      return;
    }
    if (!mutOn(13933)) { _showCreateExerciseDialog(context, isArabic); }
  }

  void _showCreateExerciseDialog(BuildContext context, bool isArabic) {
    if (!mutOn(13934)) { showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _CreateExerciseDialog(isArabic: isArabic),
    ); }
  }
}

const _customExerciseFeature = 'custom_exercise_library';

String _featureUnavailableMessage(bool isArabic) => (mutOn(13935) ? (!(isArabic)) : (isArabic))
    ? 'التمارين المخصصة غير متاحة في باقة الصالة الحالية. تواصل مع إدارة الصالة للترقية.'
    : "Custom exercises aren't included in your gym's current plan. Ask the gym to upgrade.";

// Matches backend enum names in src/Modules/Training/.../Enums — these must
// be exact: the API Parse<T> is case-insensitive but the string has to map to
// an enum member. Empty muscleGroups is rejected by CreateExerciseCommandValidator.
const _muscleGroups = <String>[
  'Chest', 'Back', 'Shoulders', 'Biceps', 'Triceps',
  'Legs', 'Glutes', 'Core', 'Cardio', 'FullBody',
];
const _equipmentOptions = <String>[
  'Barbell', 'Dumbbell', 'Machine', 'Cable', 'Bodyweight',
  'Kettlebell', 'Band', 'Other', 'None',
];
const _categoryOptions = <String>[
  'Strength', 'Cardio', 'Flexibility', 'Plyometric',
];

class _CreateExerciseDialog extends ConsumerStatefulWidget {
  final bool isArabic;

  const _CreateExerciseDialog({required this.isArabic});

  @override
  ConsumerState<_CreateExerciseDialog> createState() =>
      _CreateExerciseDialogState();
}

class _CreateExerciseDialogState extends ConsumerState<_CreateExerciseDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _nameArController = TextEditingController();
  final Set<String> _selectedMuscles = {};
  String _equipment = 'None';
  String _category = 'Strength';
  bool _muscleGroupError = false;
  bool _submitting = false;
  String? _submitError;

  @override
  void dispose() {
    if (!mutOn(13936)) { _nameController.dispose(); }
    if (!mutOn(13937)) { _nameArController.dispose(); }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = widget.isArabic;
    final authState = ref.watch(authProvider);
    final trainerId = authState.user?.id;
    final gymId = ref.watch(activeGymIdProvider);
    final missingContext = trainerId == null || gymId == null;

    return SingleChildScrollView(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isArabic ? 'تمرين مخصص جديد' : 'New Custom Exercise',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            if (missingContext)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  isArabic
                      ? 'لا يوجد مدرب مسجل الدخول أو نادي نشط. يرجى تسجيل الدخول واختيار نادي.'
                      : 'No authenticated trainer or active gym. Please sign in and select a gym.',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onErrorContainer,
                  ),
                ),
              ),
            AppTextField(
              label: isArabic ? 'الاسم (عربي)' : 'Name (Arabic)',
              controller: _nameArController,
              maxLength: 200,
            ),
            const SizedBox(height: 8),
            AppTextField(
              label: isArabic ? 'الاسم (انجليزي)' : 'Name (English)',
              controller: _nameController,
              maxLength: 200,
              validator: (v) {
                if (_name.isNotEmpty) return null;
                return isArabic ? 'اكتب اسم التمرين' : 'Enter a name';
              },
            ),
            const SizedBox(height: 12),
            Text(
              isArabic ? 'المجموعات العضلية *' : 'Muscle Groups *',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: _muscleGroups.map((m) {
                final selected = _selectedMuscles.contains(m);
                return FilterChip(
                  label: Text(ExerciseLabels.muscleGroup(m, language: AppLanguage.of(context))),
                  selected: selected,
                  onSelected: (on) => setState(() {
                    if (on) {
                      _selectedMuscles.add(m);
                    } else {
                      _selectedMuscles.remove(m);
                    }
                    _muscleGroupError = _selectedMuscles.isEmpty;
                  }),
                );
              }).toList(),
            ),
            if (_muscleGroupError)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  isArabic
                      ? 'اختر مجموعة عضلية واحدة على الاقل'
                      : 'Select at least one muscle group',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                    fontSize: 12,
                  ),
                ),
              ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _equipment,
              decoration: InputDecoration(
                labelText: isArabic ? 'المعدات' : 'Equipment',
              ),
              items: _equipmentOptions
                  .map((e) => DropdownMenuItem(
                        value: e,
                        child: Text(
                            ExerciseLabels.equipment(e, language: AppLanguage.of(context))),
                      ))
                  .toList(),
              onChanged: (v) => setState(() => _equipment = v ?? 'None'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _category,
              decoration: InputDecoration(
                labelText: isArabic ? 'التصنيف' : 'Category',
              ),
              items: _categoryOptions
                  .map((c) => DropdownMenuItem(
                        value: c,
                        child: Text(
                            ExerciseLabels.category(c, language: AppLanguage.of(context))),
                      ))
                  .toList(),
              onChanged: (v) => setState(() => _category = v ?? 'Strength'),
            ),
            const SizedBox(height: 16),
            // Shown inline: a SnackBar would render on the Scaffold underneath
            // this sheet, i.e. invisible, so a failed save looked like a no-op.
            if (_submitError != null) ...[
              Text(
                _submitError!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
              const SizedBox(height: 12),
            ],
            AppButton(
              text: isArabic ? 'إضافة' : 'Add',
              onPressed: _submitting || missingContext
                  ? null
                  : () => _submit(trainerId, gymId),
              isLoading: _submitting,
            ),
            const SizedBox(height: 8),
            Center(
              child: TextButton(
                onPressed: _submitting ? null : () => Navigator.pop(context),
                child: Text(isArabic ? 'إلغاء' : 'Cancel'),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  String get _name => nameToSend(_nameController.text, _nameArController.text);

  Future<void> _submit(String trainerId, String gymId) async {
    // A second tap before the button is redrawn as busy must not add it twice.
    if (_submitting) return;
    final isArabic = widget.isArabic;
    final isFormValid = _formKey.currentState?.validate() ?? false;
    final hasMuscles = _selectedMuscles.isNotEmpty;
    setState(() => _muscleGroupError = !hasMuscles);
    if (!isFormValid || !hasMuscles) return;

    setState(() {
      _submitting = true;
      _submitError = null;
    });
    try {
      final apiClient = ref.read(apiClientProvider);
      await apiClient.postVoid(
        ApiEndpoints.exercises,
        data: {
          'name': _name,
          if (_nameArController.text.trim().isNotEmpty)
            'nameAr': _nameArController.text.trim(),
          'muscleGroups': _selectedMuscles.toList(),
          'equipment': _equipment,
          'category': _category,
          'scope': 'GymSpecific',
          'gymId': gymId,
          'createdBy': trainerId,
        },
      );
      ref.invalidate(customExercisesProvider);
      ref.invalidate(exerciseLibraryProvider);
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isArabic ? 'تم إضافة التمرين' : 'Exercise added'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      final String reason;
      if (e is FeatureGatedException) {
        reason = _featureUnavailableMessage(isArabic);
      } else {
        final detail = failureOf(context, e);
        reason = isArabic ? 'فشل الحفظ: $detail' : 'Failed to save: $detail';
      }
      setState(() {
        _submitting = false;
        _submitError = reason;
      });
    }
  }
}

class _AllExercisesTab extends ConsumerWidget {
  final String searchQuery;
  final bool isArabic;

  const _AllExercisesTab(
      {required this.searchQuery, required this.isArabic});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final exercisesAsync = ref.watch(exerciseLibraryProvider);

    return exercisesAsync.when(
      data: (exercises) {
        final filtered = searchQuery.isEmpty
            ? exercises
            : exercises
                .where((e) => ExerciseLabels.matches(e, searchQuery))
                .toList();

        if (filtered.isEmpty) {
          return EmptyState(
            icon: Icons.fitness_center,
            title: isArabic ? 'لا توجد نتائج' : 'No results',
          );
        }

        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(exerciseLibraryProvider),
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: filtered.length,
            itemBuilder: (context, index) {
              final exercise = filtered[index];
              return _ExerciseTile(
                  exercise: exercise, isArabic: isArabic);
            },
          ),
        );
      },
      loading: () => ListView.builder(
        itemCount: 8,
        itemBuilder: (_, __) =>
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: ShimmerCard(height: 60),
            ),
      ),
      error: (e, _) => AppErrorWidget(
        message: loadFailureText(e, isArabic: isArabic),
        onRetry: () => ref.invalidate(exerciseLibraryProvider),
      ),
    );
  }
}

class _CustomExercisesTab extends ConsumerWidget {
  final String searchQuery;
  final bool isArabic;

  const _CustomExercisesTab(
      {required this.searchQuery, required this.isArabic});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final exercisesAsync = ref.watch(customExercisesProvider);

    return exercisesAsync.when(
      data: (exercises) {
        final filtered = (mutOn(14000) ? (!(searchQuery.isEmpty)) : mutOn(14001) ? (searchQuery.isNotEmpty) : (searchQuery.isEmpty))
            ? exercises
            : exercises
                .where((e) => ExerciseLabels.matches(e, searchQuery))
                .toList();

        if ((mutOn(14002) ? (filtered.isEmpty || searchQuery.isNotEmpty) : ((mutOn(14003) ? (filtered.isNotEmpty) : (filtered.isEmpty)) && (mutOn(14004) ? (searchQuery.isEmpty) : (searchQuery.isNotEmpty))))) {
          return EmptyState(
            icon: Icons.search_off,
            title: (mutOn(14005) ? (!(isArabic)) : (isArabic)) ? 'لا توجد نتائج' : 'No results',
          );
        }
        if ((mutOn(14006) ? (!(filtered.isEmpty)) : mutOn(14007) ? (filtered.isNotEmpty) : (filtered.isEmpty))) {
          return EmptyState(
            icon: Icons.add_circle_outline,
            title: (mutOn(14008) ? (!(isArabic)) : (isArabic)) ? 'لا توجد تمارين مخصصة' : 'No custom exercises',
            subtitle: (mutOn(14009) ? (!(isArabic)) : (isArabic))
                ? 'اضغط + لانشاء تمرين مخصص'
                : 'Tap + to create a custom exercise',
          );
        }

        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(customExercisesProvider),
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: filtered.length,
            itemBuilder: (context, index) {
              final exercise = filtered[index];
              return _ExerciseTile(
                  exercise: exercise, isArabic: isArabic);
            },
          ),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => AppErrorWidget(
        message: loadFailureText(e, isArabic: isArabic),
        onRetry: () => ref.invalidate(customExercisesProvider),
      ),
    );
  }
}

class _ExerciseTile extends StatelessWidget {
  final ExerciseModel exercise;
  final bool isArabic;

  const _ExerciseTile({required this.exercise, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor:
              Theme.of(context).colorScheme.primary.withOpacity(0.1),
          child: Icon(
            Icons.fitness_center,
            color: Theme.of(context).colorScheme.primary,
            size: 18,
          ),
        ),
        title: Text(ExerciseLabels.name(exercise, language: AppLanguage.of(context))),
        subtitle: Text(ExerciseLabels.muscleGroups(
          exercise.muscleGroups,
          language: AppLanguage.of(context),
        )),
      ),
    );
  }
}
