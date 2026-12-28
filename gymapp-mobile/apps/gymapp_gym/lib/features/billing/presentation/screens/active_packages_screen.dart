import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/desk_ui.dart';
import '../../../members/presentation/providers/members_provider.dart';
import '../providers/billing_provider.dart';

/// Fewest sessions left first: the members the desk should talk to about renewing.
List<SessionPackageModel> packagesByFewestLeft(List<SessionPackageModel> packages) =>
    [...packages]..sort((a, b) => a.remainingSessions.compareTo(b.remainingSessions));

/// How much of the package is left, from 0 to 1.
double _shareLeft(SessionPackageModel pkg) =>
    pkg.totalSessions > 0 ? (pkg.remainingSessions / pkg.totalSessions).clamp(0.0, 1.0) : 0.0;

/// "12 sessions · Coach Omar"; empty when neither is known.
String _nameAndCoach(SessionPackageModel pkg, bool isArabic) {
  final name = (pkg.packageName ?? pkg.name ?? '').trim();
  final coach = (pkg.trainerName ?? '').trim();
  return [
    if (name.isNotEmpty) packageDisplayName(name, isArabic),
    if (coach.isNotEmpty) isArabic ? 'كابتن $coach' : 'Coach $coach',
  ].join(' · ');
}

class ActivePackagesScreen extends ConsumerWidget {
  const ActivePackagesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final packages = ref.watch(activePackagesProvider);
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(isArabic ? 'الباقات النشطة' : 'Active Packages'),
      ),
      body: TabletBody(child: packages.when(
        data: (unsorted) {
          final items = packagesByFewestLeft(unsorted);
          if (items.isEmpty) {
            return EmptyState(
              icon: Icons.card_giftcard_outlined,
              title: isArabic ? 'لا توجد باقات نشطة' : 'No active packages',
            );
          }
          return RefreshIndicator(
            onRefresh: () => ref.refresh(activePackagesProvider.future),
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              itemBuilder: (context, index) {
                final pkg = items[index];
                final left = sessionsLeftColor(pkg);
                final details = _nameAndCoach(pkg, isArabic);
                return AppCard(
                  key: ValueKey('active-package-${pkg.id}'),
                  margin: const EdgeInsets.only(bottom: 10),
                  // Straight to the member: renew, call or check their sessions.
                  onTap: pkg.memberId.isEmpty ? null : () => context.push('/members/${pkg.memberId}'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _MemberName(package: pkg, isArabic: isArabic),
                      if (details.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          details,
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
                          value: _shareLeft(pkg),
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
          message: isArabic ? 'خطأ في التحميل' : 'Error loading packages',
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
    if (name.isEmpty && package.memberId.isNotEmpty) {
      final member = ref.watch(memberDetailProvider(package.memberId)).valueOrNull;
      if (member != null) name = '${member.firstName} ${member.lastName}'.trim();
    }
    return Text(
      name.isEmpty ? (isArabic ? 'عضو' : 'Member') : name,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
    );
  }
}
