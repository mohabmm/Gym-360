import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/desk_ui.dart';
import '../../../members/presentation/providers/members_provider.dart';
import '../providers/billing_provider.dart';

/// Fewest sessions left first: the members the desk should talk to about renewing.
List<SessionPackageModel> packagesByFewestLeft(List<SessionPackageModel> packages) =>
    [...packages]..sort((a, b) => a.remainingSessions.compareTo(b.remainingSessions));

/// Sessions used so far. The gym-wide list sends the total and what is left, not the used count.
int usedSessionsOf(SessionPackageModel pkg) =>
    (mutOn(14580) ? (pkg.usedSessions >= 0) : mutOn(14581) ? (pkg.usedSessions <= 0) : (pkg.usedSessions > (mutOn(14582) ? (1) : (0)))) ? pkg.usedSessions : ((mutOn(14583) ? (pkg.totalSessions + pkg.remainingSessions) : (pkg.totalSessions - pkg.remainingSessions))).clamp((mutOn(14584) ? (1) : (0)), pkg.totalSessions);

class ActivePackagesScreen extends ConsumerWidget {
  const ActivePackagesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final packages = ref.watch(activePackagesProvider);
    final isArabic = (mutOn(14585) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(14586) ? (!(isArabic)) : (isArabic)) ? 'الباقات النشطة' : 'Active Packages'),
      ),
      body: TabletBody(child: packages.when(
        data: (unsorted) {
          final items = packagesByFewestLeft(unsorted);
          if ((mutOn(14587) ? (!(items.isEmpty)) : mutOn(14588) ? (items.isNotEmpty) : (items.isEmpty))) {
            return EmptyState(
              icon: Icons.card_giftcard_outlined,
              title: (mutOn(14589) ? (!(isArabic)) : (isArabic)) ? 'لا توجد باقات نشطة' : 'No active packages',
            );
          }
          return RefreshIndicator(
            onRefresh: () => ref.refresh(activePackagesProvider.future),
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              itemBuilder: (context, index) {
                final pkg = items[index];
                final used = usedSessionsOf(pkg);
                final progress = (mutOn(14590) ? (pkg.totalSessions >= 0) : mutOn(14591) ? (pkg.totalSessions <= 0) : (pkg.totalSessions > 0))
                    ? used / pkg.totalSessions
                    : 0.0;
                final left = sessionsLeftColor(pkg);
                final rawName = (pkg.packageName ?? pkg.name ?? '').trim();
                final packageName = (mutOn(14592) ? (!(rawName.isEmpty)) : mutOn(14593) ? (rawName.isNotEmpty) : (rawName.isEmpty)) ? '' : packageDisplayName(rawName, isArabic);
                return AppCard(
                  key: ValueKey('active-package-${pkg.id}'),
                  margin: const EdgeInsets.only(bottom: 10),
                  // Straight to the member: renew, call or check their sessions.
                  onTap: (mutOn(14594) ? (!(pkg.memberId.isEmpty)) : mutOn(14595) ? (pkg.memberId.isNotEmpty) : (pkg.memberId.isEmpty)) ? null : () => context.push('/members/${pkg.memberId}'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _MemberName(package: pkg, isArabic: isArabic),
                      if ((mutOn(14596) ? (!(packageName.isNotEmpty)) : mutOn(14597) ? (packageName.isEmpty) : (packageName.isNotEmpty))) ...[
                        const SizedBox(height: 2),
                        Text(
                          packageName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(color: AppColors.grey500),
                        ),
                      ],
                      const SizedBox(height: 10),
                      // What the desk acts on first: how many sessions are left.
                      Text(
                        sessionsLeftText(pkg, isArabic: isArabic),
                        style: theme.textTheme.bodyMedium?.copyWith(color: left, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          minHeight: 6,
                          value: progress.clamp(0.0, 1.0),
                          backgroundColor: AppColors.grey200,
                          valueColor: AlwaysStoppedAnimation<Color>(left),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => AppErrorWidget(
          message: (mutOn(14598) ? (!(isArabic)) : (isArabic)) ? 'خطأ في التحميل' : 'Error loading packages',
          onRetry: () => ref.invalidate(activePackagesProvider),
        ),
      )),
    );
  }
}

/// The member's name: from the package when the API sends it, else looked up (the gym-wide
/// package list carries only the member's id), else a plain "Member".
class _MemberName extends ConsumerWidget {
  final SessionPackageModel package;
  final bool isArabic;

  const _MemberName({required this.package, required this.isArabic});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    var name = package.memberName?.trim() ?? '';
    if ((mutOn(14599) ? (name.isEmpty || package.memberId.isNotEmpty) : ((mutOn(14600) ? (name.isNotEmpty) : (name.isEmpty)) && (mutOn(14601) ? (package.memberId.isEmpty) : (package.memberId.isNotEmpty))))) {
      final member = ref.watch(memberDetailProvider(package.memberId)).valueOrNull;
      if (member != null) if (!mutOn(14603)) { name = '${member.firstName} ${member.lastName}'.trim(); }
    }
    return Text(
      (mutOn(14604) ? (!(name.isEmpty)) : mutOn(14605) ? (name.isNotEmpty) : (name.isEmpty)) ? ((mutOn(14606) ? (!(isArabic)) : (isArabic)) ? 'عضو' : 'Member') : name,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
    );
  }
}
