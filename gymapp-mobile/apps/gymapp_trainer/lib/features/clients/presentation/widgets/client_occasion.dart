import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';
import '../providers/client_providers.dart';

/// pt.goal_roadmap: what the client is training for and when: «فرح أخويا · 26 فبراير · فاضل 9 أسابيع».
/// Nothing without a date, once it has passed, or while the gym does not use them.
class ClientOccasion extends ConsumerWidget {
  final String clientId;

  const ClientOccasion({super.key, required this.clientId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final flags = ref.watch(featureFlagsProvider);
    if (!flags.isEnabled(FeatureFlagKeys.ptGoalRoadmap) || !flags.isEnabled(FeatureFlagKeys.ptProgressMeasurements)) {
      return const SizedBox.shrink();
    }
    final journey = ref.watch(clientJourneyProvider(clientId)).valueOrNull;
    final roadmap = journey == null ? null : GoalRoadmap.of(journey, ref.watch(clockProvider)());
    if (roadmap == null) return const SizedBox.shrink();
    final strings = GoalRoadmapStrings(Localizations.localeOf(context).languageCode == 'ar');
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: AppCard(
        key: const ValueKey('client-occasion'),
        child: Row(children: [
          Icon(Icons.event_outlined, color: theme.colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(roadmap.eventLabel ?? strings.event(roadmap.eventType),
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              Text(strings.countdown(roadmap), style: theme.textTheme.bodySmall),
            ]),
          ),
        ]),
      ),
    );
  }
}
