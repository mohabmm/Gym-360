import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart';

import '../../../../core/friendly_error.dart';
import '../../../plan/presentation/trainee_plan_strings.dart';
import '../providers/workouts_providers.dart';

class WorkoutHistoryScreen extends ConsumerWidget {
  const WorkoutHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = (mutOn(7504) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final logsAsync = ref.watch(workoutLogsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(7505) ? (!(isArabic)) : (isArabic)) ? 'سجل التمارين' : 'Workout History'),
      ),
      body: TabletBody(child: RefreshIndicator(
        onRefresh: () async => ref.invalidate(workoutLogsProvider),
        child: logsAsync.when(
          data: (logs) {
            if ((mutOn(7506) ? (!(logs.isEmpty)) : mutOn(7507) ? (logs.isNotEmpty) : (logs.isEmpty))) {
              return EmptyState(
                icon: Icons.history,
                title: TraineePlanStrings(isArabic).noSessionsYet,
                subtitle: TraineePlanStrings(isArabic).resultsShowHere,
              );
            }
            return ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: logs.length,
              itemBuilder: (context, index) {
                final log = logs[index];
                return _WorkoutLogTile(log: log, isArabic: isArabic);
              },
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => AppErrorWidget(
            message: friendlyError(error, isArabic: isArabic),
            onRetry: () => ref.invalidate(workoutLogsProvider),
          ),
        ),
      )),
    );
  }
}

class _WorkoutLogTile extends StatelessWidget {
  final WorkoutLogModel log;
  final bool isArabic;

  const _WorkoutLogTile({required this.log, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    final dateStr = DateFormat((mutOn(7508) ? (!(isArabic)) : (isArabic)) ? 'dd/MM/yyyy' : 'MMM dd, yyyy')
        .format(log.date ?? log.startedAt.toLocal());

    return AppCard(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: ListTile(
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(
            Icons.fitness_center,
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
        title: Text(
          log.workoutName ?? TraineePlanStrings(isArabic).sessionWithCoach,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(dateStr),
            if (log.durationMinutes != null)
              Text(
                '${log.durationMinutes} ${(mutOn(7510) ? (!(isArabic)) : (isArabic)) ? 'دقيقة' : 'min'}',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.w500,
                ),
              ),
          ],
        ),
        trailing: (mutOn(7511) ? (!(log.sets.isNotEmpty)) : mutOn(7512) ? (log.sets.isEmpty) : (log.sets.isNotEmpty))
            ? Text(
                TraineePlanStrings(isArabic).setCount(log.sets.length),
                style: Theme.of(context).textTheme.bodySmall,
              )
            : null,
      ),
    );
  }
}
