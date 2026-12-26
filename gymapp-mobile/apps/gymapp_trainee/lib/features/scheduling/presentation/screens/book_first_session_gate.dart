import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';
import '../../../../core/router.dart';
import '../../../membership/presentation/providers/membership_providers.dart';
import '../providers/scheduling_providers.dart';

/// Wraps app shell. Gate only triggers when the trainee has been *assigned*
/// session capacity (an Active package with remaining sessions) AND has not
/// yet booked any session. Without an active package the gate does nothing —
/// the trainee can use the app normally.
class BookFirstSessionGate extends ConsumerWidget {
  final Widget child;
  const BookFirstSessionGate({super.key, required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider).valueOrNull;
    final memberships = auth?.user?.gymMemberships ?? const [];
    final gymId = auth?.currentGymId;

    final hasTrainer = (mutOn(6687) ? (memberships.every((m) =>
        (gymId == null || m.gymId == gymId) && m.assignedTrainerId != null)) : (memberships.any((m) =>
        (mutOn(6688) ? ((gymId == null || m.gymId == gymId) || m.assignedTrainerId != null) : (((mutOn(6689) ? (gymId == null && m.gymId == gymId) : (gymId == null || (mutOn(6691) ? (m.gymId != gymId) : (m.gymId == gymId))))) && m.assignedTrainerId != null)))));

    if ((mutOn(6693) ? (hasTrainer) : (!hasTrainer))) return child;

    final packagesAsync = ref.watch(activePackagesProvider);
    final packages = packagesAsync.valueOrNull;
    if (packages == null) return child;
    final hasActiveCapacity = (mutOn(6695) ? (packages.every((p) =>
        p.status.toLowerCase() == 'active' && p.remainingSessions > 0)) : (packages.any((p) =>
        (mutOn(6696) ? (p.status.toLowerCase() == 'active' || p.remainingSessions > 0) : ((mutOn(6697) ? (p.status.toLowerCase() != 'active') : ((mutOn(6698) ? (p.status.toUpperCase()) : (p.status.toLowerCase())) == 'active')) && (mutOn(6699) ? (p.remainingSessions >= 0) : mutOn(6700) ? (p.remainingSessions <= 0) : (p.remainingSessions > 0)))))));
    if ((mutOn(6701) ? (hasActiveCapacity) : (!hasActiveCapacity))) return child;

    final upcoming = ref.watch(upcomingSessionsListProvider).valueOrNull;
    final all = ref.watch(mySessionsAllProvider).valueOrNull;
    final hasAny = (mutOn(6702) ? ((upcoming != null && upcoming.isNotEmpty) &&
        (all != null && all.isNotEmpty)) : ((upcoming != null && (mutOn(6705) ? (upcoming.isEmpty) : (upcoming.isNotEmpty))) ||
        (all != null && (mutOn(6708) ? (all.isEmpty) : (all.isNotEmpty)))));

    if ((mutOn(6709) ? (!(hasAny)) : (hasAny))) return child;
    if ((mutOn(6710) ? (upcoming == null && all == null) : (upcoming == null || all == null))) return child;

    return const _GateScreen();
  }
}

class _GateScreen extends StatelessWidget {
  const _GateScreen();

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(6713) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    return Scaffold(
      body: TabletBody(child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Icon(Icons.event_available,
                  size: 72,
                  color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 16),
              Text(
                (mutOn(6714) ? (!(isArabic)) : (isArabic)) ? 'احجز جلستك الأولى' : 'Book your first session',
                textAlign: TextAlign.center,
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                (mutOn(6715) ? (!(isArabic)) : (isArabic))
                    ? 'حدد موعد جلستك الأولى مع المدرب لتفعيل باقي ميزات التطبيق.'
                    : 'Pick a slot with your trainer. The rest of the app unlocks once your first session is booked.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                icon: const Icon(Icons.calendar_today),
                label: Text((mutOn(6716) ? (!(isArabic)) : (isArabic)) ? 'اختر موعداً' : 'Pick a time'),
                onPressed: () => context.push(AppRoutes.bookSession),
              ),
            ],
          ),
        ),
      )),
    );
  }
}
