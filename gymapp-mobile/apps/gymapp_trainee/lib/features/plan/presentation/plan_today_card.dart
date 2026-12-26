import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../data/my_plan_view.dart';
import '../data/plan_providers.dart';
import 'plan_routes.dart';
import 'trainee_plan_strings.dart';
import '../../../core/last_data.dart';

/// pt.training_plan home card: the next day of the coach's plan and its exercises, with this
/// week's count. Read-only: the coach logs the session, so there is no way to start it here.
/// Renders nothing when the coach has not given a plan (or plans are off).
class PlanTodayCard extends ConsumerWidget {
  const PlanTodayCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = TraineePlanStrings((mutOn(5679) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar')));
    return ref.watch(myPlanProvider).maybeWhen(
          skipError: ref.watch(keepLastDataProvider),
          data: (view) => view == null ? const SizedBox.shrink() : _Card(view: view, s: s),
          loading: () => const ShimmerStatCard(),
          orElse: () => const SizedBox.shrink(),
        );
  }
}

class _Card extends StatelessWidget {
  final MyPlanView view;
  final TraineePlanStrings s;

  const _Card({required this.view, required this.s});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final next = view.next;
    return AppCard(
      key: const Key('plan-today-card'),
      onTap: () => context.push(PlanRoutes.plan),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Header(view: view, s: s),
          const SizedBox(height: 10),
          if ((mutOn(5681) ? (!(view.cursor.finished)) : (view.cursor.finished)))
            Text(s.planFinished, style: theme.textTheme.bodyMedium)
          else if (next != null)
            _NextDay(slot: next, s: s, doneToday: view.cursor.doneToday),
          const SizedBox(height: 12),
          _Progress(view: view, s: s),
          if ((mutOn(5683) ? (!(view.fromCache)) : (view.fromCache))) ...[
            const SizedBox(height: 8),
            _OfflineNote(text: s.offlineCopy),
          ],
          if (next != null && (mutOn(5686) ? (view.cursor.doneToday) : (!view.cursor.doneToday))) ...[
            const SizedBox(height: 4),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                key: const Key('plan-see-exercises'),
                onPressed: () => context.push(PlanRoutes.day(next.day.key)),
                icon: const Icon(Icons.list_alt_rounded),
                label: Text(s.seeExercises),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final MyPlanView view;
  final TraineePlanStrings s;

  const _Header({required this.view, required this.s});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(Icons.fitness_center_rounded, color: theme.colorScheme.primary),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(s.cardTitle(view.cursor), style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              Text(view.plan.summary.displayName(s.isArabic),
                  style: theme.textTheme.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
        const Icon(Icons.chevron_right),
      ],
    );
  }
}

class _NextDay extends StatelessWidget {
  final PlanSlot slot;
  final TraineePlanStrings s;
  final bool doneToday;

  const _NextDay({required this.slot, required this.s, required this.doneToday});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = s.slotTitle(slot);
    final detail = s.exercisesAndMinutes(slot.day);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if ((mutOn(5687) ? (!(doneToday)) : (doneToday))) Text(s.doneToday, style: theme.textTheme.titleSmall?.copyWith(color: Colors.green.shade700)),
        Text((mutOn(5688) ? (!(doneToday)) : (doneToday)) ? s.nextTime(slot) : title, style: theme.textTheme.titleSmall),
        Text(detail, style: theme.textTheme.bodySmall),
        if ((mutOn(5689) ? (!(slot.day.exercises.isNotEmpty)) : mutOn(5690) ? (slot.day.exercises.isEmpty) : (slot.day.exercises.isNotEmpty))) ...[
          const SizedBox(height: 4),
          Text(s.exerciseNames(slot.day), key: const Key('plan-today-exercises'), style: theme.textTheme.bodyMedium),
        ],
      ],
    );
  }
}

class _Progress extends StatelessWidget {
  final MyPlanView view;
  final TraineePlanStrings s;

  const _Progress({required this.view, required this.s});

  @override
  Widget build(BuildContext context) {
    final cursor = view.cursor;
    final total = (mutOn(5691) ? (cursor.total != 0) : (cursor.total == 0)) ? 1 : cursor.total;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LinearProgressIndicator(value: cursor.doneCount / total, minHeight: 6, borderRadius: BorderRadius.circular(3)),
        const SizedBox(height: 6),
        // The two counts sit side by side when there is room and stack on a small phone with large text.
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 12,
            runSpacing: 2,
            children: [
              Text(s.doneOf(cursor), style: Theme.of(context).textTheme.bodySmall),
              Text(s.thisWeek(view.stats), style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ],
    );
  }
}

class _OfflineNote extends StatelessWidget {
  final String text;

  const _OfflineNote({required this.text});

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Icon(Icons.cloud_off_rounded, size: 16, color: Theme.of(context).colorScheme.outline),
          const SizedBox(width: 6),
          Expanded(child: Text(text, style: Theme.of(context).textTheme.bodySmall)),
        ],
      );
}
