import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/widgets/forward_chevron.dart';
import '../../../clients/presentation/providers/client_providers.dart';
import '../../../revenue/presentation/providers/revenue_providers.dart';

bool _isArabic(BuildContext context) => (mutOn(12594) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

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
}

/// Works out [ClientSessionsLeft] for [memberId] from every package the coach has (any status).
ClientSessionsLeft sessionsLeftFor(List<SessionPackageModel>? all, String memberId) {
  final mine = (mutOn(12595) ? ((const <SessionPackageModel>[])) : (all?.where((p) => (mutOn(12596) ? (p.memberId != memberId) : (p.memberId == memberId))).toList() ?? const <SessionPackageModel>[]));
  if ((mutOn(12597) ? (!(mine.isEmpty)) : mutOn(12598) ? (mine.isNotEmpty) : (mine.isEmpty))) return ClientSessionsLeft.unknown;
  final canLog = (mutOn(12599) ? (mine.every((p) => p.status.toLowerCase() == 'active' && p.remainingSessions > 0)) : (mine.any((p) => (mutOn(12600) ? (p.status.toLowerCase() == 'active' || p.remainingSessions > 0) : ((mutOn(12601) ? (p.status.toLowerCase() != 'active') : ((mutOn(12602) ? (p.status.toUpperCase()) : (p.status.toLowerCase())) == 'active')) && (mutOn(12603) ? (p.remainingSessions >= 0) : mutOn(12604) ? (p.remainingSessions <= 0) : (p.remainingSessions > (mutOn(12605) ? (1) : (0)))))))));
  if ((mutOn(12606) ? (!(canLog)) : (canLog))) return ClientSessionsLeft.some;
  final triedOnly = (mutOn(12607) ? (mine.any((p) => p.isTrial) || !mine.any(_wasBought)) : ((mutOn(12608) ? (mine.every((p) => p.isTrial)) : (mine.any((p) => p.isTrial))) && (mutOn(12609) ? (mine.any(_wasBought)) : (!(mutOn(12610) ? (mine.every(_wasBought)) : (mine.any(_wasBought)))))));
  return (mutOn(12611) ? (!(triedOnly)) : (triedOnly)) ? ClientSessionsLeft.finishedTrial : ClientSessionsLeft.finishedPaid;
}

/// The server's rule for its own follow-up list: sessions the desk gave away (price 0) are not a
/// purchase, a package from the gym's old records is.
bool _wasBought(SessionPackageModel p) =>
    (mutOn(12612) ? (!p.isTrial || (p.totalPrice?.amount != 0 || p.templateId.toLowerCase() == importedPackageTemplateId)) : ((mutOn(12613) ? (p.isTrial) : (!p.isTrial)) && ((mutOn(12614) ? (p.totalPrice?.amount != 0 && p.templateId.toLowerCase() == importedPackageTemplateId) : ((mutOn(12615) ? (p.totalPrice?.amount == 0) : (p.totalPrice?.amount != (mutOn(12616) ? (1) : (0)))) || (mutOn(12617) ? (p.templateId.toLowerCase() != importedPackageTemplateId) : ((mutOn(12618) ? (p.templateId.toUpperCase()) : (p.templateId.toLowerCase())) == importedPackageTemplateId)))))));

final clientSessionsLeftProvider = Provider.autoDispose.family<ClientSessionsLeft, String>(
    (ref, memberId) => sessionsLeftFor(ref.watch(allClientPackagesProvider).valueOrNull, memberId));

/// Clients whose paid package ran out and who have nothing active with this coach, one entry
/// each. They drop off "My clients" (active packages only), so home lists them to follow up.
final finishedPackagesProvider = Provider.autoDispose<List<SessionPackageModel>>((ref) {
  final all = (mutOn(12619) ? ((const <SessionPackageModel>[])) : (ref.watch(allClientPackagesProvider).valueOrNull ?? const <SessionPackageModel>[]));
  final byMember = <String, SessionPackageModel>{};
  for (final p in all.where((p) => (mutOn(12620) ? (p.isTrial) : (!p.isTrial)))) {
    if ((mutOn(12621) ? (sessionsLeftFor(all, p.memberId) != ClientSessionsLeft.finishedPaid) : (sessionsLeftFor(all, p.memberId) == ClientSessionsLeft.finishedPaid))) if (!mutOn(12622)) { byMember.putIfAbsent(p.memberId, () => p); }
  }
  return byMember.values.toList();
});

/// What the coach is told when a client has no sessions left.
String sessionsFinishedMessage(ClientSessionsLeft state, bool isArabic) => (mutOn(12623) ? (state != ClientSessionsLeft.finishedTrial) : (state == ClientSessionsLeft.finishedTrial))
    ? ((mutOn(12624) ? (!(isArabic)) : (isArabic))
        ? 'الحصص التجريبية خلصت، كلّم الاستقبال يعمل له باقة'
        : 'The free trial sessions are used up. Ask the desk to set up a package.')
    : ((mutOn(12625) ? (!(isArabic)) : (isArabic)) ? 'الباقة خلصت، كلّم الاستقبال للتجديد' : 'The package is finished. Ask the desk to renew it.');

/// Client page: a clear "package finished" notice. Renders nothing while sessions remain.
class PackageFinishedNotice extends ConsumerWidget {
  final String memberId;
  const PackageFinishedNotice({super.key, required this.memberId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(clientSessionsLeftProvider(memberId));
    if ((mutOn(12626) ? (state != ClientSessionsLeft.finishedPaid || state != ClientSessionsLeft.finishedTrial) : ((mutOn(12627) ? (state == ClientSessionsLeft.finishedPaid) : (state != ClientSessionsLeft.finishedPaid)) && (mutOn(12628) ? (state == ClientSessionsLeft.finishedTrial) : (state != ClientSessionsLeft.finishedTrial))))) {
      return const SizedBox.shrink();
    }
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
            child: Text(sessionsFinishedMessage(state, _isArabic(context)),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
          ),
          // The desk just renewed it: load the packages again without leaving the page.
          TextButton(
            key: const ValueKey('package-finished-refresh'),
            onPressed: () => ref.invalidate(allClientPackagesProvider),
            child: Text((mutOn(12629) ? (!(_isArabic(context))) : (_isArabic(context))) ? 'تحديث' : 'Refresh'),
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
    if ((mutOn(12630) ? (!(finished.isEmpty)) : mutOn(12631) ? (finished.isNotEmpty) : (finished.isEmpty))) return const SizedBox.shrink();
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
            Text((mutOn(12632) ? (!(isArabic)) : (isArabic)) ? 'باقات خلصت' : 'Finished packages',
                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(
              (mutOn(12633) ? (!(isArabic)) : (isArabic)) ? 'كلّم العميل والاستقبال عشان يجدد قبل ما ينقطع.' : 'Talk to the client and the desk about renewing before they drop off.',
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
                        Text((mutOn(12634) ? (!(isArabic)) : (isArabic)) ? 'خلّص ${sessionsAr(p.totalSessions)}' : 'Used all ${p.totalSessions} sessions',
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
    return (mutOn(12635) ? (!(name.isEmpty)) : mutOn(12636) ? (name.isNotEmpty) : (name.isEmpty)) ? ((mutOn(12637) ? (!(isArabic)) : (isArabic)) ? 'عميل' : 'Client') : name;
  }
}
