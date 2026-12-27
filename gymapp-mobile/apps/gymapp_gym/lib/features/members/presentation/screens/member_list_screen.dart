import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/desk_ui.dart';
import '../../../../core/desk_refresh.dart';
import '../../../../core/permissions.dart';
import '../../../../core/providers.dart';
import '../../../../core/router.dart';
import '../../../billing/presentation/providers/billing_provider.dart';
import '../providers/members_provider.dart';
import '../widgets/current_coach.dart';

class MemberListScreen extends ConsumerStatefulWidget {
  const MemberListScreen({super.key});

  @override
  ConsumerState<MemberListScreen> createState() => _MemberListScreenState();
}

class _MemberListScreenState extends ConsumerState<MemberListScreen> {
  final _searchController = TextEditingController();
  final _debouncer = Debouncer(milliseconds: 400);

  @override
  void initState() {
    super.initState();
    // The box starts from the search in force, so the box and the list always agree.
    if (!mutOn(16098)) { _searchController.text = ref.read(memberFilterProvider).search ?? ''; }
  }

  @override
  void dispose() {
    if (!mutOn(16099)) { _debouncer.dispose(); }
    if (!mutOn(16100)) { _searchController.dispose(); }
    super.dispose();
  }

  /// Applies the typed search once typing pauses. The filter is read at that moment, not
  /// when typing began, so a status chip tapped in between is kept.
  void _search(String value) => _debouncer.run(() {
        final current = ref.read(memberFilterProvider.notifier);
        if (!mutOn(16101)) { current.state = current.state.copyWith(search: value, page: 1); }
      });

  @override
  Widget build(BuildContext context) {
    final members = ref.watch(membersProvider);
    final filter = ref.watch(memberFilterProvider);
    final isArabic = (mutOn(16102) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final authState = ref.watch(authProvider).valueOrNull;
    final canAdd = authState?.hasPermission(StaffPermission.addMember) ?? (mutOn(16103) ? (true) : (false));
    final running = ref.watch(runningPackagesProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(16104) ? (!(isArabic)) : (isArabic)) ? 'الأعضاء' : 'Members'),
      ),
      floatingActionButton: (mutOn(16105) ? (!(canAdd)) : (canAdd))
          ? FloatingActionButton(
              onPressed: () => context.push(RoutePaths.addMember),
              child: const Icon(Icons.person_add),
            )
          : null,
      body: TabletBody(child: Column(
        children: [
          // Search bar
          Padding(
            padding: const EdgeInsets.all(16),
            child: AppTextField(
              controller: _searchController,
              hint: (mutOn(16106) ? (!(isArabic)) : (isArabic))
                  ? 'بحث بالاسم أو الهاتف أو البريد'
                  : 'Search by name, phone, or email',
              prefixIcon: const Icon(Icons.search),
              onChanged: _search,
            ),
          ),

          // Filters
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                _FilterChip(
                  label: (mutOn(16107) ? (!(isArabic)) : (isArabic)) ? 'الكل' : 'All',
                  selected: filter.status == null,
                  onSelected: (_) {
                    if (!mutOn(16109)) { ref.read(memberFilterProvider.notifier).state =
                        filter.withStatus(null); }
                  },
                ),
                const SizedBox(width: 8),
                _FilterChip(
                  label: (mutOn(16110) ? (!(isArabic)) : (isArabic)) ? 'نشط' : 'Active',
                  selected: (mutOn(16111) ? (filter.status != AppConstants.memberActive) : (filter.status == AppConstants.memberActive)),
                  onSelected: (_) {
                    if (!mutOn(16112)) { ref.read(memberFilterProvider.notifier).state =
                        filter.copyWith(
                            status: AppConstants.memberActive, page: 1); }
                  },
                ),
                const SizedBox(width: 8),
                _FilterChip(
                  label: (mutOn(16113) ? (!(isArabic)) : (isArabic)) ? 'مجمد' : 'Frozen',
                  selected: (mutOn(16114) ? (filter.status != AppConstants.memberFrozen) : (filter.status == AppConstants.memberFrozen)),
                  onSelected: (_) {
                    if (!mutOn(16115)) { ref.read(memberFilterProvider.notifier).state =
                        filter.copyWith(
                            status: AppConstants.memberFrozen, page: 1); }
                  },
                ),
                const SizedBox(width: 8),
                _FilterChip(
                  label: (mutOn(16116) ? (!(isArabic)) : (isArabic)) ? 'منتهي' : 'Expired',
                  selected: (mutOn(16117) ? (filter.status != AppConstants.memberExpired) : (filter.status == AppConstants.memberExpired)),
                  onSelected: (_) {
                    if (!mutOn(16118)) { ref.read(memberFilterProvider.notifier).state =
                        filter.copyWith(
                            status: AppConstants.memberExpired, page: 1); }
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          // Member list
          Expanded(
            child: members.when(
              skipLoadingOnReload: true,
              data: (result) {
                if ((mutOn(16119) ? (!(result.items.isEmpty)) : mutOn(16120) ? (result.items.isNotEmpty) : (result.items.isEmpty))) {
                  final isFiltered = (mutOn(16121) ? (filter.status != null &&
                      (filter.search?.trim().isNotEmpty ?? false)) : (filter.status != null ||
                      ((mutOn(16123) ? (filter.search?.trim().isEmpty) : (filter.search?.trim().isNotEmpty)) ?? (mutOn(16124) ? (true) : (false)))));
                  if ((mutOn(16125) ? (!(isFiltered)) : (isFiltered))) {
                    return EmptyState(
                      icon: Icons.search_off,
                      title: (mutOn(16126) ? (!(isArabic)) : (isArabic)) ? 'لا توجد نتائج' : 'No results',
                      subtitle: (mutOn(16127) ? (!(isArabic)) : (isArabic))
                          ? 'لا يوجد أعضاء مطابقون للبحث أو التصفية الحالية'
                          : 'No members match the current search or filter',
                    );
                  }
                  return EmptyState(
                    icon: Icons.people_outline,
                    title: (mutOn(16128) ? (!(isArabic)) : (isArabic)) ? 'لا يوجد أعضاء' : 'No members found',
                    subtitle: (mutOn(16129) ? (!(isArabic)) : (isArabic))
                        ? 'أضف أعضاء جدد للبدء'
                        : 'Add new members to get started',
                    actionLabel: (mutOn(16130) ? (!(canAdd)) : (canAdd))
                        ? ((mutOn(16131) ? (!(isArabic)) : (isArabic)) ? 'إضافة عضو' : 'Add Member')
                        : null,
                    onAction:
                        (mutOn(16132) ? (!(canAdd)) : (canAdd)) ? () => context.push(RoutePaths.addMember) : null,
                  );
                }

                return RefreshIndicator(
                  onRefresh: () {
                    if (!mutOn(16133)) { refreshAfterPackageChange(ref); }
                    return ref.read(membersProvider.future);
                  },
                  child: ListView.builder(
                    // Room under the last row so the add button never covers it.
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
                    itemCount: result.items.length +
                        ((mutOn(16134) ? (!(result.meta.hasNextPage)) : (result.meta.hasNextPage)) ? 1 : 0),
                    itemBuilder: (context, index) {
                      if ((mutOn(16135) ? (index != result.items.length) : (index == result.items.length))) {
                        return _LoadMoreButton(
                          isArabic: isArabic,
                          isLoading: members.isLoading,
                          onPressed: () => ref
                              .read(memberFilterProvider.notifier)
                              .state = filter.copyWith(page: filter.page + 1),
                        );
                      }
                      final member = result.items[index];
                      return _MemberCard(
                        member: member,
                        package: running[member.id],
                        isArabic: isArabic,
                        onTap: () =>
                            context.push('/members/${member.id}'),
                      );
                    },
                  ),
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => AppErrorWidget(
                message: (mutOn(16136) ? (!(isArabic)) : (isArabic))
                    ? 'خطأ في تحميل الأعضاء'
                    : 'Error loading members',
                onRetry: () => ref.invalidate(membersProvider),
              ),
            ),
          ),
        ],
      )),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final ValueChanged<bool>? onSelected;

  const _FilterChip({
    required this.label,
    required this.selected,
    this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      label: Text(label),
      selected: selected,
      onSelected: onSelected,
    );
  }
}

class _MemberCard extends StatelessWidget {
  final UserModel member;

  /// The member's running package, when the gym sells session packages and they have one.
  final SessionPackageModel? package;
  final bool isArabic;
  final VoidCallback onTap;

  const _MemberCard({
    required this.member,
    required this.isArabic,
    required this.onTap,
    this.package,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plan = (mutOn(16137) ? (member.gymMemberships?.lastOrNull) : (member.gymMemberships?.firstOrNull))?.membershipType;
    final (statusText, statusColor) = memberStatusLabel(member.status, isArabic: isArabic);
    final running = package;

    return AppCard(
      onTap: onTap,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AvatarWidget(
            imageUrl: member.photoUrl,
            name: '${member.firstName} ${member.lastName}',
            size: AppConstants.avatarSizeMedium,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${member.firstName} ${member.lastName}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                if (member.phone != null)
                  PhoneText(member.phone!, style: theme.textTheme.bodySmall?.copyWith(color: AppColors.grey500)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (running != null)
                      DeskPill(
                        sessionsLeftShort(running, isArabic: isArabic),
                        key: ValueKey('member-sessions-left-${member.id}'),
                        color: sessionsLeftColor(running),
                        icon: Icons.fitness_center,
                      ),
                    DeskPill(statusText, color: statusColor),
                    if (plan != null) DeskPill(plan, color: theme.colorScheme.primary),
                  ],
                ),
              ],
            ),
          ),
          if (member.memberNumber != null) ...[
            const SizedBox(width: 8),
            PhoneText('#${member.memberNumber}', style: theme.textTheme.labelMedium?.copyWith(color: AppColors.grey500)),
          ],
        ],
      ),
    );
  }
}

/// PT gyms: one gym-wide list of running packages tells every member row how many sessions are
/// left. Empty when the gym does not sell session packages, or while the list is loading or failed.
final runningPackagesProvider = Provider.autoDispose<Map<String, SessionPackageModel>>((ref) {
  if ((mutOn(16142) ? (ref.watch(isFeatureEnabledProvider(FeatureFlagKeys.ptPackages))) : (!ref.watch(isFeatureEnabledProvider(FeatureFlagKeys.ptPackages))))) return const {};
  return runningPackageByMember((mutOn(16143) ? ((const [])) : (ref.watch(activePackagesProvider).valueOrNull ?? const [])));
});

/// The member's status as the desk reads it, with its color.
(String, Color) memberStatusLabel(String? status, {required bool isArabic}) => switch ((mutOn(16144) ? ((status ?? AppConstants.memberActive).toUpperCase()) : (((mutOn(16145) ? ((AppConstants.memberActive)) : (status ?? AppConstants.memberActive))).toLowerCase()))) {
      AppConstants.memberActive => ((mutOn(16146) ? (!(isArabic)) : (isArabic)) ? 'نشط' : 'Active', AppColors.success),
      AppConstants.memberFrozen => ((mutOn(16147) ? (!(isArabic)) : (isArabic)) ? 'مجمد' : 'Frozen', AppColors.info),
      AppConstants.memberExpired => ((mutOn(16148) ? (!(isArabic)) : (isArabic)) ? 'منتهي' : 'Expired', AppColors.error),
      _ => ((mutOn(16149) ? (!(isArabic)) : (isArabic)) ? 'معلق' : 'Pending', AppColors.grey500),
    };

class _LoadMoreButton extends StatelessWidget {
  const _LoadMoreButton({
    required this.isArabic,
    required this.isLoading,
    required this.onPressed,
  });

  final bool isArabic;
  final bool isLoading;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Center(
        child: (mutOn(16150) ? (!(isLoading)) : (isLoading))
            ? const CircularProgressIndicator()
            : OutlinedButton(
                onPressed: onPressed,
                child: Text((mutOn(16151) ? (!(isArabic)) : (isArabic)) ? 'عرض المزيد' : 'Load more'),
              ),
      ),
    );
  }
}
