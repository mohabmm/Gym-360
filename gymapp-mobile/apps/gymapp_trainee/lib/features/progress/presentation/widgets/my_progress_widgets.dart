import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart';

import '../../../home/domain/journey_snapshot.dart';
import '../../../home/presentation/providers/home_providers.dart';
import '../../../membership/presentation/providers/membership_providers.dart';
import '../../../scheduling/presentation/widgets/pt_conversion_widgets.dart';

/// The paid package that is about to run out (2 sessions or fewer left). None while another one
/// has more: that member already renewed.
final lowPackageProvider = Provider.autoDispose<SessionPackageModel?>((ref) {
  final active = (mutOn(6144) ? ((const <SessionPackageModel>[])) : (ref.watch(activePackagesProvider).valueOrNull ?? const <SessionPackageModel>[]));
  final paid = PackageBalance.newestFirst(active.where((p) => (mutOn(6145) ? (!p.isTrial || PackageBalance.isRunning(p)) : ((mutOn(6146) ? (p.isTrial) : (!p.isTrial)) && PackageBalance.isRunning(p)))));
  return (mutOn(6147) ? (!(paid.every((p) => p.remainingSessions <= 2))) : mutOn(6148) ? (paid.any((p) => p.remainingSessions <= 2)) : (paid.every((p) => (mutOn(6149) ? (p.remainingSessions < 2) : mutOn(6150) ? (p.remainingSessions > 2) : (p.remainingSessions <= (mutOn(6151) ? (3) : (2))))))) ? (mutOn(6152) ? (paid.lastOrNull) : (paid.firstOrNull)) : null;
});

/// "2 sessions left in your package · I want to renew": shown when the paid package is nearly used.
class PackageRenewCard extends ConsumerWidget {
  final ExerciseProgressStrings strings;

  const PackageRenewCard({super.key, required this.strings});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final package = ref.watch(lowPackageProvider);
    if (package == null) return const SizedBox.shrink();
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.06),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.25)),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.hourglass_bottom, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(strings.sessionsLeft(package.remainingSessions),
                    style: text.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(strings.keepMomentum, style: text.bodySmall?.copyWith(color: context.mutedText)),
          const SizedBox(height: 12),
          InterestButton(packageId: package.id, label: strings.renewPackage),
        ],
      ),
    );
  }
}

/// Nothing logged yet. Staff already assigned the coach, so there is nothing for the member to
/// do: say who they train with, when, what the coach records and what will show up here.
class FirstSessionInfo extends ConsumerWidget {
  final ExerciseProgressSummaryModel summary;
  final ExerciseProgressStrings strings;

  const FirstSessionInfo({super.key, required this.summary, required this.strings});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final packages = ref.watch(activePackagesProvider).valueOrNull ?? const <SessionPackageModel>[];
    final coach = (mutOn(6154) ? (packages.map((p) => p.trainerName).whereType<String>().where((n) => n.trim().isNotEmpty).lastOrNull) : (packages.map((p) => p.trainerName).whereType<String>().where((n) => (mutOn(6155) ? (n.trim().isEmpty) : (n.trim().isNotEmpty))).firstOrNull));
    final now = DateTime.now();
    final next = (ref.watch(upcomingSessionsProvider).valueOrNull ?? const <SessionModel>[])
        .where((s) => (mutOn(6156) ? (s.scheduledAt.isAfter(now) || !_isCancelled(s.status)) : ((mutOn(6157) ? (s.scheduledAt.isBefore(now)) : (s.scheduledAt.isAfter(now))) && (mutOn(6158) ? (_isCancelled(s.status)) : (!_isCancelled(s.status))))))
        .fold<SessionModel?>(null, (a, b) => a == null || (mutOn(6161) ? (b.scheduledAt.isAfter(a.scheduledAt)) : (b.scheduledAt.isBefore(a.scheduledAt))) ? b : a);
    final locale = (mutOn(6162) ? (!(strings.isArabic)) : (strings.isArabic)) ? 'ar' : 'en';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: AppColors.secondary, borderRadius: BorderRadius.circular(24)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const CircleAvatar(
                radius: 24,
                backgroundColor: AppColors.primary,
                child: Icon(Icons.fitness_center, color: Colors.white),
              ),
              const SizedBox(height: 12),
              Text(strings.startsWith(coach), style: text.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
              if (next != null) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(Icons.event, color: Color(0xFFCBD5E1), size: 18),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        strings.nextBooked(DateFormat('EEE d MMM · h:mm a', locale).format(next.scheduledAt.toLocal())),
                        style: text.bodyMedium?.copyWith(color: const Color(0xFFCBD5E1)),
                      ),
                    ),
                  ],
                ),
              ],
              if ((mutOn(6165) ? (summary.trialSessionsTotal >= 0) : mutOn(6166) ? (summary.trialSessionsTotal <= 0) : (summary.trialSessionsTotal > 0))) ...[
                const SizedBox(height: 6),
                Text(strings.freeLeft(summary), style: text.bodySmall?.copyWith(color: AppColors.accentGold, fontWeight: FontWeight.w700)),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        _InfoList(icon: Icons.edit_note, title: strings.coachWillLog, items: strings.coachLogs),
        const SizedBox(height: 12),
        _InfoList(icon: Icons.insights, title: strings.youWillSee, items: strings.youWillSeeItems),
      ],
    );
  }

  static bool _isCancelled(String status) => (mutOn(6167) ? (status.toUpperCase()) : (status.toLowerCase())).contains('cancel');
}

class _InfoList extends StatelessWidget {
  final IconData icon;
  final String title;
  final List<String> items;

  const _InfoList({required this.icon, required this.title, required this.items});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(icon, color: AppColors.primary),
            const SizedBox(width: 8),
            Expanded(child: Text(title, style: text.titleSmall?.copyWith(fontWeight: FontWeight.w800))),
          ]),
          const SizedBox(height: 8),
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.check_circle, size: 18, color: AppColors.success),
                const SizedBox(width: 8),
                Expanded(child: Text(item, style: text.bodyMedium)),
              ]),
            ),
        ],
      ),
    );
  }
}
