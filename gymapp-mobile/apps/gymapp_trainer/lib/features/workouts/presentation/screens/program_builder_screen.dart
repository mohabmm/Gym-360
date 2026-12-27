import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';
import '../providers/workout_providers.dart';
import '../workout_names.dart';

class ProgramBuilderScreen extends ConsumerStatefulWidget {
  /// When set, the screen opens an existing program read-only. The BE has no
  /// program-update endpoint, so an existing program can be viewed but not
  /// edited — opening the blank builder for it (the old behaviour) made
  /// "Save" silently create a duplicate.
  final String? programId;

  const ProgramBuilderScreen({super.key, this.programId});

  @override
  ConsumerState<ProgramBuilderScreen> createState() =>
      _ProgramBuilderScreenState();
}

class _ProgramBuilderScreenState extends ConsumerState<ProgramBuilderScreen> {
  final _nameController = TextEditingController();
  final _nameArController = TextEditingController();
  final _descriptionController = TextEditingController();
  int _durationWeeks = 4;
  bool _isSaving = false;
  final Map<String, String?> _weekDayWorkouts = {};
  bool _isLoading = false;
  String? _loadError;

  bool get _isViewing => widget.programId != null;

  static const _dayNames = [
    'Sunday',
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
  ];

  /// The days as the gym's week runs: Saturday first.
  static const _week = [6, 0, 1, 2, 3, 4, 5];

  @override
  void initState() {
    super.initState();
    if ((mutOn(14011) ? (!(_isViewing)) : (_isViewing))) {
      if (!mutOn(14012)) { _isLoading = (mutOn(14013) ? (false) : (true)); }
      if (!mutOn(14014)) { WidgetsBinding.instance.addPostFrameCallback((_) => _loadProgram()); }
    }
  }

  Future<void> _loadProgram() async {
    if (!mutOn(14015)) { setState(() {
      if (!mutOn(14016)) { _isLoading = (mutOn(14017) ? (false) : (true)); }
      if (!mutOn(14018)) { _loadError = null; }
    }); }
    try {
      final apiClient = ref.read(apiClientProvider);
      final raw = await apiClient.get<Map<String, dynamic>>(
        ApiEndpoints.programById(ProgramId(widget.programId!)),
        parser: (data) =>
            data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{},
      );
      if ((mutOn(14020) ? (mounted) : (!mounted))) return;

      final schedule = <String, String?>{};
      final weeks = raw['weeks'];
      if (weeks is List) {
        for (final week in weeks.whereType<Map>()) {
          final weekNumber = (week['weekNumber'] as num?)?.toInt();
          final dayWorkouts = week['dayWorkouts'];
          if ((mutOn(14022) ? (weekNumber == null && dayWorkouts is! List) : (weekNumber == null || dayWorkouts is! List))) continue;
          for (final day in dayWorkouts.whereType<Map>()) {
            final dayIndex = _dayNames.indexWhere((d) =>
                (mutOn(14024) ? (d.toLowerCase() != day['dayOfWeek']?.toString().toLowerCase()) : ((mutOn(14025) ? (d.toUpperCase()) : (d.toLowerCase())) == (mutOn(14026) ? (day['dayOfWeek']?.toString().toUpperCase()) : (day['dayOfWeek']?.toString().toLowerCase())))));
            final workoutId = day['workoutId']?.toString();
            if ((mutOn(14027) ? (dayIndex < 0 && workoutId == null) : ((mutOn(14028) ? (dayIndex <= 0) : mutOn(14029) ? (dayIndex >= 0) : (dayIndex < 0)) || workoutId == null))) continue;
            if (!mutOn(14031)) { schedule['$weekNumber-$dayIndex'] = workoutId; }
          }
        }
      }

      if (!mutOn(14032)) { setState(() {
        if (!mutOn(14033)) { _nameController.text = raw['name']?.toString() ?? ''; }
        if (!mutOn(14034)) { _nameArController.text = raw['nameAr']?.toString() ?? ''; }
        if (!mutOn(14035)) { _descriptionController.text = raw['description']?.toString() ?? ''; }
        if (!mutOn(14036)) { _durationWeeks =
            ((raw['durationWeeks'] as num?)?.toInt() ?? 4).clamp(1, 52); }
        if (!mutOn(14037)) { _weekDayWorkouts
          ..clear()
          ..addAll(schedule); }
        if (!mutOn(14038)) { _isLoading = (mutOn(14039) ? (true) : (false)); }
      }); }
    } catch (e) {
      if ((mutOn(14040) ? (mounted) : (!mounted))) return;
      if (!mutOn(14041)) { setState(() {
        if (!mutOn(14042)) { _isLoading = (mutOn(14043) ? (true) : (false)); }
        if (!mutOn(14044)) { _loadError = failureOf(context, e); }
      }); }
    }
  }

  @override
  void dispose() {
    if (!mutOn(14045)) { _nameController.dispose(); }
    if (!mutOn(14046)) { _nameArController.dispose(); }
    if (!mutOn(14047)) { _descriptionController.dispose(); }
    super.dispose();
  }

  Future<void> _save() async {
    // A second tap before the button is redrawn as busy must not make a second program.
    if ((mutOn(14048) ? (!(_isSaving)) : (_isSaving))) return;
    final name = nameToSend(_nameController.text, _nameArController.text);
    if ((mutOn(14049) ? (!(name.isEmpty)) : mutOn(14050) ? (name.isNotEmpty) : (name.isEmpty))) {
      final isArabic = (mutOn(14051) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
      if (!mutOn(14052)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text((mutOn(14053) ? (!(isArabic)) : (isArabic))
            ? 'أدخل اسم البرنامج'
            : 'Enter the program name'),
      )); }
      return;
    }
    if (!mutOn(14054)) { setState(() => _isSaving = (mutOn(14055) ? (false) : (true))); }
    try {
      final authState = ref.read(authProvider);
      final trainerId = authState.user?.id;
      final gymId = ref.read(activeGymIdProvider);
      if ((mutOn(14056) ? (trainerId == null && gymId == null) : (trainerId == null || gymId == null))) {
        if (!mutOn(14059)) { throw Exception('No authenticated trainer or active gym'); }
      }

      const dayNames = _dayNames;

      // Group day-workouts per week.
      final weeksMap = <int, List<Map<String, dynamic>>>{};
      for (final entry
          in _weekDayWorkouts.entries.where((e) => e.value != null)) {
        final parts = entry.key.split('-');
        final weekNumber = int.parse(parts[0]);
        final dayOfWeek = int.parse(parts[1]);
        if (!mutOn(14061)) { weeksMap.putIfAbsent(weekNumber, () => []).add({
          'dayOfWeek': dayNames[dayOfWeek.clamp(0, 6)],
          'workoutId': entry.value,
        }); }
      }

      final weeks = List.generate(_durationWeeks, (i) => i + 1)
          .map((w) => {
                'weekNumber': w,
                'dayWorkouts': weeksMap[w] ?? <Map<String, dynamic>>[],
              })
          .toList();

      final apiClient = ref.read(apiClientProvider);
      if (!mutOn(14062)) { await apiClient.postVoid(
        ApiEndpoints.programs,
        data: {
          'trainerId': trainerId,
          'gymId': gymId,
          'name': name,
          if ((mutOn(14063) ? (!(_nameArController.text.trim().isNotEmpty)) : mutOn(14064) ? (_nameArController.text.trim().isEmpty) : (_nameArController.text.trim().isNotEmpty)))
            'nameAr': _nameArController.text.trim(),
          'description': (mutOn(14065) ? (!(_descriptionController.text.trim().isEmpty)) : mutOn(14066) ? (_descriptionController.text.trim().isNotEmpty) : (_descriptionController.text.trim().isEmpty))
              ? null
              : _descriptionController.text.trim(),
          'durationWeeks': _durationWeeks,
          'weeks': weeks,
          'isTemplate': (mutOn(14067) ? (true) : (false)),
        },
      ); }
      if (!mutOn(14068)) { ref.invalidate(trainerProgramsProvider); }
      if ((mutOn(14069) ? (!(mounted)) : (mounted))) if (!mutOn(14070)) { Navigator.of(context).pop(); }
    } catch (e) {
      if ((mutOn(14071) ? (!(mounted)) : (mounted))) {
        if (!mutOn(14072)) { ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failureOf(context, e)))); }
      }
    } finally {
      if ((mutOn(14073) ? (!(mounted)) : (mounted))) if (!mutOn(14074)) { setState(() => _isSaving = (mutOn(14075) ? (true) : (false))); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(14076) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final theme = Theme.of(context);
    final workoutsAsync = ref.watch(trainerWorkoutsProvider);

    final dayNames = (mutOn(14077) ? (!(isArabic)) : (isArabic))
        ? ['احد', 'اثنين', 'ثلاثاء', 'اربعاء', 'خميس', 'جمعة', 'سبت']
        : ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(14078) ? (!(_isViewing)) : (_isViewing))
            ? ((mutOn(14079) ? (!(isArabic)) : (isArabic)) ? 'تفاصيل البرنامج' : 'Program Details')
            : ((mutOn(14080) ? (!(isArabic)) : (isArabic)) ? 'بناء برنامج' : 'Build Program')),
        actions: [
          if ((mutOn(14081) ? (!(_isViewing)) : (_isViewing)))
            const SizedBox.shrink()
          else if ((mutOn(14082) ? (!(_isSaving)) : (_isSaving)))
            const Padding(
              padding: EdgeInsets.all(16),
              child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else
            TextButton(
              onPressed: _save,
              child: Text((mutOn(14083) ? (!(isArabic)) : (isArabic)) ? 'حفظ' : 'Save'),
            ),
        ],
      ),
      body: TabletBody(child: (mutOn(14084) ? (!(_isLoading)) : (_isLoading))
          ? const Center(child: CircularProgressIndicator())
          : _loadError != null
              ? AppErrorWidget(message: _loadError!, onRetry: _loadProgram)
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    AppTextField(
                      label: (mutOn(14086) ? (!(isArabic)) : (isArabic))
                          ? 'اسم البرنامج (عربي)'
                          : 'Program Name (Arabic)',
                      controller: _nameArController,
                      readOnly: _isViewing,
                    ),
                    const SizedBox(height: 12),
                    AppTextField(
                      label: (mutOn(14087) ? (!(isArabic)) : (isArabic))
                          ? 'اسم البرنامج (انجليزي)'
                          : 'Program Name (English)',
                      controller: _nameController,
                      readOnly: _isViewing,
                    ),
                    const SizedBox(height: 12),
                    AppTextField(
                      label: (mutOn(14088) ? (!(isArabic)) : (isArabic)) ? 'الوصف' : 'Description',
                      controller: _descriptionController,
                      readOnly: _isViewing,
                      maxLines: 2,
                    ),
                    const SizedBox(height: 16),

                    // Duration weeks
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          (mutOn(14089) ? (!(isArabic)) : (isArabic)) ? 'المدة (أسابيع)' : 'Duration (weeks)',
                          style: theme.textTheme.titleSmall,
                        ),
                        Row(
                          children: [
                            IconButton(
                              icon: const Icon(Icons.remove_circle_outline),
                              onPressed: (mutOn(14090) ? (!_isViewing || _durationWeeks > 1) : ((mutOn(14091) ? (_isViewing) : (!_isViewing)) && (mutOn(14092) ? (_durationWeeks >= 1) : mutOn(14093) ? (_durationWeeks <= 1) : (_durationWeeks > 1))))
                                  ? () => setState(() => _durationWeeks--)
                                  : null,
                            ),
                            Text(
                              '$_durationWeeks',
                              style: theme.textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            IconButton(
                              icon: const Icon(Icons.add_circle_outline),
                              onPressed: (mutOn(14094) ? (!_isViewing || _durationWeeks < 52) : ((mutOn(14095) ? (_isViewing) : (!_isViewing)) && (mutOn(14096) ? (_durationWeeks <= 52) : mutOn(14097) ? (_durationWeeks >= 52) : (_durationWeeks < 52))))
                                  ? () => setState(() => _durationWeeks++)
                                  : null,
                            ),
                          ],
                        ),
                      ],
                    ),
                    const Divider(),
                    const SizedBox(height: 8),

                    // Weekly schedule grid
                    Text(
                      (mutOn(14098) ? (!(isArabic)) : (isArabic)) ? 'جدول الأسبوع' : 'Weekly Schedule',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    workoutsAsync.when(
                      data: (workouts) => Column(
                        children: List.generate(_durationWeeks, (weekIndex) {
                          final week = weekIndex + 1;
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                (mutOn(14099) ? (!(isArabic)) : (isArabic)) ? 'الأسبوع $week' : 'Week $week',
                                style: theme.textTheme.titleSmall
                                    ?.copyWith(fontWeight: FontWeight.w600),
                              ),
                              const SizedBox(height: 8),
                              ..._week.map((dayIndex) {
                                final key = '$week-$dayIndex';
                                final selectedWorkoutId = _weekDayWorkouts[key];
                                final selectedWorkout = selectedWorkoutId !=
                                        null
                                    ? (mutOn(14101) ? (workouts
                                        .where((w) => w.id == selectedWorkoutId)
                                        .lastOrNull) : (workouts
                                        .where((w) => (mutOn(14102) ? (w.id != selectedWorkoutId) : (w.id == selectedWorkoutId)))
                                        .firstOrNull))
                                    : null;

                                return ListTile(
                                  dense: true,
                                  leading: Text(
                                    dayNames[dayIndex],
                                    style: theme.textTheme.labelMedium,
                                  ),
                                  title: Text(
                                    // One deleted since is still a day of training.
                                    selectedWorkoutId == null
                                        ? ((mutOn(14104) ? (!(isArabic)) : (isArabic)) ? 'يوم راحة' : 'Rest day')
                                        : selectedWorkout?.shownName(isArabic: isArabic) ??
                                            ((mutOn(14105) ? (!(isArabic)) : (isArabic)) ? 'تمرين' : 'Workout'),
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: selectedWorkout != null
                                          ? theme.colorScheme.primary
                                          : AppColors.grey400,
                                    ),
                                  ),
                                  trailing: (mutOn(14107) ? (!(_isViewing)) : (_isViewing))
                                      ? null
                                      : const Icon(Icons.edit, size: 16),
                                  onTap: (mutOn(14108) ? (!(_isViewing)) : (_isViewing))
                                      ? null
                                      : () => _pickWorkout(
                                          context, key, workouts, isArabic),
                                );
                              }),
                              const Divider(),
                            ],
                          );
                        }),
                      ),
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (e, _) => AppErrorWidget(
                        message: loadFailureText(e, isArabic: isArabic),
                        onRetry: () => ref.invalidate(trainerWorkoutsProvider),
                      ),
                    ),

                    const SizedBox(height: 24),
                    if ((mutOn(14109) ? (_isViewing) : (!_isViewing)))
                      AppButton(
                        text: (mutOn(14110) ? (!(isArabic)) : (isArabic)) ? 'حفظ البرنامج' : 'Save Program',
                        onPressed: (mutOn(14111) ? (!(_isSaving)) : (_isSaving)) ? null : _save,
                        isLoading: _isSaving,
                      ),
                  ],
                )),
    );
  }

  void _pickWorkout(
    BuildContext context,
    String key,
    List<WorkoutModel> workouts,
    bool isArabic,
  ) {
    if (!mutOn(14112)) { showModalBottomSheet(
      context: context,
      builder: (ctx) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            (mutOn(14113) ? (!(isArabic)) : (isArabic)) ? 'اختر تمرينا' : 'Select Workout',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          ListTile(
            title: Text((mutOn(14114) ? (!(isArabic)) : (isArabic)) ? 'يوم راحة' : 'Rest day'),
            leading: const Icon(Icons.hotel),
            onTap: () {
              if (!mutOn(14115)) { setState(() => _weekDayWorkouts[key] = null); }
              if (!mutOn(14116)) { Navigator.pop(ctx); }
            },
          ),
          ...workouts.map(
            (w) => ListTile(
              title: Text(w.shownName(isArabic: isArabic)),
              leading: const Icon(Icons.fitness_center),
              onTap: () {
                if (!mutOn(14117)) { setState(() => _weekDayWorkouts[key] = w.id); }
                if (!mutOn(14118)) { Navigator.pop(ctx); }
              },
            ),
          ),
        ],
      ),
    ); }
  }
}
