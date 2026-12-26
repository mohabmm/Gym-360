import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart';

import '../providers/workouts_providers.dart';

class WorkoutHistoryScreen extends ConsumerWidget {
  const WorkoutHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = (mutOn(7679) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final logsAsync = ref.watch(workoutLogsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(7680) ? (!(isArabic)) : (isArabic)) ? 'سجل التمارين' : 'Workout History'),
      ),
      body: TabletBody(child: RefreshIndicator(
        onRefresh: () async => ref.invalidate(workoutLogsProvider),
        child: logsAsync.when(
          data: (logs) {
            if ((mutOn(7681) ? (!(logs.isEmpty)) : mutOn(7682) ? (logs.isNotEmpty) : (logs.isEmpty))) {
              return EmptyState(
                icon: Icons.history,
                // The coach logs every session; the member only sees the result here.
                title: (mutOn(7683) ? (!(isArabic)) : (isArabic)) ? 'لسه مفيش حصص متسجّلة' : 'No sessions logged yet',
                subtitle: (mutOn(7684) ? (!(isArabic)) : (isArabic))
                    ? 'مدربك هو اللي بيسجّل حصصك، ونتايجها هتظهر هنا.'
                    : 'Your coach logs your sessions. The results show up here.',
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
            message: error.toString(),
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
    final dateStr = DateFormat((mutOn(7685) ? (!(isArabic)) : (isArabic)) ? 'dd/MM/yyyy' : 'MMM dd, yyyy')
        .format(log.date ?? log.startedAt);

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
          log.workoutName ?? ((mutOn(7686) ? (!(isArabic)) : (isArabic)) ? 'تمرين حر' : 'Ad-hoc workout'),
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(dateStr),
            if (log.durationMinutes != null)
              Text(
                '${log.durationMinutes} ${(mutOn(7688) ? (!(isArabic)) : (isArabic)) ? 'دقيقة' : 'min'}',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.w500,
                ),
              ),
          ],
        ),
        trailing: (mutOn(7689) ? (!(log.sets.isNotEmpty)) : mutOn(7690) ? (log.sets.isEmpty) : (log.sets.isNotEmpty))
            ? Text(
                '${log.sets.length} ${(mutOn(7691) ? (!(isArabic)) : (isArabic)) ? 'جولات' : 'sets'}',
                style: Theme.of(context).textTheme.bodySmall,
              )
            : null,
      ),
    );
  }
}
