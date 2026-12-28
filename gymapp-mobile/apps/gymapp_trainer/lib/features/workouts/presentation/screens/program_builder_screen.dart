import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';
import '../../../../core/unsaved_guard.dart';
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
    if ((mutOn(14382) ? (!(_isViewing)) : (_isViewing))) {
      if (!mutOn(14383)) { _isLoading = (mutOn(14384) ? (false) : (true)); }
      if (!mutOn(14385)) { WidgetsBinding.instance.addPostFrameCallback((_) => _loadProgram()); }
    }
  }

  Future<void> _loadProgram() async {
    if (!mutOn(14386)) { setState(() {
      if (!mutOn(14387)) { _isLoading = (mutOn(14388) ? (false) : (true)); }
      if (!mutOn(14389)) { _loadError = null; }
    }); }
    try {
      final apiClient = ref.read(apiClientProvider);
      final raw = await apiClient.get<Map<String, dynamic>>(
        ApiEndpoints.programById(ProgramId(widget.programId!)),
        parser: (data) =>
            data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{},
      );
      if ((mutOn(14391) ? (mounted) : (!mounted))) return;

      final schedule = <String, String?>{};
      final weeks = raw['weeks'];
      if (weeks is List) {
        for (final week in weeks.whereType<Map>()) {
          final weekNumber = (week['weekNumber'] as num?)?.toInt();
          final dayWorkouts = week['dayWorkouts'];
          if ((mutOn(14393) ? (weekNumber == null && dayWorkouts is! List) : (weekNumber == null || dayWorkouts is! List))) continue;
          for (final day in dayWorkouts.whereType<Map>()) {
            final dayIndex = _dayNames.indexWhere((d) =>
                (mutOn(14395) ? (d.toLowerCase() != day['dayOfWeek']?.toString().toLowerCase()) : ((mutOn(14396) ? (d.toUpperCase()) : (d.toLowerCase())) == (mutOn(14397) ? (day['dayOfWeek']?.toString().toUpperCase()) : (day['dayOfWeek']?.toString().toLowerCase())))));
            final workoutId = day['workoutId']?.toString();
            if ((mutOn(14398) ? (dayIndex < 0 && workoutId == null) : ((mutOn(14399) ? (dayIndex <= 0) : mutOn(14400) ? (dayIndex >= 0) : (dayIndex < 0)) || workoutId == null))) continue;
            if (!mutOn(14402)) { schedule['$weekNumber-$dayIndex'] = workoutId; }
          }
        }
      }

      if (!mutOn(14403)) { setState(() {
        if (!mutOn(14404)) { _nameController.text = raw['name']?.toString() ?? ''; }
        if (!mutOn(14405)) { _nameArController.text = raw['nameAr']?.toString() ?? ''; }
        if (!mutOn(14406)) { _descriptionController.text = raw['description']?.toString() ?? ''; }
        if (!mutOn(14407)) { _durationWeeks =
            ((raw['durationWeeks'] as num?)?.toInt() ?? 4).clamp(1, 52); }
        if (!mutOn(14408)) { _weekDayWorkouts
          ..clear()
          ..addAll(schedule); }
        if (!mutOn(14409)) { _isLoading = (mutOn(14410) ? (true) : (false)); }
      }); }
    } catch (e) {
      if ((mutOn(14411) ? (mounted) : (!mounted))) return;
      if (!mutOn(14412)) { setState(() {
        if (!mutOn(14413)) { _isLoading = (mutOn(14414) ? (true) : (false)); }
        if (!mutOn(14415)) { _loadError = failureOf(context, e); }
      }); }
    }
  }

  @override
  void dispose() {
    if (!mutOn(14416)) { _nameController.dispose(); }
    if (!mutOn(14417)) { _nameArController.dispose(); }
    if (!mutOn(14418)) { _descriptionController.dispose(); }
    super.dispose();
  }

  Future<void> _save() async {
    // A second tap before the button is redrawn as busy must not make a second program.
    if ((mutOn(14419) ? (!(_isSaving)) : (_isSaving))) return;
    final name = nameToSend(_nameController.text, _nameArController.text);
    if ((mutOn(14421) ? (name.isNotEmpty) : mutOn(14420) ? (!(name.isEmpty)) : (name.isEmpty))) {
      final isArabic = (mutOn(14422) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
      if (!mutOn(14423)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text((mutOn(14424) ? (!(isArabic)) : (isArabic))
            ? 'أدخل اسم البرنامج'
            : 'Enter the program name'),
      )); }
      return;
    }
    if (!mutOn(14425)) { setState(() => _isSaving = (mutOn(14426) ? (false) : (true))); }
    try {
      final authState = ref.read(authProvider);
      final trainerId = authState.user?.id;
      final gymId = ref.read(activeGymIdProvider);
      if ((mutOn(14427) ? (trainerId == null && gymId == null) : (trainerId == null || gymId == null))) {
        if (!mutOn(14430)) { throw Exception('No authenticated trainer or active gym'); }
      }

      const dayNames = _dayNames;

      // Group day-workouts per week.
      final weeksMap = <int, List<Map<String, dynamic>>>{};
      for (final entry
          in _weekDayWorkouts.entries.where((e) => e.value != null)) {
        final parts = entry.key.split('-');
        final weekNumber = int.parse(parts[0]);
        final dayOfWeek = int.parse(parts[1]);
        if (!mutOn(14432)) { weeksMap.putIfAbsent(weekNumber, () => []).add({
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
      if (!mutOn(14433)) { await apiClient.postVoid(
        ApiEndpoints.programs,
        data: {
          'trainerId': trainerId,
          'gymId': gymId,
          'name': name,
          if ((mutOn(14435) ? (_nameArController.text.trim().isEmpty) : mutOn(14434) ? (!(_nameArController.text.trim().isNotEmpty)) : (_nameArController.text.trim().isNotEmpty)))
            'nameAr': _nameArController.text.trim(),
          'description': (mutOn(14436) ? (!(_descriptionController.text.trim().isEmpty)) : mutOn(14437) ? (_descriptionController.text.trim().isNotEmpty) : (_descriptionController.text.trim().isEmpty))
              ? null
              : _descriptionController.text.trim(),
          'durationWeeks': _durationWeeks,
          'weeks': weeks,
          'isTemplate': (mutOn(14438) ? (true) : (false)),
        },
      ); }
      if (!mutOn(14439)) { ref.invalidate(trainerProgramsProvider); }
      if ((mutOn(14440) ? (!(mounted)) : (mounted))) if (!mutOn(14441)) { Navigator.of(context).pop(); }
    } catch (e) {
      if ((mutOn(14442) ? (!(mounted)) : (mounted))) {
        if (!mutOn(14443)) { ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failureOf(context, e)))); }
      }
    } finally {
      if ((mutOn(14444) ? (!(mounted)) : (mounted))) if (!mutOn(14445)) { setState(() => _isSaving = (mutOn(14446) ? (true) : (false))); }
    }
  }

  /// A program not saved yet has a name, or a workout on one of its days.
  bool get _hasUnsaved =>
      (mutOn(14447) ? (!_isViewing ||
      ([_nameController, _nameArController, _descriptionController].any((c) => c.text.trim().isNotEmpty) ||
          _weekDayWorkouts.values.any((id) => id != null))) : ((mutOn(14448) ? (_isViewing) : (!_isViewing)) &&
      ((mutOn(14449) ? ([_nameController, _nameArController, _descriptionController].any((c) => c.text.trim().isNotEmpty) &&
          _weekDayWorkouts.values.any((id) => id != null)) : ((mutOn(14450) ? ([_nameController, _nameArController, _descriptionController].every((c) => c.text.trim().isNotEmpty)) : ([_nameController, _nameArController, _descriptionController].any((c) => (mutOn(14451) ? (c.text.trim().isEmpty) : (c.text.trim().isNotEmpty))))) ||
          (mutOn(14452) ? (_weekDayWorkouts.values.every((id) => id != null)) : (_weekDayWorkouts.values.any((id) => id != null))))))));

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(14454) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    return ListenableBuilder(
      listenable: Listenable.merge([_nameController, _nameArController, _descriptionController]),
      builder: (context, page) => UnsavedGuard(
        hasUnsaved: _hasUnsaved,
        isArabic: isArabic,
        body: (mutOn(14455) ? (!(isArabic)) : (isArabic)) ? 'اللي كتبته في البرنامج هيضيع.' : 'What you wrote in the program will be lost.',
        child: page!,
      ),
      child: _page(context),
    );
  }

  Widget _page(BuildContext context) {
    final isArabic = (mutOn(14456) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final theme = Theme.of(context);
    final workoutsAsync = ref.watch(trainerWorkoutsProvider);

    final dayNames = (mutOn(14457) ? (!(isArabic)) : (isArabic))
        ? ['احد', 'اثنين', 'ثلاثاء', 'اربعاء', 'خميس', 'جمعة', 'سبت']
        : ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(14458) ? (!(_isViewing)) : (_isViewing))
            ? ((mutOn(14459) ? (!(isArabic)) : (isArabic)) ? 'تفاصيل البرنامج' : 'Program Details')
            : ((mutOn(14460) ? (!(isArabic)) : (isArabic)) ? 'بناء برنامج' : 'Build Program')),
        actions: [
          if ((mutOn(14461) ? (!(_isViewing)) : (_isViewing)))
            const SizedBox.shrink()
          else if ((mutOn(14462) ? (!(_isSaving)) : (_isSaving)))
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
              child: Text((mutOn(14463) ? (!(isArabic)) : (isArabic)) ? 'حفظ' : 'Save'),
            ),
        ],
      ),
      body: TabletBody(child: (mutOn(14464) ? (!(_isLoading)) : (_isLoading))
          ? const Center(child: CircularProgressIndicator())
          : _loadError != null
              ? AppErrorWidget(message: _loadError!, onRetry: _loadProgram)
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    AppTextField(
                      label: (mutOn(14466) ? (!(isArabic)) : (isArabic))
                          ? 'اسم البرنامج (عربي)'
                          : 'Program Name (Arabic)',
                      controller: _nameArController,
                      readOnly: _isViewing,
                    ),
                    const SizedBox(height: 12),
                    AppTextField(
                      label: (mutOn(14467) ? (!(isArabic)) : (isArabic))
                          ? 'اسم البرنامج (انجليزي)'
                          : 'Program Name (English)',
                      controller: _nameController,
                      readOnly: _isViewing,
                    ),
                    const SizedBox(height: 12),
                    AppTextField(
                      label: (mutOn(14468) ? (!(isArabic)) : (isArabic)) ? 'الوصف' : 'Description',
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
                          (mutOn(14469) ? (!(isArabic)) : (isArabic)) ? 'المدة (أسابيع)' : 'Duration (weeks)',
                          style: theme.textTheme.titleSmall,
                        ),
                        Row(
                          children: [
                            IconButton(
                              icon: const Icon(Icons.remove_circle_outline),
                              onPressed: (mutOn(14470) ? (!_isViewing || _durationWeeks > 1) : ((mutOn(14471) ? (_isViewing) : (!_isViewing)) && (mutOn(14473) ? (_durationWeeks <= 1) : mutOn(14472) ? (_durationWeeks >= 1) : (_durationWeeks > 1))))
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
                              onPressed: (mutOn(14474) ? (!_isViewing || _durationWeeks < 52) : ((mutOn(14475) ? (_isViewing) : (!_isViewing)) && (mutOn(14476) ? (_durationWeeks <= 52) : mutOn(14477) ? (_durationWeeks >= 52) : (_durationWeeks < 52))))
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
                      (mutOn(14478) ? (!(isArabic)) : (isArabic)) ? 'جدول الأسبوع' : 'Weekly Schedule',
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
                                (mutOn(14479) ? (!(isArabic)) : (isArabic)) ? 'الأسبوع $week' : 'Week $week',
                                style: theme.textTheme.titleSmall
                                    ?.copyWith(fontWeight: FontWeight.w600),
                              ),
                              const SizedBox(height: 8),
                              ..._week.map((dayIndex) {
                                final key = '$week-$dayIndex';
                                final selectedWorkoutId = _weekDayWorkouts[key];
                                final selectedWorkout = selectedWorkoutId !=
                                        null
                                    ? (mutOn(14481) ? (workouts
                                        .where((w) => w.id == selectedWorkoutId)
                                        .lastOrNull) : (workouts
                                        .where((w) => (mutOn(14482) ? (w.id != selectedWorkoutId) : (w.id == selectedWorkoutId)))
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
                                        ? ((mutOn(14484) ? (!(isArabic)) : (isArabic)) ? 'يوم راحة' : 'Rest day')
                                        : selectedWorkout?.shownName(isArabic: isArabic) ??
                                            ((mutOn(14485) ? (!(isArabic)) : (isArabic)) ? 'تمرين' : 'Workout'),
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: selectedWorkout != null
                                          ? theme.colorScheme.primary
                                          : AppColors.grey400,
                                    ),
                                  ),
                                  trailing: (mutOn(14487) ? (!(_isViewing)) : (_isViewing))
                                      ? null
                                      : const Icon(Icons.edit, size: 16),
                                  onTap: (mutOn(14488) ? (!(_isViewing)) : (_isViewing))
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
                    if ((mutOn(14489) ? (_isViewing) : (!_isViewing)))
                      AppButton(
                        text: (mutOn(14490) ? (!(isArabic)) : (isArabic)) ? 'حفظ البرنامج' : 'Save Program',
                        onPressed: (mutOn(14491) ? (!(_isSaving)) : (_isSaving)) ? null : _save,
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
    if (!mutOn(14492)) { showModalBottomSheet(
      context: context,
      builder: (ctx) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            (mutOn(14493) ? (!(isArabic)) : (isArabic)) ? 'اختر تمرينا' : 'Select Workout',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          ListTile(
            title: Text((mutOn(14494) ? (!(isArabic)) : (isArabic)) ? 'يوم راحة' : 'Rest day'),
            leading: const Icon(Icons.hotel),
            onTap: () {
              if (!mutOn(14495)) { setState(() => _weekDayWorkouts[key] = null); }
              if (!mutOn(14496)) { Navigator.pop(ctx); }
            },
          ),
          ...workouts.map(
            (w) => ListTile(
              title: Text(w.shownName(isArabic: isArabic)),
              leading: const Icon(Icons.fitness_center),
              onTap: () {
                if (!mutOn(14497)) { setState(() => _weekDayWorkouts[key] = w.id); }
                if (!mutOn(14498)) { Navigator.pop(ctx); }
              },
            ),
          ),
        ],
      ),
    ); }
  }
}
