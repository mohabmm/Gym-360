import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/desk_ui.dart';
import '../../../../core/providers.dart';

/// The member's package that still has sessions left (and has not expired), or null.
/// While one exists the desk cannot assign another coach — the backend enforces the same.
SessionPackageModel? currentCoachPackage(List<SessionPackageModel> packages, {DateTime? now}) {
  final at = now ?? DateTime.now();
  for (final p in packages) {
    final active = p.status.toLowerCase() == 'active' && p.remainingSessions > 0;
    final expired = p.expiresAt != null && !p.expiresAt!.isAfter(at);
    if (active && !expired) return p;
  }
  return null;
}

/// The member's current coach package (null when they have none).
final memberCurrentCoachProvider =
    FutureProvider.autoDispose.family<SessionPackageModel?, String>((ref, memberId) async {
  final packages = await ref.watch(apiClientProvider).get<List<SessionPackageModel>>(
        ApiEndpoints.sessionPackages,
        queryParameters: {'memberId': memberId, 'status': 'Active'},
        parser: (data) => (data as List)
            .map((e) => SessionPackageModel.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
  return currentCoachPackage(packages);
});

/// Shown on the member profile in place of "Assign Trainer" while the member has a coach.
class CurrentCoachCard extends StatelessWidget {
  final SessionPackageModel package;
  final bool isArabic;

  const CurrentCoachCard({super.key, required this.package, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final coach = (package.trainerName ?? '').trim();
    final color = sessionsLeftColor(package);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DeskIconTile(Icons.fitness_center, color: theme.colorScheme.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(isArabic ? 'المدرب الحالي' : 'Current coach',
                        style: theme.textTheme.bodySmall?.copyWith(color: AppColors.grey500)),
                    Text(coach.isEmpty ? (isArabic ? 'مدرب' : 'Coach') : coach,
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          DeskPill(sessionsLeftText(package, isArabic: isArabic),
              key: const ValueKey('current-coach-sessions-left'), color: color, icon: Icons.confirmation_number_outlined),
          const SizedBox(height: 8),
          Text(
            isArabic
                ? 'يمكن تعيين مدرب جديد بعد انتهاء الحصص.'
                : 'A new coach can be assigned when the sessions are used.',
            style: theme.textTheme.bodySmall?.copyWith(color: AppColors.grey500),
          ),
        ],
      ),
    );
  }
}
