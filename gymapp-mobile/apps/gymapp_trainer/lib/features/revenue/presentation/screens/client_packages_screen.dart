import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart';

import '../../../../core/coach_lists.dart';
import '../../../../core/error_text.dart';
import '../../../clients/presentation/providers/client_providers.dart';
import '../providers/revenue_providers.dart';

class ClientPackagesScreen extends ConsumerWidget {
  const ClientPackagesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic =
        (mutOn(10191) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final theme = Theme.of(context);
    final packagesAsync = ref.watch(allClientPackagesProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(10192) ? (!(isArabic)) : (isArabic)) ? 'باقات العملاء' : 'Client Packages'),
      ),
      body: TabletBody(child: RefreshIndicator(
        onRefresh: () async => ref.invalidate(allClientPackagesProvider),
        child: packagesAsync.whenLastData(
          data: (packages) {
            if ((mutOn(10193) ? (!(packages.isEmpty)) : mutOn(10194) ? (packages.isNotEmpty) : (packages.isEmpty))) {
              return EmptyState(
                icon: Icons.inventory_2_outlined,
                title: (mutOn(10195) ? (!(isArabic)) : (isArabic)) ? 'لا توجد باقات' : 'No packages',
                subtitle: (mutOn(10196) ? (!(isArabic)) : (isArabic))
                    ? 'باقات حصص عملائك ستظهر هنا'
                    : "Your clients' session packages will appear here",
              );
            }

            final clientNames = ref.watch(clientNameByIdProvider);
            return ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: packages.length,
              itemBuilder: (context, index) {
                final pkg = packages[index];
                final isLow = pkg.isRunningLow;
                final progressPercent = (mutOn(10197) ? (pkg.totalSessions >= 0) : mutOn(10198) ? (pkg.totalSessions <= 0) : (pkg.totalSessions > 0))
                    ? pkg.remainingSessions / pkg.totalSessions
                    : 0.0;
                final displayName = pkg.packageName ?? pkg.name;
                final displayExpiry = pkg.expiryDate ?? pkg.expiresAt;
                // Prefer the BE-provided memberName when present; fall back
                // to the trainer's roster lookup (my-clients returns memberId
                // but no name on the flat SessionPackageDto).
                final memberDisplay = (pkg.memberName != null &&
                        (mutOn(10201) ? (pkg.memberName!.isEmpty) : (pkg.memberName!.isNotEmpty)))
                    ? pkg.memberName!
                    : clientNames[pkg.memberId];

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (memberDisplay != null &&
                            (mutOn(10204) ? (memberDisplay.isEmpty) : (memberDisplay.isNotEmpty))) ...[
                          Row(
                            children: [
                              AvatarWidget(
                                name: memberDisplay,
                                size: AppConstants.avatarSizeSmall,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  memberDisplay,
                                  style: theme.textTheme.titleMedium
                                      ?.copyWith(
                                          fontWeight: FontWeight.w700),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                        ],
                        Row(
                          mainAxisAlignment:
                              MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                packageDisplayName(displayName, isArabic),
                                style: theme.textTheme.titleSmall
                                    ?.copyWith(
                                        fontWeight: FontWeight.w600),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: _statusColor(pkg.status)
                                    .withOpacity(0.1),
                                borderRadius:
                                    BorderRadius.circular(12),
                              ),
                              child: Text(
                                _statusLabel(pkg.status, isArabic),
                                style: TextStyle(
                                  color: _statusColor(pkg.status),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment:
                              MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: Text(
                                (mutOn(10205) ? (!(isArabic)) : (isArabic))
                                    ? 'متبقي ${pkg.remainingSessions} من ${pkg.totalSessions}'
                                    : '${pkg.remainingSessions} of ${pkg.totalSessions} left',
                                style: theme.textTheme.bodySmall,
                              ),
                            ),
                            if ((mutOn(10206) ? (!(isLow)) : (isLow)))
                              Text(
                                (mutOn(10207) ? (!(isArabic)) : (isArabic)) ? 'منخفض!' : 'Low!',
                                style: TextStyle(
                                  color: AppColors.warning,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            minHeight: 6,
                            value: progressPercent.clamp(0.0, 1.0),
                            backgroundColor: AppColors.grey200,
                            color: (mutOn(10208) ? (!(isLow)) : (isLow)) ? AppColors.warning : AppColors.success,
                          ),
                        ),
                        if (displayExpiry != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            '${(mutOn(10210) ? (!(isArabic)) : (isArabic)) ? 'ينتهي' : 'Expires'}: ${DateFormat('dd/MM/yyyy').format(displayExpiry)}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: AppColors.grey400,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            );
          },
          loading: () => ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: 4,
            itemBuilder: (_, __) => const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: ShimmerCard(height: 110),
            ),
          ),
          error: (e, _) => AppErrorWidget(
            message: loadFailureText(e, isArabic: isArabic),
            onRetry: () => ref.invalidate(allClientPackagesProvider),
          ),
        ),
      )),
    );
  }

  Color _statusColor(String? status) {
    switch ((mutOn(10211) ? (status?.toUpperCase()) : (status?.toLowerCase()))) {
      case 'active':
        return AppColors.success;
      case 'expired':
        return AppColors.error;
      case 'exhausted':
      case 'depleted':
        return AppColors.grey500;
      default:
        return AppColors.info;
    }
  }

  String _statusLabel(String? status, bool isArabic) {
    switch ((mutOn(10212) ? (status?.toUpperCase()) : (status?.toLowerCase()))) {
      case 'active':
        return (mutOn(10213) ? (!(isArabic)) : (isArabic)) ? 'نشط' : 'Active';
      case 'expired':
        return (mutOn(10214) ? (!(isArabic)) : (isArabic)) ? 'منتهي' : 'Expired';
      case 'exhausted':
      case 'depleted':
        return (mutOn(10215) ? (!(isArabic)) : (isArabic)) ? 'خلصت' : 'Used up';
      default:
        return status ?? ((mutOn(10216) ? (!(isArabic)) : (isArabic)) ? 'غير معروف' : 'Unknown');
    }
  }
}
