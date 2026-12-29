import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/desk_ui.dart';
import '../../../../core/desk_refresh.dart';
import '../../../../core/permissions.dart';
import '../../../../core/providers.dart';
import '../../../../core/router.dart';
import '../../../billing/presentation/package_money.dart';
import '../../../billing/presentation/providers/billing_provider.dart';
import '../providers/members_provider.dart';
import '../widgets/current_coach.dart';
import '../widgets/deleted_account.dart';
import '../widgets/members_by_package.dart';

class MemberListScreen extends ConsumerStatefulWidget {
  const MemberListScreen({super.key});

  @override
  ConsumerState<MemberListScreen> createState() => _MemberListScreenState();
}

class _MemberListScreenState extends ConsumerState<MemberListScreen> {
  final _searchController = TextEditingController();
  final _debouncer = Debouncer(milliseconds: 400);

  /// The short list the desk asked for, in place of all the members.
  PackageList? _packages;

  void _showPackages(PackageList list) {
    _searchController.clear();
    ref.read(memberFilterProvider.notifier).state = const MemberFilter();
    setState(() => _packages = list);
  }

  void _showStatus(String? status) {
    final current = ref.read(memberFilterProvider.notifier);
    current.state = current.state.withStatus(status);
    setState(() => _packages = null);
  }

  @override
  void initState() {
    super.initState();
    // The box starts from the search in force, so the box and the list always agree.
    _searchController.text = ref.read(memberFilterProvider).search ?? '';
  }

  @override
  void dispose() {
    _debouncer.dispose();
    _searchController.dispose();
    super.dispose();
  }

  /// Applies the typed search once typing pauses. The filter is read at that moment, not
  /// when typing began, so a status chip tapped in between is kept.
  void _search(String value) => _debouncer.run(() {
        if (!mounted) return;
        // Whoever is looked up may be in neither short list: a search is in all the members.
        if (value.trim().isNotEmpty) setState(() => _packages = null);
        final current = ref.read(memberFilterProvider.notifier);
        current.state = current.state.copyWith(search: value, page: 1);
      });

  @override
  Widget build(BuildContext context) {
    final members = ref.watch(membersProvider);
    final filter = ref.watch(memberFilterProvider);
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final authState = ref.watch(authProvider).valueOrNull;
    final canAdd = authState?.hasPermission(StaffPermission.addMember) ?? false;
    final running = ref.watch(runningPackagesProvider);
    final owed = ref.watch(owedByMemberProvider);
    final hasMemberships = ref.watch(isFeatureEnabledProvider(FeatureFlagKeys.gymMemberships));

    return Scaffold(
      appBar: AppBar(
        title: Text(isArabic ? 'الأعضاء' : 'Members'),
      ),
      floatingActionButton: canAdd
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
              hint: isArabic
                  ? 'بحث بالاسم أو الهاتف أو البريد'
                  : 'Search by name, phone, or email',
              prefixIcon: const Icon(Icons.search),
              onChanged: _search,
            ),
          ),

          _Filters(chosen: _packages, onPackages: _showPackages, onStatus: _showStatus),
          const SizedBox(height: 8),

          // Member list
          Expanded(
            child: _packages != null ? MembersByPackage(_packages!) : members.when(
              skipError: true,
              skipLoadingOnReload: true,
              data: (result) {
                if (result.items.isEmpty) {
                  final isFiltered = filter.status != null ||
                      (filter.search?.trim().isNotEmpty ?? false);
                  if (isFiltered) {
                    return EmptyState(
                      icon: Icons.search_off,
                      title: isArabic ? 'لا توجد نتائج' : 'No results',
                      subtitle: isArabic
                          ? 'لا يوجد أعضاء مطابقون للبحث أو التصفية الحالية'
                          : 'No members match the current search or filter',
                    );
                  }
                  return EmptyState(
                    icon: Icons.people_outline,
                    title: isArabic ? 'لا يوجد أعضاء' : 'No members found',
                    subtitle: isArabic
                        ? 'أضف أعضاء جدد للبدء'
                        : 'Add new members to get started',
                    actionLabel: canAdd
                        ? (isArabic ? 'إضافة عضو' : 'Add Member')
                        : null,
                    onAction:
                        canAdd ? () => context.push(RoutePaths.addMember) : null,
                  );
                }

                return RefreshIndicator(
                  onRefresh: () {
                    refreshAfterPackageChange(ref);
                    return ref.read(membersProvider.future);
                  },
                  child: ListView.builder(
                    // Room under the last row so the add button never covers it.
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
                    itemCount: result.items.length +
                        (result.meta.hasNextPage ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == result.items.length) {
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
                        owed: owed[member.id] ?? 0,
                        showStatus: hasMemberships || (member.status ?? AppConstants.memberActive).toLowerCase() != AppConstants.memberActive,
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
                message: isArabic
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

/// All the members, then the ones the desk should talk to. «نشط» and «مجمد» are about the gym's own
/// membership: in a gym that sells only sessions everybody is active and nobody is ever frozen.
class _Filters extends ConsumerWidget {
  final PackageList? chosen;
  final ValueChanged<PackageList> onPackages;
  final ValueChanged<String?> onStatus;

  const _Filters({required this.chosen, required this.onPackages, required this.onStatus});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final status = ref.watch(memberFilterProvider).status;
    bool on(String flag) => ref.watch(isFeatureEnabledProvider(flag));
    Widget chip(String label, {required bool selected, required VoidCallback onTap}) => Padding(
          padding: const EdgeInsetsDirectional.only(end: 8),
          child: FilterChip(label: Text(label), selected: selected, onSelected: (_) => onTap()),
        );
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(children: [
          chip(isArabic ? 'الكل' : 'All', selected: chosen == null && status == null, onTap: () => onStatus(null)),
          if (on(FeatureFlagKeys.ptPackages))
            for (final list in PackageList.values)
              chip(list.label(isArabic: isArabic), selected: chosen == list, onTap: () => onPackages(list)),
          if (on(FeatureFlagKeys.gymMemberships))
            for (final state in const [AppConstants.memberActive, AppConstants.memberFrozen])
              chip(
                memberStatusLabel(state, isArabic: isArabic).$1,
                selected: chosen == null && status == state,
                onTap: () => onStatus(state),
              ),
        ]),
      ),
    );
  }
}

class _MemberCard extends StatelessWidget {
  final UserModel member;

  /// The member's running package, when the gym sells session packages and they have one.
  final SessionPackageModel? package;

  /// What is still to be paid on all their packages.
  final double owed;

  /// Whether the state is worth a mark: always where the gym sells its own membership, otherwise only
  /// when it is not «نشط», which everybody is.
  final bool showStatus;
  final bool isArabic;
  final VoidCallback onTap;

  const _MemberCard({
    required this.member,
    required this.isArabic,
    required this.onTap,
    required this.owed,
    required this.showStatus,
    this.package,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plan = member.gymMemberships?.firstOrNull?.membershipType;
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
                    if (owed > 0)
                      DeskPill(
                        isArabic ? 'لسه ${moneyText(owed, isArabic: true)}' : 'Owes ${moneyText(owed, isArabic: false)}',
                        key: ValueKey('member-owes-${member.id}'),
                        color: AppColors.warning,
                        icon: Icons.payments_outlined,
                      ),
                    if (showStatus) DeskPill(statusText, color: statusColor),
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
  if (!ref.watch(isFeatureEnabledProvider(FeatureFlagKeys.ptPackages))) return const {};
  return runningPackageByMember(ref.watch(activePackagesProvider).valueOrNull ?? const []);
});

/// What each member still owes on packages. Empty while the list is loading or failed.
final owedByMemberProvider = Provider.autoDispose<Map<String, double>>((ref) {
  if (!ref.watch(isFeatureEnabledProvider(FeatureFlagKeys.ptPackages))) return const {};
  final owed = <String, double>{};
  for (final p in ref.watch(owedPackagesProvider).valueOrNull ?? const <SessionPackageModel>[]) {
    owed.update(p.memberId, (sum) => sum + p.leftToPay, ifAbsent: () => p.leftToPay);
  }
  return owed;
});

/// The member's status as the desk reads it, with its color.
(String, Color) memberStatusLabel(String? status, {required bool isArabic}) => switch ((status ?? AppConstants.memberActive).toLowerCase()) {
      AppConstants.memberActive => (isArabic ? 'نشط' : 'Active', AppColors.success),
      AppConstants.memberFrozen => (isArabic ? 'مجمد' : 'Frozen', AppColors.info),
      AppConstants.memberExpired => (isArabic ? 'منتهي' : 'Expired', AppColors.error),
      deletedAccountStatus => (isArabic ? 'الحساب اتمسح' : 'Account deleted', AppColors.grey500),
      _ => (isArabic ? 'معلق' : 'Pending', AppColors.grey500),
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
        child: isLoading
            ? const CircularProgressIndicator()
            : OutlinedButton(
                onPressed: onPressed,
                child: Text(isArabic ? 'عرض المزيد' : 'Load more'),
              ),
      ),
    );
  }
}
