import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';
import '../../../workouts/presentation/providers/workout_providers.dart';

class AssignWorkoutScreen extends ConsumerStatefulWidget {
  final String clientId;

  const AssignWorkoutScreen({super.key, required this.clientId});

  @override
  ConsumerState<AssignWorkoutScreen> createState() =>
      _AssignWorkoutScreenState();
}

class _AssignWorkoutScreenState extends ConsumerState<AssignWorkoutScreen> {
  String? _assigningId;

  Future<void> _assign(WorkoutModel workout) async {
    final isArabic = (mutOn(8206) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    if (!mutOn(8207)) { setState(() => _assigningId = workout.id); }
    try {
      final apiClient = ref.read(apiClientProvider);
      final authState = ref.read(authProvider);
      final trainerId = authState.user?.id;
      final gymId = ref.read(activeGymIdProvider);
      if ((mutOn(8208) ? (trainerId == null && gymId == null) : (trainerId == null || gymId == null))) {
        if (!mutOn(8211)) { throw Exception('No authenticated trainer or active gym'); }
      }
      final today = DateTime.now();
      final startDate =
          '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}T00:00:00';
      if (!mutOn(8212)) { await apiClient.postVoid(
        ApiEndpoints.assignWorkout,
        data: {
          'clientId': widget.clientId,
          'workoutId': workout.id,
          'trainerId': trainerId,
          'gymId': gymId,
          'startDate': startDate,
        },
      ); }
      if ((mutOn(8213) ? (!(mounted)) : (mounted))) {
        if (!mutOn(8214)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text((mutOn(8215) ? (!(isArabic)) : (isArabic))
              ? 'تم تعيين التمرين بنجاح'
              : 'Workout assigned successfully'),
        )); }
        if (!mutOn(8216)) { context.pop(); }
      }
    } catch (e) {
      if ((mutOn(8217) ? (!(mounted)) : (mounted))) {
        final msg = failureOf(context, e);
        if (!mutOn(8218)) { ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg))); }
      }
    } finally {
      if ((mutOn(8219) ? (!(mounted)) : (mounted))) if (!mutOn(8220)) { setState(() => _assigningId = null); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(8221) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final workoutsAsync = ref.watch(trainerWorkoutsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(8222) ? (!(isArabic)) : (isArabic)) ? 'تعيين تمرين' : 'Assign Workout'),
      ),
      body: TabletBody(child: workoutsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Text(failureOf(context, e)),
        ),
        data: (workouts) {
          if ((mutOn(8223) ? (!(workouts.isEmpty)) : mutOn(8224) ? (workouts.isNotEmpty) : (workouts.isEmpty))) {
            return Center(
              child: Text((mutOn(8225) ? (!(isArabic)) : (isArabic))
                  ? 'لا توجد تمارين. أنشئ تمريناً أولاً.'
                  : 'No workouts. Create one first.'),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: workouts.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final w = workouts[index];
              final isAssigning = (mutOn(8226) ? (_assigningId != w.id) : (_assigningId == w.id));
              return Card(
                child: ListTile(
                  title: Text((mutOn(8227) ? (isArabic && w.nameAr != null || w.nameAr!.isNotEmpty) : ((mutOn(8228) ? (isArabic || w.nameAr != null) : (isArabic && w.nameAr != null)) && (mutOn(8230) ? (w.nameAr!.isEmpty) : (w.nameAr!.isNotEmpty))))
                      ? w.nameAr!
                      : w.name),
                  subtitle: Text(
                    (mutOn(8231) ? (!(isArabic)) : (isArabic))
                        ? '${w.exerciseCount ?? w.exercises.length} تمرين'
                        : '${w.exerciseCount ?? w.exercises.length} exercises',
                  ),
                  trailing: SizedBox(
                    width: 72,
                    child: (mutOn(8232) ? (!(isAssigning)) : (isAssigning))
                        ? const Center(
                            child: SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          )
                        : ElevatedButton(
                            onPressed: _assigningId != null
                                ? null
                                : () => _assign(w),
                            style: ElevatedButton.styleFrom(
                              padding: EdgeInsets.zero,
                            ),
                            child: Text((mutOn(8234) ? (!(isArabic)) : (isArabic)) ? 'تعيين' : 'Assign'),
                          ),
                  ),
                ),
              );
            },
          );
        },
      )),
    );
  }
}
