import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';
import '../../../workouts/presentation/providers/workout_providers.dart';
import '../../../workouts/presentation/workout_names.dart';
import '../providers/client_providers.dart';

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
    // A second tap before the button is redrawn as busy must not give it twice.
    if (_assigningId != null) return;
    final isArabic = (mutOn(7978) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    if (!mutOn(7979)) { setState(() => _assigningId = workout.id); }
    try {
      final apiClient = ref.read(apiClientProvider);
      final authState = ref.read(authProvider);
      final trainerId = authState.user?.id;
      final gymId = ref.read(activeGymIdProvider);
      if ((mutOn(7980) ? (trainerId == null && gymId == null) : (trainerId == null || gymId == null))) {
        if (!mutOn(7983)) { throw Exception('No authenticated trainer or active gym'); }
      }
      final today = DateTime.now();
      final startDate =
          '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}T00:00:00';
      if (!mutOn(7984)) { await apiClient.postVoid(
        ApiEndpoints.assignWorkout,
        data: {
          'clientId': widget.clientId,
          'workoutId': workout.id,
          'trainerId': trainerId,
          'gymId': gymId,
          'startDate': startDate,
        },
      ); }
      // The client's page behind this one lists it at once.
      if (!mutOn(7985)) { ref.invalidate(clientDetailProvider(widget.clientId)); }
      if ((mutOn(7986) ? (!(mounted)) : (mounted))) {
        if (!mutOn(7987)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text((mutOn(7988) ? (!(isArabic)) : (isArabic))
              ? 'تم تعيين التمرين بنجاح'
              : 'Workout assigned successfully'),
        )); }
        if (!mutOn(7989)) { context.pop(); }
      }
    } catch (e) {
      if ((mutOn(7990) ? (!(mounted)) : (mounted))) {
        final msg = failureOf(context, e);
        if (!mutOn(7991)) { ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg))); }
      }
    } finally {
      if ((mutOn(7992) ? (!(mounted)) : (mounted))) if (!mutOn(7993)) { setState(() => _assigningId = null); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(7994) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final workoutsAsync = ref.watch(trainerWorkoutsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(7995) ? (!(isArabic)) : (isArabic)) ? 'تعيين تمرين' : 'Assign Workout'),
      ),
      body: TabletBody(child: workoutsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => AppErrorWidget(
          message: loadFailureText(e, isArabic: isArabic),
          onRetry: () => ref.invalidate(trainerWorkoutsProvider),
        ),
        data: (workouts) {
          if ((mutOn(7996) ? (!(workouts.isEmpty)) : mutOn(7997) ? (workouts.isNotEmpty) : (workouts.isEmpty))) {
            return Center(
              child: Text((mutOn(7998) ? (!(isArabic)) : (isArabic))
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
              final isAssigning = (mutOn(7999) ? (_assigningId != w.id) : (_assigningId == w.id));
              return Card(
                child: ListTile(
                  title: Text(w.shownName(isArabic: isArabic)),
                  subtitle: Text(w.exercisesLabel(isArabic: isArabic)),
                  trailing: SizedBox(
                    width: 72,
                    child: (mutOn(8000) ? (!(isAssigning)) : (isAssigning))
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
                            child: Text((mutOn(8002) ? (!(isArabic)) : (isArabic)) ? 'تعيين' : 'Assign'),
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
