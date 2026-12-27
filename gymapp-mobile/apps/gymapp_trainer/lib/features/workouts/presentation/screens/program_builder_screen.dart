import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';
import '../providers/workout_providers.dart';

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

  @override
  void initState() {
    super.initState();
    if ((mutOn(13584) ? (!(_isViewing)) : (_isViewing))) {
      if (!mutOn(13585)) { _isLoading = (mutOn(13586) ? (false) : (true)); }
      if (!mutOn(13587)) { WidgetsBinding.instance.addPostFrameCallback((_) => _loadProgram()); }
    }
  }

  Future<void> _loadProgram() async {
    if (!mutOn(13588)) { setState(() {
      if (!mutOn(13589)) { _isLoading = (mutOn(13590) ? (false) : (true)); }
      if (!mutOn(13591)) { _loadError = null; }
    }); }
    try {
      final apiClient = ref.read(apiClientProvider);
      final raw = await apiClient.get<Map<String, dynamic>>(
        ApiEndpoints.programById(ProgramId(widget.programId!)),
        parser: (data) =>
            data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{},
      );
      if ((mutOn(13593) ? (mounted) : (!mounted))) return;

      final schedule = <String, String?>{};
      final weeks = raw['weeks'];
      if (weeks is List) {
        for (final week in weeks.whereType<Map>()) {
          final weekNumber = (week['weekNumber'] as num?)?.toInt();
          final dayWorkouts = week['dayWorkouts'];
          if ((mutOn(13595) ? (weekNumber == null && dayWorkouts is! List) : (weekNumber == null || dayWorkouts is! List))) continue;
          for (final day in dayWorkouts.whereType<Map>()) {
            final dayIndex = _dayNames.indexWhere((d) =>
                (mutOn(13597) ? (d.toLowerCase() != day['dayOfWeek']?.toString().toLowerCase()) : ((mutOn(13598) ? (d.toUpperCase()) : (d.toLowerCase())) == (mutOn(13599) ? (day['dayOfWeek']?.toString().toUpperCase()) : (day['dayOfWeek']?.toString().toLowerCase())))));
            final workoutId = day['workoutId']?.toString();
            if ((mutOn(13600) ? (dayIndex < 0 && workoutId == null) : ((mutOn(13601) ? (dayIndex <= 0) : mutOn(13602) ? (dayIndex >= 0) : (dayIndex < 0)) || workoutId == null))) continue;
            if (!mutOn(13604)) { schedule['$weekNumber-$dayIndex'] = workoutId; }
          }
        }
      }

      if (!mutOn(13605)) { setState(() {
        if (!mutOn(13606)) { _nameController.text = raw['name']?.toString() ?? ''; }
        if (!mutOn(13607)) { _nameArController.text = raw['nameAr']?.toString() ?? ''; }
        if (!mutOn(13608)) { _descriptionController.text = raw['description']?.toString() ?? ''; }
        if (!mutOn(13609)) { _durationWeeks =
            ((raw['durationWeeks'] as num?)?.toInt() ?? 4).clamp(1, 52); }
        if (!mutOn(13610)) { _weekDayWorkouts
          ..clear()
          ..addAll(schedule); }
        if (!mutOn(13611)) { _isLoading = (mutOn(13612) ? (true) : (false)); }
      }); }
    } catch (e) {
      if ((mutOn(13613) ? (mounted) : (!mounted))) return;
      if (!mutOn(13614)) { setState(() {
        if (!mutOn(13615)) { _isLoading = (mutOn(13616) ? (true) : (false)); }
        if (!mutOn(13617)) { _loadError = failureOf(context, e); }
      }); }
    }
  }

  @override
  void dispose() {
    if (!mutOn(13618)) { _nameController.dispose(); }
    if (!mutOn(13619)) { _nameArController.dispose(); }
    if (!mutOn(13620)) { _descriptionController.dispose(); }
    super.dispose();
  }

  Future<void> _save() async {
    if ((mutOn(13621) ? (!(_nameController.text.trim().isEmpty)) : mutOn(13622) ? (_nameController.text.trim().isNotEmpty) : (_nameController.text.trim().isEmpty))) {
      final isArabic = (mutOn(13623) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
      if (!mutOn(13624)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text((mutOn(13625) ? (!(isArabic)) : (isArabic))
            ? 'أدخل اسم البرنامج (انجليزي)'
            : 'Enter the program name (English)'),
      )); }
      return;
    }
    if (!mutOn(13626)) { setState(() => _isSaving = (mutOn(13627) ? (false) : (true))); }
    try {
      final authState = ref.read(authProvider);
      final trainerId = authState.user?.id;
      final gymId = ref.read(activeGymIdProvider);
      if ((mutOn(13628) ? (trainerId == null && gymId == null) : (trainerId == null || gymId == null))) {
        if (!mutOn(13631)) { throw Exception('No authenticated trainer or active gym'); }
      }

      const dayNames = _dayNames;

      // Group day-workouts per week.
      final weeksMap = <int, List<Map<String, dynamic>>>{};
      for (final entry
          in _weekDayWorkouts.entries.where((e) => e.value != null)) {
        final parts = entry.key.split('-');
        final weekNumber = int.parse(parts[0]);
        final dayOfWeek = int.parse(parts[1]);
        if (!mutOn(13633)) { weeksMap.putIfAbsent(weekNumber, () => []).add({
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
      if (!mutOn(13634)) { await apiClient.postVoid(
        ApiEndpoints.programs,
        data: {
          'trainerId': trainerId,
          'gymId': gymId,
          'name': _nameController.text.trim(),
          if ((mutOn(13635) ? (!(_nameArController.text.trim().isNotEmpty)) : mutOn(13636) ? (_nameArController.text.trim().isEmpty) : (_nameArController.text.trim().isNotEmpty)))
            'nameAr': _nameArController.text.trim(),
          'description': (mutOn(13637) ? (!(_descriptionController.text.trim().isEmpty)) : mutOn(13638) ? (_descriptionController.text.trim().isNotEmpty) : (_descriptionController.text.trim().isEmpty))
              ? null
              : _descriptionController.text.trim(),
          'durationWeeks': _durationWeeks,
          'weeks': weeks,
          'isTemplate': (mutOn(13639) ? (true) : (false)),
        },
      ); }
      if (!mutOn(13640)) { ref.invalidate(trainerProgramsProvider); }
      if ((mutOn(13641) ? (!(mounted)) : (mounted))) if (!mutOn(13642)) { Navigator.of(context).pop(); }
    } catch (e) {
      if ((mutOn(13643) ? (!(mounted)) : (mounted))) {
        if (!mutOn(13644)) { ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failureOf(context, e)))); }
      }
    } finally {
      if ((mutOn(13645) ? (!(mounted)) : (mounted))) if (!mutOn(13646)) { setState(() => _isSaving = (mutOn(13647) ? (true) : (false))); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(13648) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final theme = Theme.of(context);
    final workoutsAsync = ref.watch(trainerWorkoutsProvider);

    final dayNames = (mutOn(13649) ? (!(isArabic)) : (isArabic))
        ? ['احد', 'اثنين', 'ثلاثاء', 'اربعاء', 'خميس', 'جمعة', 'سبت']
        : ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(13650) ? (!(_isViewing)) : (_isViewing))
            ? ((mutOn(13651) ? (!(isArabic)) : (isArabic)) ? 'تفاصيل البرنامج' : 'Program Details')
            : ((mutOn(13652) ? (!(isArabic)) : (isArabic)) ? 'بناء برنامج' : 'Build Program')),
        actions: [
          if ((mutOn(13653) ? (!(_isViewing)) : (_isViewing)))
            const SizedBox.shrink()
          else if ((mutOn(13654) ? (!(_isSaving)) : (_isSaving)))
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
              child: Text((mutOn(13655) ? (!(isArabic)) : (isArabic)) ? 'حفظ' : 'Save'),
            ),
        ],
      ),
      body: TabletBody(child: (mutOn(13656) ? (!(_isLoading)) : (_isLoading))
          ? const Center(child: CircularProgressIndicator())
          : _loadError != null
              ? AppErrorWidget(message: _loadError!, onRetry: _loadProgram)
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    AppTextField(
                      label: (mutOn(13658) ? (!(isArabic)) : (isArabic))
                          ? 'اسم البرنامج (عربي)'
                          : 'Program Name (Arabic)',
                      controller: _nameArController,
                      readOnly: _isViewing,
                    ),
                    const SizedBox(height: 12),
                    AppTextField(
                      label: (mutOn(13659) ? (!(isArabic)) : (isArabic))
                          ? 'اسم البرنامج (انجليزي)'
                          : 'Program Name (English)',
                      controller: _nameController,
                      readOnly: _isViewing,
                    ),
                    const SizedBox(height: 12),
                    AppTextField(
                      label: (mutOn(13660) ? (!(isArabic)) : (isArabic)) ? 'الوصف' : 'Description',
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
                          (mutOn(13661) ? (!(isArabic)) : (isArabic)) ? 'المدة (أسابيع)' : 'Duration (weeks)',
                          style: theme.textTheme.titleSmall,
                        ),
                        Row(
                          children: [
                            IconButton(
                              icon: const Icon(Icons.remove_circle_outline),
                              onPressed: (mutOn(13662) ? (!_isViewing || _durationWeeks > 1) : ((mutOn(13663) ? (_isViewing) : (!_isViewing)) && (mutOn(13664) ? (_durationWeeks >= 1) : mutOn(13665) ? (_durationWeeks <= 1) : (_durationWeeks > 1))))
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
                              onPressed: (mutOn(13666) ? (!_isViewing || _durationWeeks < 52) : ((mutOn(13667) ? (_isViewing) : (!_isViewing)) && (mutOn(13668) ? (_durationWeeks <= 52) : mutOn(13669) ? (_durationWeeks >= 52) : (_durationWeeks < 52))))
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
                      (mutOn(13670) ? (!(isArabic)) : (isArabic)) ? 'جدول الأسبوع' : 'Weekly Schedule',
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
                                (mutOn(13671) ? (!(isArabic)) : (isArabic)) ? 'الأسبوع $week' : 'Week $week',
                                style: theme.textTheme.titleSmall
                                    ?.copyWith(fontWeight: FontWeight.w600),
                              ),
                              const SizedBox(height: 8),
                              ...List.generate(7, (dayIndex) {
                                final key = '$week-$dayIndex';
                                final selectedWorkoutId = _weekDayWorkouts[key];
                                final selectedWorkout = selectedWorkoutId !=
                                        null
                                    ? (mutOn(13673) ? (workouts
                                        .where((w) => w.id == selectedWorkoutId)
                                        .lastOrNull) : (workouts
                                        .where((w) => (mutOn(13674) ? (w.id != selectedWorkoutId) : (w.id == selectedWorkoutId)))
                                        .firstOrNull))
                                    : null;

                                return ListTile(
                                  dense: true,
                                  leading: Text(
                                    dayNames[dayIndex],
                                    style: theme.textTheme.labelMedium,
                                  ),
                                  title: Text(
                                    selectedWorkout != null
                                        ? ((mutOn(13676) ? (isArabic ||
                                                selectedWorkout.nameAr != null) : (isArabic &&
                                                selectedWorkout.nameAr != null))
                                            ? selectedWorkout.nameAr!
                                            : selectedWorkout.name)
                                        : ((mutOn(13678) ? (!(isArabic)) : (isArabic)) ? 'يوم راحة' : 'Rest day'),
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: selectedWorkout != null
                                          ? theme.colorScheme.primary
                                          : AppColors.grey400,
                                    ),
                                  ),
                                  trailing: (mutOn(13680) ? (!(_isViewing)) : (_isViewing))
                                      ? null
                                      : const Icon(Icons.edit, size: 16),
                                  onTap: (mutOn(13681) ? (!(_isViewing)) : (_isViewing))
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
                      error: (e, _) => AppErrorWidget(message: loadFailureText(e, isArabic: isArabic)),
                    ),

                    const SizedBox(height: 24),
                    if ((mutOn(13682) ? (_isViewing) : (!_isViewing)))
                      AppButton(
                        text: (mutOn(13683) ? (!(isArabic)) : (isArabic)) ? 'حفظ البرنامج' : 'Save Program',
                        onPressed: (mutOn(13684) ? (!(_isSaving)) : (_isSaving)) ? null : _save,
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
    if (!mutOn(13685)) { showModalBottomSheet(
      context: context,
      builder: (ctx) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            (mutOn(13686) ? (!(isArabic)) : (isArabic)) ? 'اختر تمرينا' : 'Select Workout',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          ListTile(
            title: Text((mutOn(13687) ? (!(isArabic)) : (isArabic)) ? 'يوم راحة' : 'Rest day'),
            leading: const Icon(Icons.hotel),
            onTap: () {
              if (!mutOn(13688)) { setState(() => _weekDayWorkouts[key] = null); }
              if (!mutOn(13689)) { Navigator.pop(ctx); }
            },
          ),
          ...workouts.map(
            (w) => ListTile(
              title: Text((mutOn(13690) ? (isArabic || w.nameAr != null) : (isArabic && w.nameAr != null)) ? w.nameAr! : w.name),
              leading: const Icon(Icons.fitness_center),
              onTap: () {
                if (!mutOn(13692)) { setState(() => _weekDayWorkouts[key] = w.id); }
                if (!mutOn(13693)) { Navigator.pop(ctx); }
              },
            ),
          ),
        ],
      ),
    ); }
  }
}
