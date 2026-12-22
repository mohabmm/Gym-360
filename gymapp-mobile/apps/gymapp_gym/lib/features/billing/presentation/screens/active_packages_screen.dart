import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../members/presentation/providers/members_provider.dart';
import '../providers/billing_provider.dart';

/// Fewest sessions left first: the members the desk should talk to about renewing.
List<SessionPackageModel> packagesByFewestLeft(List<SessionPackageModel> packages) =>
    [...packages]..sort((a, b) => a.remainingSessions.compareTo(b.remainingSessions));

/// Sessions used so far. The gym-wide list sends the total and what is left, not the used count.
int usedSessionsOf(SessionPackageModel pkg) =>
    pkg.usedSessions > 0 ? pkg.usedSessions : (pkg.totalSessions - pkg.remainingSessions).clamp(0, pkg.totalSessions);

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
      body: packages.when(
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
                final used = usedSessionsOf(pkg);
                final progress = pkg.totalSessions > 0
                    ? used / pkg.totalSessions
                    : 0.0;
                return AppCard(
                  key: ValueKey('active-package-${pkg.id}'),
                  margin: const EdgeInsets.only(bottom: 10),
                  // Straight to the member: renew, call or check their sessions.
                  onTap: pkg.memberId.isEmpty ? null : () => context.push('/members/${pkg.memberId}'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(child: _MemberName(package: pkg, isArabic: isArabic)),
                          Text(
                            pkg.packageName ?? pkg.name ?? '',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Text(
                            '$used/${pkg.totalSessions} ${isArabic ? 'حصص' : 'sessions'}',
                            style: theme.textTheme.bodySmall,
                          ),
                          const Spacer(),
                          Text(
                            '${pkg.remainingSessions} ${isArabic ? 'متبقية' : 'remaining'}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: pkg.remainingSessions < 3
                                  ? AppColors.error
                                  : AppColors.success,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      LinearProgressIndicator(
                        value: progress.clamp(0.0, 1.0),
                        backgroundColor: theme.colorScheme.primary.withOpacity(0.1),
                        valueColor: AlwaysStoppedAnimation<Color>(
                          progress > 0.8 ? AppColors.error : theme.colorScheme.primary,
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
      ),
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
      style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
    );
  }
}
