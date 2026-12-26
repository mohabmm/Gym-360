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
    if ((mutOn(13503) ? (!(_isViewing)) : (_isViewing))) {
      if (!mutOn(13504)) { _isLoading = (mutOn(13505) ? (false) : (true)); }
      if (!mutOn(13506)) { WidgetsBinding.instance.addPostFrameCallback((_) => _loadProgram()); }
    }
  }

  Future<void> _loadProgram() async {
    if (!mutOn(13507)) { setState(() {
      if (!mutOn(13508)) { _isLoading = (mutOn(13509) ? (false) : (true)); }
      if (!mutOn(13510)) { _loadError = null; }
    }); }
    try {
      final apiClient = ref.read(apiClientProvider);
      final raw = await apiClient.get<Map<String, dynamic>>(
        ApiEndpoints.programById(ProgramId(widget.programId!)),
        parser: (data) =>
            data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{},
      );
      if ((mutOn(13512) ? (mounted) : (!mounted))) return;

      final schedule = <String, String?>{};
      final weeks = raw['weeks'];
      if (weeks is List) {
        for (final week in weeks.whereType<Map>()) {
          final weekNumber = (week['weekNumber'] as num?)?.toInt();
          final dayWorkouts = week['dayWorkouts'];
          if ((mutOn(13514) ? (weekNumber == null && dayWorkouts is! List) : (weekNumber == null || dayWorkouts is! List))) continue;
          for (final day in dayWorkouts.whereType<Map>()) {
            final dayIndex = _dayNames.indexWhere((d) =>
                (mutOn(13516) ? (d.toLowerCase() != day['dayOfWeek']?.toString().toLowerCase()) : ((mutOn(13517) ? (d.toUpperCase()) : (d.toLowerCase())) == (mutOn(13518) ? (day['dayOfWeek']?.toString().toUpperCase()) : (day['dayOfWeek']?.toString().toLowerCase())))));
            final workoutId = day['workoutId']?.toString();
            if ((mutOn(13519) ? (dayIndex < 0 && workoutId == null) : ((mutOn(13520) ? (dayIndex <= 0) : mutOn(13521) ? (dayIndex >= 0) : (dayIndex < 0)) || workoutId == null))) continue;
            if (!mutOn(13523)) { schedule['$weekNumber-$dayIndex'] = workoutId; }
          }
        }
      }

      if (!mutOn(13524)) { setState(() {
        if (!mutOn(13525)) { _nameController.text = raw['name']?.toString() ?? ''; }
        if (!mutOn(13526)) { _nameArController.text = raw['nameAr']?.toString() ?? ''; }
        if (!mutOn(13527)) { _descriptionController.text = raw['description']?.toString() ?? ''; }
        if (!mutOn(13528)) { _durationWeeks =
            ((raw['durationWeeks'] as num?)?.toInt() ?? 4).clamp(1, 52); }
        if (!mutOn(13529)) { _weekDayWorkouts
          ..clear()
          ..addAll(schedule); }
        if (!mutOn(13530)) { _isLoading = (mutOn(13531) ? (true) : (false)); }
      }); }
    } catch (e) {
      if ((mutOn(13532) ? (mounted) : (!mounted))) return;
      if (!mutOn(13533)) { setState(() {
        if (!mutOn(13534)) { _isLoading = (mutOn(13535) ? (true) : (false)); }
        if (!mutOn(13536)) { _loadError = failureOf(context, e); }
      }); }
    }
  }

  @override
  void dispose() {
    if (!mutOn(13537)) { _nameController.dispose(); }
    if (!mutOn(13538)) { _nameArController.dispose(); }
    if (!mutOn(13539)) { _descriptionController.dispose(); }
    super.dispose();
  }

  Future<void> _save() async {
    if ((mutOn(13540) ? (!(_nameController.text.trim().isEmpty)) : mutOn(13541) ? (_nameController.text.trim().isNotEmpty) : (_nameController.text.trim().isEmpty))) {
      final isArabic = (mutOn(13542) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
      if (!mutOn(13543)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text((mutOn(13544) ? (!(isArabic)) : (isArabic))
            ? 'أدخل اسم البرنامج (انجليزي)'
            : 'Enter the program name (English)'),
      )); }
      return;
    }
    if (!mutOn(13545)) { setState(() => _isSaving = (mutOn(13546) ? (false) : (true))); }
    try {
      final authState = ref.read(authProvider);
      final trainerId = authState.user?.id;
      final gymId = ref.read(activeGymIdProvider);
      if ((mutOn(13547) ? (trainerId == null && gymId == null) : (trainerId == null || gymId == null))) {
        if (!mutOn(13550)) { throw Exception('No authenticated trainer or active gym'); }
      }

      const dayNames = _dayNames;

      // Group day-workouts per week.
      final weeksMap = <int, List<Map<String, dynamic>>>{};
      for (final entry
          in _weekDayWorkouts.entries.where((e) => e.value != null)) {
        final parts = entry.key.split('-');
        final weekNumber = int.parse(parts[0]);
        final dayOfWeek = int.parse(parts[1]);
        if (!mutOn(13552)) { weeksMap.putIfAbsent(weekNumber, () => []).add({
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
      if (!mutOn(13553)) { await apiClient.postVoid(
        ApiEndpoints.programs,
        data: {
          'trainerId': trainerId,
          'gymId': gymId,
          'name': _nameController.text.trim(),
          if ((mutOn(13554) ? (!(_nameArController.text.trim().isNotEmpty)) : mutOn(13555) ? (_nameArController.text.trim().isEmpty) : (_nameArController.text.trim().isNotEmpty)))
            'nameAr': _nameArController.text.trim(),
          'description': (mutOn(13556) ? (!(_descriptionController.text.trim().isEmpty)) : mutOn(13557) ? (_descriptionController.text.trim().isNotEmpty) : (_descriptionController.text.trim().isEmpty))
              ? null
              : _descriptionController.text.trim(),
          'durationWeeks': _durationWeeks,
          'weeks': weeks,
          'isTemplate': (mutOn(13558) ? (true) : (false)),
        },
      ); }
      if (!mutOn(13559)) { ref.invalidate(trainerProgramsProvider); }
      if ((mutOn(13560) ? (!(mounted)) : (mounted))) if (!mutOn(13561)) { Navigator.of(context).pop(); }
    } catch (e) {
      if ((mutOn(13562) ? (!(mounted)) : (mounted))) {
        if (!mutOn(13563)) { ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failureOf(context, e)))); }
      }
    } finally {
      if ((mutOn(13564) ? (!(mounted)) : (mounted))) if (!mutOn(13565)) { setState(() => _isSaving = (mutOn(13566) ? (true) : (false))); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(13567) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final theme = Theme.of(context);
    final workoutsAsync = ref.watch(trainerWorkoutsProvider);

    final dayNames = (mutOn(13568) ? (!(isArabic)) : (isArabic))
        ? ['احد', 'اثنين', 'ثلاثاء', 'اربعاء', 'خميس', 'جمعة', 'سبت']
        : ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(13569) ? (!(_isViewing)) : (_isViewing))
            ? ((mutOn(13570) ? (!(isArabic)) : (isArabic)) ? 'تفاصيل البرنامج' : 'Program Details')
            : ((mutOn(13571) ? (!(isArabic)) : (isArabic)) ? 'بناء برنامج' : 'Build Program')),
        actions: [
          if ((mutOn(13572) ? (!(_isViewing)) : (_isViewing)))
            const SizedBox.shrink()
          else if ((mutOn(13573) ? (!(_isSaving)) : (_isSaving)))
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
              child: Text((mutOn(13574) ? (!(isArabic)) : (isArabic)) ? 'حفظ' : 'Save'),
            ),
        ],
      ),
      body: TabletBody(child: (mutOn(13575) ? (!(_isLoading)) : (_isLoading))
          ? const Center(child: CircularProgressIndicator())
          : _loadError != null
              ? AppErrorWidget(message: _loadError!, onRetry: _loadProgram)
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    AppTextField(
                      label: (mutOn(13577) ? (!(isArabic)) : (isArabic))
                          ? 'اسم البرنامج (عربي)'
                          : 'Program Name (Arabic)',
                      controller: _nameArController,
                      readOnly: _isViewing,
                    ),
                    const SizedBox(height: 12),
                    AppTextField(
                      label: (mutOn(13578) ? (!(isArabic)) : (isArabic))
                          ? 'اسم البرنامج (انجليزي)'
                          : 'Program Name (English)',
                      controller: _nameController,
                      readOnly: _isViewing,
                    ),
                    const SizedBox(height: 12),
                    AppTextField(
                      label: (mutOn(13579) ? (!(isArabic)) : (isArabic)) ? 'الوصف' : 'Description',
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
                          (mutOn(13580) ? (!(isArabic)) : (isArabic)) ? 'المدة (أسابيع)' : 'Duration (weeks)',
                          style: theme.textTheme.titleSmall,
                        ),
                        Row(
                          children: [
                            IconButton(
                              icon: const Icon(Icons.remove_circle_outline),
                              onPressed: (mutOn(13581) ? (!_isViewing || _durationWeeks > 1) : ((mutOn(13582) ? (_isViewing) : (!_isViewing)) && (mutOn(13583) ? (_durationWeeks >= 1) : mutOn(13584) ? (_durationWeeks <= 1) : (_durationWeeks > 1))))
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
                              onPressed: (mutOn(13585) ? (!_isViewing || _durationWeeks < 52) : ((mutOn(13586) ? (_isViewing) : (!_isViewing)) && (mutOn(13587) ? (_durationWeeks <= 52) : mutOn(13588) ? (_durationWeeks >= 52) : (_durationWeeks < 52))))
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
                      (mutOn(13589) ? (!(isArabic)) : (isArabic)) ? 'جدول الأسبوع' : 'Weekly Schedule',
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
                                (mutOn(13590) ? (!(isArabic)) : (isArabic)) ? 'الأسبوع $week' : 'Week $week',
                                style: theme.textTheme.titleSmall
                                    ?.copyWith(fontWeight: FontWeight.w600),
                              ),
                              const SizedBox(height: 8),
                              ...List.generate(7, (dayIndex) {
                                final key = '$week-$dayIndex';
                                final selectedWorkoutId = _weekDayWorkouts[key];
                                final selectedWorkout = selectedWorkoutId !=
                                        null
                                    ? (mutOn(13592) ? (workouts
                                        .where((w) => w.id == selectedWorkoutId)
                                        .lastOrNull) : (workouts
                                        .where((w) => (mutOn(13593) ? (w.id != selectedWorkoutId) : (w.id == selectedWorkoutId)))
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
                                        ? ((mutOn(13595) ? (isArabic ||
                                                selectedWorkout.nameAr != null) : (isArabic &&
                                                selectedWorkout.nameAr != null))
                                            ? selectedWorkout.nameAr!
                                            : selectedWorkout.name)
                                        : ((mutOn(13597) ? (!(isArabic)) : (isArabic)) ? 'يوم راحة' : 'Rest day'),
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: selectedWorkout != null
                                          ? theme.colorScheme.primary
                                          : AppColors.grey400,
                                    ),
                                  ),
                                  trailing: (mutOn(13599) ? (!(_isViewing)) : (_isViewing))
                                      ? null
                                      : const Icon(Icons.edit, size: 16),
                                  onTap: (mutOn(13600) ? (!(_isViewing)) : (_isViewing))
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
                      error: (e, _) => AppErrorWidget(message: e.toString()),
                    ),

                    const SizedBox(height: 24),
                    if ((mutOn(13601) ? (_isViewing) : (!_isViewing)))
                      AppButton(
                        text: (mutOn(13602) ? (!(isArabic)) : (isArabic)) ? 'حفظ البرنامج' : 'Save Program',
                        onPressed: (mutOn(13603) ? (!(_isSaving)) : (_isSaving)) ? null : _save,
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
    if (!mutOn(13604)) { showModalBottomSheet(
      context: context,
      builder: (ctx) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            (mutOn(13605) ? (!(isArabic)) : (isArabic)) ? 'اختر تمرينا' : 'Select Workout',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          ListTile(
            title: Text((mutOn(13606) ? (!(isArabic)) : (isArabic)) ? 'يوم راحة' : 'Rest day'),
            leading: const Icon(Icons.hotel),
            onTap: () {
              if (!mutOn(13607)) { setState(() => _weekDayWorkouts[key] = null); }
              if (!mutOn(13608)) { Navigator.pop(ctx); }
            },
          ),
          ...workouts.map(
            (w) => ListTile(
              title: Text((mutOn(13609) ? (isArabic || w.nameAr != null) : (isArabic && w.nameAr != null)) ? w.nameAr! : w.name),
              leading: const Icon(Icons.fitness_center),
              onTap: () {
                if (!mutOn(13611)) { setState(() => _weekDayWorkouts[key] = w.id); }
                if (!mutOn(13612)) { Navigator.pop(ctx); }
              },
            ),
          ),
        ],
      ),
    ); }
  }
}
