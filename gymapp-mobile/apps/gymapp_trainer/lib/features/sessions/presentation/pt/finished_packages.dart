import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/widgets/forward_chevron.dart';
import '../../../clients/presentation/providers/client_providers.dart';
import '../../../revenue/presentation/providers/revenue_providers.dart';

bool _isArabic(BuildContext context) => Localizations.localeOf(context).languageCode == 'ar';

/// The template the server gives packages brought in from a gym's old records: sold before the gym
/// joined, so they carry no price here.
const importedPackageTemplateId = 'ffffffff-ffff-ffff-ffff-fffffffffffe';

/// Where a client stands with this coach's packages.
enum ClientSessionsLeft {
  /// Packages not loaded (or the client has none with this coach): nothing to say.
  unknown,

  /// An active package still has sessions: the coach can log one.
  some,

  /// The paid package ran out and nothing active is left: the desk has to renew it.
  finishedPaid,

  /// The free trial sessions are used up and the client never bought a package.
  finishedTrial,

  /// The desk cancelled what was left of the last package: nothing to train, and nothing to renew.
  cancelled,
}

/// What the client had with this coach. One sold by mistake and cancelled before the first session never was.
List<SessionPackageModel> _packagesOf(List<SessionPackageModel>? all, String memberId) =>
    [for (final p in all ?? const <SessionPackageModel>[]) if (p.memberId == memberId && !p.wasNeverUsed) p];

/// The package whose rest the desk cancelled, while no newer one was bought; the server lists the newest first.
SessionPackageModel? cancelledPackageOf(List<SessionPackageModel>? all, String memberId) {
  final last = _packagesOf(all, memberId).where((p) => !p.isTrial).firstOrNull;
  return last != null && last.isCancelled ? last : null;
}

/// Works out [ClientSessionsLeft] for [memberId] from every package the coach has (any status).
ClientSessionsLeft sessionsLeftFor(List<SessionPackageModel>? all, String memberId) {
  final mine = _packagesOf(all, memberId);
  if (mine.isEmpty) return ClientSessionsLeft.unknown;
  final canLog = mine.any((p) => p.status.toLowerCase() == 'active' && p.remainingSessions > 0);
  if (canLog) return ClientSessionsLeft.some;
  if (cancelledPackageOf(all, memberId) != null) return ClientSessionsLeft.cancelled;
  final triedOnly = mine.any((p) => p.isTrial) && !mine.any(_wasBought);
  return triedOnly ? ClientSessionsLeft.finishedTrial : ClientSessionsLeft.finishedPaid;
}

/// The server's rule for its own follow-up list: sessions the desk gave away (price 0) are not a
/// purchase, a package from the gym's old records is.
bool _wasBought(SessionPackageModel p) =>
    !p.isTrial && (p.totalPrice?.amount != 0 || p.templateId.toLowerCase() == importedPackageTemplateId);

final clientSessionsLeftProvider = Provider.autoDispose.family<ClientSessionsLeft, String>(
    (ref, memberId) => sessionsLeftFor(ref.watch(allClientPackagesProvider).valueOrNull, memberId));

/// Clients whose paid package ran out and who have nothing active with this coach, one entry
/// each. They drop off "My clients" (active packages only), so home lists them to follow up.
final finishedPackagesProvider = Provider.autoDispose<List<SessionPackageModel>>((ref) {
  final all = ref.watch(allClientPackagesProvider).valueOrNull ?? const <SessionPackageModel>[];
  final byMember = <String, SessionPackageModel>{};
  for (final p in all.where((p) => !p.isTrial)) {
    if (sessionsLeftFor(all, p.memberId) == ClientSessionsLeft.finishedPaid) byMember.putIfAbsent(p.memberId, () => p);
  }
  return byMember.values.toList();
});

/// Everyone who trained with this coach and has nothing active left, trials included, one entry each
/// and the last package first. The clients list keeps them: they are who the coach has to talk to.
final finishedClientsProvider = Provider.autoDispose<List<SessionPackageModel>>((ref) {
  final all = ref.watch(allClientPackagesProvider).valueOrNull ?? const <SessionPackageModel>[];
  final byMember = <String, SessionPackageModel>{};
  for (final p in all.where((p) => !p.wasNeverUsed)) {
    final left = sessionsLeftFor(all, p.memberId);
    if (left == ClientSessionsLeft.some || left == ClientSessionsLeft.unknown) continue;
    final known = byMember[p.memberId];
    if (known == null || (known.isTrial && !p.isTrial)) byMember[p.memberId] = p;
  }
  return byMember.values.toList();
});

/// What the coach is told when a client has no sessions left.
String sessionsFinishedMessage(ClientSessionsLeft state, bool isArabic) => switch (state) {
      ClientSessionsLeft.finishedTrial => isArabic
          ? 'الحصص التجريبية خلصت، كلّم الاستقبال يعمل له باقة'
          : 'The free trial sessions are used up. Ask the desk to set up a package.',
      ClientSessionsLeft.cancelled => isArabic
          ? 'الحصص اللي اتسجلت محسوبة زي ما هي. أي باقة جديدة بتتعمل عند الاستقبال.'
          : 'The sessions already logged stay counted. A new package is opened at the desk.',
      _ => isArabic ? 'الباقة خلصت، كلّم الاستقبال للتجديد' : 'The package is finished. Ask the desk to renew it.',
    };

/// Whether the client has nothing left to train with this coach, so logging is off.
bool hasNothingToTrain(ClientSessionsLeft state) => state != ClientSessionsLeft.some && state != ClientSessionsLeft.unknown;

/// Client page: a clear "package finished" notice. Renders nothing while sessions remain.
class PackageFinishedNotice extends ConsumerWidget {
  final String memberId;
  const PackageFinishedNotice({super.key, required this.memberId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(clientSessionsLeftProvider(memberId));
    if (!hasNothingToTrain(state)) return const SizedBox.shrink();
    final cancelled = cancelledPackageOf(ref.watch(allClientPackagesProvider).valueOrNull, memberId);
    final isArabic = _isArabic(context);
    final message = [
      if (cancelled != null) cancelledRestText(cancelled, isArabic: isArabic),
      sessionsFinishedMessage(state, isArabic),
    ].join('\n');
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Container(
        key: const ValueKey('package-finished-notice'),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.warning.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(children: [
          const Icon(Icons.info_outline, color: AppColors.warning),
          const SizedBox(width: 12),
          Expanded(
            child: Text(message,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
          ),
          // The desk just renewed it: load the packages again without leaving the page.
          TextButton(
            key: const ValueKey('package-finished-refresh'),
            onPressed: () => ref.invalidate(allClientPackagesProvider),
            child: Text(_isArabic(context) ? 'تحديث' : 'Refresh'),
          ),
        ]),
      ),
    );
  }
}

/// Home — "Finished packages": paid clients with no sessions left, so they are not forgotten
/// once they leave "My clients". Tapping one opens the client. Renders nothing when there are none.
class FinishedPackagesPanel extends ConsumerWidget {
  const FinishedPackagesPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final finished = ref.watch(finishedPackagesProvider);
    if (finished.isEmpty) return const SizedBox.shrink();
    final isArabic = _isArabic(context);
    final names = ref.watch(clientNameByIdProvider);
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: AppCard(
        key: const ValueKey('finished-packages-card'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(isArabic ? 'باقات خلصت' : 'Finished packages',
                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(
              isArabic ? 'كلّم العميل والاستقبال عشان يجدد قبل ما ينقطع.' : 'Talk to the client and the desk about renewing before they drop off.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 4),
            for (final p in finished)
              InkWell(
                key: ValueKey('finished-package-${p.memberId}'),
                onTap: () => context.push('/clients/${p.memberId}'),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(_name(p, names, isArabic), maxLines: 2, overflow: TextOverflow.ellipsis),
                        Text(isArabic ? 'خلّص ${sessionsAr(p.totalSessions)}' : 'Used all ${p.totalSessions} sessions',
                            style: theme.textTheme.bodySmall),
                      ]),
                    ),
                    const ForwardChevron(),
                  ]),
                ),
              ),
          ],
        ),
      ),
    );
  }

  static String _name(SessionPackageModel p, Map<String, String> names, bool isArabic) {
    final name = p.memberName ?? names[p.memberId] ?? '';
    return name.isEmpty ? (isArabic ? 'عميل' : 'Client') : name;
  }
}
