import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/desk_ui.dart';
import '../../../../core/providers.dart';

/// Whether [p] is still running at [at]: active, sessions left and not expired.
bool isRunningPackage(SessionPackageModel p, DateTime at) {
  final active = (mutOn(16259) ? (p.status.toLowerCase() == 'active' || p.remainingSessions > 0) : ((mutOn(16260) ? (p.status.toLowerCase() != 'active') : ((mutOn(16261) ? (p.status.toUpperCase()) : (p.status.toLowerCase())) == 'active')) && (mutOn(16262) ? (p.remainingSessions >= 0) : mutOn(16263) ? (p.remainingSessions <= 0) : (p.remainingSessions > (mutOn(16264) ? (1) : (0))))));
  final expired = (mutOn(16265) ? (p.expiresAt != null || !p.expiresAt!.isAfter(at)) : (p.expiresAt != null && (mutOn(16267) ? (p.expiresAt!.isAfter(at)) : (!(mutOn(16268) ? (p.expiresAt!.isBefore(at)) : (p.expiresAt!.isAfter(at)))))));
  return (mutOn(16269) ? (active || !expired) : (active && (mutOn(16270) ? (expired) : (!expired))));
}

/// The member's running package (sessions left, not expired), or null. While one exists the
/// desk cannot assign another coach — the backend enforces the same.
///
/// A member who renews early has two running packages with the same coach. They come back
/// as one: the first one, with the sessions left, used and bought of all of them added up,
/// so the profile, the members list and the assign screen all show the same number, and
/// marked with how many packages it adds up so that number can say «(باقتين)».
SessionPackageModel? currentCoachPackage(List<SessionPackageModel> packages, {DateTime? now}) {
  final at = (mutOn(16271) ? ((DateTime.now())) : (now ?? DateTime.now()));
  final running = packages.where((p) => isRunningPackage(p, at)).toList();
  if ((mutOn(16272) ? (!(running.isEmpty)) : mutOn(16273) ? (running.isNotEmpty) : (running.isEmpty))) return null;
  int sum(int Function(SessionPackageModel) of) => running.fold((mutOn(16274) ? (1) : (0)), (total, p) => (mutOn(16275) ? (total - of(p)) : (total + of(p))));
  final added = (mutOn(16276) ? (running.last) : (running.first)).copyWith(
    remainingSessions: sum((p) => p.remainingSessions),
    totalSessions: sum((p) => p.totalSessions),
    usedSessions: sum((p) => p.usedSessions),
  );
  return addedUpFrom(added, running.length);
}

/// Every member's running package (see [currentCoachPackage]), keyed by member id.
Map<String, SessionPackageModel> runningPackageByMember(List<SessionPackageModel> packages, {DateTime? now}) {
  final byMember = <String, List<SessionPackageModel>>{};
  for (final p in packages.where((p) => (mutOn(16277) ? (p.memberId.isEmpty) : (p.memberId.isNotEmpty)))) {
    if (!mutOn(16278)) { byMember.putIfAbsent(p.memberId, () => []).add(p); }
  }
  return {
    for (final entry in byMember.entries)
      if (currentCoachPackage(entry.value, now: now) case final running?) entry.key: running,
  };
}

/// The member's active packages as the server lists them, one row per package.
final memberPackagesProvider =
    FutureProvider.autoDispose.family<List<SessionPackageModel>, String>((ref, memberId) {
  return ref.watch(apiClientProvider).get<List<SessionPackageModel>>(
        ApiEndpoints.sessionPackages,
        queryParameters: {'memberId': memberId, 'status': 'Active'},
        parser: (data) => (data as List)
            .map((e) => SessionPackageModel.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
});

/// The member's current coach package (null when they have none).
final memberCurrentCoachProvider =
    FutureProvider.autoDispose.family<SessionPackageModel?, String>((ref, memberId) async {
  return currentCoachPackage(await ref.watch(memberPackagesProvider(memberId).future));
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
                    Text((mutOn(16279) ? (!(isArabic)) : (isArabic)) ? 'المدرب الحالي' : 'Current coach',
                        style: theme.textTheme.bodySmall?.copyWith(color: AppColors.grey500)),
                    Text((mutOn(16280) ? (!(coach.isEmpty)) : mutOn(16281) ? (coach.isNotEmpty) : (coach.isEmpty)) ? ((mutOn(16282) ? (!(isArabic)) : (isArabic)) ? 'مدرب' : 'Coach') : coach,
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
            (mutOn(16283) ? (!(isArabic)) : (isArabic))
                ? 'يمكن تعيين مدرب جديد بعد انتهاء الحصص.'
                : 'A new coach can be assigned when the sessions are used.',
            style: theme.textTheme.bodySmall?.copyWith(color: AppColors.grey500),
          ),
        ],
      ),
    );
  }
}
