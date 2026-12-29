import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/desk_ui.dart';
import '../../../../core/providers.dart';

/// Whether [p] is still running at [at]: active, sessions left and not expired.
bool isRunningPackage(SessionPackageModel p, DateTime at) {
  final active = p.status.toLowerCase() == 'active' && p.remainingSessions > 0;
  final expired = p.expiresAt != null && !p.expiresAt!.isAfter(at);
  return active && !expired;
}

/// The member's running package (sessions left, not expired), or null. While one exists the
/// desk cannot assign another coach — the backend enforces the same.
///
/// A member who renews early has two running packages with the same coach. They come back
/// as one: the first one, with the sessions left, used and bought of all of them added up,
/// so the profile, the members list and the assign screen all show the same number, and
/// marked with how many packages it adds up so that number can say «(باقتين)».
///
/// When the coach left the gym the package says so (`coachLeft`): nobody trains its sessions
/// until the desk picks another coach, so it counts only when there is no other.
SessionPackageModel? currentCoachPackage(List<SessionPackageModel> packages, {DateTime? now}) {
  final at = now ?? DateTime.now();
  final left = packages.where((p) => isRunningPackage(p, at)).toList();
  final withCoach = left.where((p) => !p.coachLeft).toList();
  final running = withCoach.isEmpty ? left : withCoach;
  if (running.isEmpty) return null;
  int sum(int Function(SessionPackageModel) of) => running.fold(0, (total, p) => total + of(p));
  final added = running.first.copyWith(
    remainingSessions: sum((p) => p.remainingSessions),
    totalSessions: sum((p) => p.totalSessions),
    usedSessions: sum((p) => p.usedSessions),
  );
  return addedUpFrom(added, running.length);
}

/// Every member's running package (see [currentCoachPackage]), keyed by member id.
Map<String, SessionPackageModel> runningPackageByMember(List<SessionPackageModel> packages, {DateTime? now}) {
  final byMember = <String, List<SessionPackageModel>>{};
  for (final p in packages.where((p) => p.memberId.isNotEmpty)) {
    byMember.putIfAbsent(p.memberId, () => []).add(p);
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

/// Every package the member ever had, free ones too: the running ones first, then the newest.
final memberAllPackagesProvider =
    FutureProvider.autoDispose.family<List<SessionPackageModel>, String>((ref, memberId) async {
  final all = await ref.watch(apiClientProvider).get<List<SessionPackageModel>>(
        ApiEndpoints.sessionPackages,
        queryParameters: {'memberId': memberId},
        parser: (data) => (data as List)
            .map((e) => SessionPackageModel.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
  final now = DateTime.now();
  return [...all.where((p) => isRunningPackage(p, now)), ...all.where((p) => !isRunningPackage(p, now))];
});

/// The packages the member paid for or owes for; free sessions are not here.
final memberBoughtPackagesProvider = FutureProvider.autoDispose.family<List<SessionPackageModel>, String>(
    (ref, memberId) async => [
          for (final p in await ref.watch(memberAllPackagesProvider(memberId).future))
            if ((p.totalPrice?.amount ?? 0) > 0) p,
        ]);

/// The member's current coach package (null when they have none).
final memberCurrentCoachProvider =
    FutureProvider.autoDispose.family<SessionPackageModel?, String>((ref, memberId) async {
  return currentCoachPackage(await ref.watch(memberPackagesProvider(memberId).future));
});

/// What happens to the sessions a member still has with a coach who left the gym.
String coachLeftText({required bool isArabic}) => isArabic
    ? 'المدرب ده ساب الجيم. اختار مدرب جديد، والحصص الباقية هتتنقل للمدرب الجديد.'
    : 'This coach left the gym. Pick another coach: the sessions left will move to them.';

/// Shown on the member profile in place of "Assign Trainer" while the member has a coach.
class CurrentCoachCard extends StatelessWidget {
  final SessionPackageModel package;
  final bool isArabic;

  const CurrentCoachCard({super.key, required this.package, required this.isArabic});

  String get _oneCoachAtATime =>
      isArabic ? 'يمكن تعيين مدرب جديد بعد انتهاء الحصص.' : 'A new coach can be assigned when the sessions are used.';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final coach = (package.trainerName ?? '').trim();
    final color = context.wordsIn(sessionsLeftColor(package));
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
                        style: theme.textTheme.bodySmall?.copyWith(color: context.mutedText)),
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
            package.coachLeft ? coachLeftText(isArabic: isArabic) : _oneCoachAtATime,
            style: theme.textTheme.bodySmall?.copyWith(color: context.mutedText),
          ),
        ],
      ),
    );
  }
}
