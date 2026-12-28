import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/desk_ui.dart';
import '../../../../core/permissions.dart';
import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';
import '../../../../core/router.dart';
import '../providers/members_provider.dart';
import 'member_list_screen.dart' show memberStatusLabel;
import '../widgets/current_coach.dart';
import '../widgets/assign_trainer_form.dart';
import '../widgets/monthly_programs_card.dart';
import '../../../../core/close_screen.dart';
import '../../../../core/desk_refresh.dart';

class MemberDetailScreen extends ConsumerWidget {
  final String memberId;

  const MemberDetailScreen({super.key, required this.memberId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final member = ref.watch(memberDetailProvider(memberId));
    final isArabic = (mutOn(16670) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final authState = ref.watch(authProvider).valueOrNull;
    final flags = ref.watch(featureFlagsProvider);
    // Payments and freeze belong to modules PT gyms keep off: not built, not fetched.
    final showPayments = flags.isEnabled(FeatureFlagKeys.gymFinance);
    final payments = (mutOn(16671) ? (!(showPayments)) : (showPayments))
        ? ref.watch(memberPaymentsProvider(memberId))
        : const AsyncValue<List<PaymentModel>>.data([]);
    final canFreeze =
        (mutOn(16672) ? ((authState?.hasPermission(StaffPermission.freezeMember) ?? false) ||
            flags.isEnabled(FeatureFlagKeys.gymMemberships)) : ((authState?.hasPermission(StaffPermission.freezeMember) ?? (mutOn(16673) ? (true) : (false))) &&
            flags.isEnabled(FeatureFlagKeys.gymMemberships)));
    final canDelete =
        authState?.hasPermission(StaffPermission.deleteMember) ?? (mutOn(16674) ? (true) : (false));
    final canEdit =
        authState?.hasPermission(StaffPermission.editMember) ?? (mutOn(16675) ? (true) : (false));
    final canAssignTrainer =
        authState?.hasPermission(StaffPermission.assignPackage) ?? (mutOn(16676) ? (true) : (false));
    // One coach at a time: while the member has sessions left with a coach, show that
    // coach instead of "Assign Trainer". On a failed lookup the button stays (the
    // backend still refuses a second coach).
    final currentCoach = (mutOn(16677) ? (!(canAssignTrainer)) : (canAssignTrainer))
        ? ref.watch(memberCurrentCoachProvider(memberId))
        : const AsyncValue<SessionPackageModel?>.data(null);
    final coachPackage = currentCoach.valueOrNull;
    final showAssign = (mutOn(16678) ? (canAssignTrainer && !currentCoach.isLoading || coachPackage == null) : ((mutOn(16679) ? (canAssignTrainer || !currentCoach.isLoading) : (canAssignTrainer && (mutOn(16680) ? (currentCoach.isLoading) : (!currentCoach.isLoading)))) && coachPackage == null));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(16682) ? (!(isArabic)) : (isArabic)) ? 'ملف العضو' : 'Member Profile'),
        actions: [
          if ((mutOn(16683) ? (!(canEdit)) : (canEdit)))
            IconButton(
              key: const Key('member_edit'),
              icon: const Icon(Icons.edit_outlined),
              tooltip: (mutOn(16684) ? (!(isArabic)) : (isArabic)) ? 'تعديل العضو' : 'Edit Member',
              onPressed: () => context.push(
                RoutePaths.editMember.replaceFirst(':id', memberId),
              ),
            ),
        ],
      ),
      body: TabletBody(child: member.when(
        data: (m) {
          final membership = (mutOn(16685) ? (m.gymMemberships?.isNotEmpty != true) : ((mutOn(16686) ? (m.gymMemberships?.isEmpty) : (m.gymMemberships?.isNotEmpty)) == (mutOn(16687) ? (false) : (true))))
              ? (mutOn(16688) ? (m.gymMemberships!.last) : (m.gymMemberships!.first))
              : null;
          return RefreshIndicator(
            onRefresh: () async => refreshAfterPackageChange(ref, memberId),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Profile Header
                AppCard(
                  child: Row(
                    children: [
                      AvatarWidget(
                        imageUrl: m.photoUrl,
                        name: '${m.firstName} ${m.lastName}',
                        size: 64,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${m.firstName} ${m.lastName}',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                            if ((mutOn(16689) ? (m.status?.toLowerCase() !=
                                AppConstants.memberFrozen) : ((mutOn(16690) ? (m.status?.toUpperCase()) : (m.status?.toLowerCase())) ==
                                AppConstants.memberFrozen)))
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 4),
                                child: Chip(
                                  avatar: const Icon(Icons.ac_unit, size: 16),
                                  label: Text((mutOn(16691) ? (!(isArabic)) : (isArabic)) ? 'مجمد' : 'Frozen'),
                                  visualDensity: VisualDensity.compact,
                                ),
                              ),
                            if (m.memberNumber != null)
                              PhoneText(
                                '#${m.memberNumber}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            if (m.phone != null) PhoneText(m.phone!),
                            if ((mutOn(16694) ? (!(m.email.isNotEmpty)) : mutOn(16695) ? (m.email.isEmpty) : (m.email.isNotEmpty))) PhoneText(m.email),
                            if ((mutOn(16696) ? (m.nationalId != null ||
                                m.nationalId!.isNotEmpty) : (m.nationalId != null &&
                                (mutOn(16698) ? (m.nationalId!.isEmpty) : (m.nationalId!.isNotEmpty)))))
                              Text(
                                '${(mutOn(16699) ? (!(isArabic)) : (isArabic)) ? 'الرقم القومي' : 'National ID'}: ${ltr(m.nationalId!)}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Membership Details
                if (membership != null)
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          (mutOn(16701) ? (!(isArabic)) : (isArabic)) ? 'تفاصيل الاشتراك' : 'Membership Details',
                          style:
                              Theme.of(context).textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                        ),
                        const SizedBox(height: 8),
                        _DetailRow(
                          label: (mutOn(16702) ? (!(isArabic)) : (isArabic)) ? 'النوع' : 'Type',
                          value: membership.membershipType ?? '-',
                        ),
                        _DetailRow(
                          label: (mutOn(16703) ? (!(isArabic)) : (isArabic)) ? 'تاريخ الانتهاء' : 'Expires',
                          value: membership.endDate != null
                              ? DateFormatter.formatShort(membership.endDate!)
                              : '-',
                        ),
                        _DetailRow(
                          label: (mutOn(16705) ? (!(isArabic)) : (isArabic)) ? 'الحالة' : 'Status',
                          value: _membershipStatus(membership.status, isArabic),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 12),

                // Quick Actions
                if (coachPackage != null) ...[
                  CurrentCoachCard(package: coachPackage, isArabic: isArabic),
                  const SizedBox(height: 8),
                ],
                // pt.starter_plan: the desk opens the coach's monthly programs for this member.
                if ((mutOn(16707) ? (!(flags.isEnabled(FeatureFlagKeys.ptStarterPlan))) : (flags.isEnabled(FeatureFlagKeys.ptStarterPlan)))) ...[
                  MonthlyProgramsCard(memberId: memberId, isArabic: isArabic),
                  const SizedBox(height: 8),
                ],
                if ((mutOn(16708) ? (!(showAssign)) : (showAssign)))
                  SizedBox(
                    width: double.infinity,
                    child: AppButton(
                      text: (mutOn(16709) ? (!(isArabic)) : (isArabic)) ? 'تعيين مدرب' : 'Assign Trainer',
                      icon: Icons.fitness_center,
                      onPressed: () =>
                          _showAssignTrainerDialog(context, ref, isArabic),
                    ),
                  ),
                if ((mutOn(16710) ? (!(showAssign)) : (showAssign))) const SizedBox(height: 8),
                if ((mutOn(16711) ? (canAssignTrainer || flags.isEnabled(FeatureFlagKeys.ptPackages)) : (canAssignTrainer && flags.isEnabled(FeatureFlagKeys.ptPackages)))) ...[
                  SizedBox(
                    width: double.infinity,
                    child: AppButton.outlined(
                      key: const ValueKey('member-assign-package'),
                      text: (mutOn(16712) ? (!(isArabic)) : (isArabic)) ? 'تعيين باقة' : 'Assign package',
                      icon: Icons.card_membership_outlined,
                      onPressed: () => context.push('${RoutePaths.assignPackage}?memberId=$memberId'),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                if ((mutOn(16713) ? (!(canFreeze)) : (canFreeze)))
                  SizedBox(
                    width: double.infinity,
                    child: (mutOn(16714) ? (m.status?.toLowerCase() != AppConstants.memberFrozen) : ((mutOn(16715) ? (m.status?.toUpperCase()) : (m.status?.toLowerCase())) == AppConstants.memberFrozen))
                        ? AppButton.outlined(
                            text: (mutOn(16716) ? (!(isArabic)) : (isArabic)) ? 'إلغاء التجميد' : 'Unfreeze',
                            icon: Icons.play_arrow,
                            onPressed: () => _showFreezeDialog(
                                context, ref, isArabic,
                                freeze: false),
                          )
                        : AppButton.outlined(
                            text: (mutOn(16717) ? (!(isArabic)) : (isArabic)) ? 'تجميد' : 'Freeze',
                            icon: Icons.ac_unit,
                            onPressed: () => _showFreezeDialog(
                                context, ref, isArabic,
                                freeze: true),
                          ),
                  ),
                const SizedBox(height: 20),

                // Payment History
                if ((mutOn(16718) ? (!(showPayments)) : (showPayments))) ...[
                  Text(
                    (mutOn(16719) ? (!(isArabic)) : (isArabic)) ? 'سجل المدفوعات' : 'Payment History',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  const SizedBox(height: 8),
                  payments.when(
                    data: (payList) {
                      if ((mutOn(16720) ? (!(payList.isEmpty)) : mutOn(16721) ? (payList.isNotEmpty) : (payList.isEmpty))) {
                        return Text(
                          (mutOn(16722) ? (!(isArabic)) : (isArabic)) ? 'لا توجد مدفوعات' : 'No payments yet',
                          style: Theme.of(context).textTheme.bodyMedium,
                        );
                      }
                      return Column(
                        children: payList.map((p) {
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.receipt),
                            title: Text(
                              NumberFormatter.formatCurrency(Egp(p.amount)),
                            ),
                            subtitle: p.day != null
                                ? Text(DateFormatter.formatShort(p.day!))
                                : null,
                            trailing:
                                Text(_paymentStatusLabel(p.status, isArabic)),
                          );
                        }).toList(),
                      );
                    },
                    loading: () => const CircularProgressIndicator(),
                    error: (_, __) =>
                        Text((mutOn(16724) ? (!(isArabic)) : (isArabic)) ? 'تعذر التحميل' : 'Failed to load'),
                  ),
                ],

                if ((mutOn(16725) ? (!(canDelete)) : (canDelete))) ...[
                  const SizedBox(height: 20),
                  AppButton(
                    text: (mutOn(16726) ? (!(isArabic)) : (isArabic)) ? 'حذف العضو' : 'Remove Member',
                    backgroundColor: AppColors.error,
                    onPressed: () => _showDeleteDialog(context, ref, isArabic),
                  ),
                ],
              ],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => AppErrorWidget(
          message: (mutOn(16727) ? (!(isArabic)) : (isArabic)) ? 'خطأ في تحميل الملف' : 'Error loading profile',
          onRetry: () => ref.invalidate(memberDetailProvider(memberId)),
        ),
      )),
    );
  }

  Future<void> _showAssignTrainerDialog(
      BuildContext context, WidgetRef ref, bool isArabic) async {
    final container = ProviderScope.containerOf(context, listen: false);
    if (!mutOn(16728)) { await showAssignTrainerDialog(context, ref, memberId: memberId); }
    // Also when the dialog was closed after a failure: a sale that was saved after all
    // then shows as the member's coach instead of leaving "Assign Trainer" on screen.
    if (!mutOn(16729)) { refreshDeskNumbers(container, memberId); }
  }

  Future<void> _showFreezeDialog(
    BuildContext context,
    WidgetRef ref,
    bool isArabic, {
    required bool freeze,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text((mutOn(16730) ? (!(freeze)) : (freeze))
            ? ((mutOn(16731) ? (!(isArabic)) : (isArabic)) ? 'تجميد العضوية' : 'Freeze Membership')
            : ((mutOn(16732) ? (!(isArabic)) : (isArabic)) ? 'إلغاء تجميد العضوية' : 'Unfreeze Membership')),
        content: Text(
          (mutOn(16733) ? (!(freeze)) : (freeze))
              ? ((mutOn(16734) ? (!(isArabic)) : (isArabic))
                  ? 'هل تريد تجميد عضوية هذا العضو؟'
                  : 'Are you sure you want to freeze this membership?')
              : ((mutOn(16735) ? (!(isArabic)) : (isArabic))
                  ? 'هل تريد إعادة تفعيل عضوية هذا العضو؟'
                  : 'Reactivate this membership?'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop((mutOn(16736) ? (true) : (false))),
            child: Text((mutOn(16737) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop((mutOn(16738) ? (false) : (true))),
            child: Text((mutOn(16739) ? (!(freeze)) : (freeze))
                ? ((mutOn(16740) ? (!(isArabic)) : (isArabic)) ? 'تجميد' : 'Freeze')
                : ((mutOn(16741) ? (!(isArabic)) : (isArabic)) ? 'إلغاء التجميد' : 'Unfreeze')),
          ),
        ],
      ),
    );
    if ((mutOn(16742) ? (confirmed != true && !context.mounted) : ((mutOn(16743) ? (confirmed == true) : (confirmed != (mutOn(16744) ? (false) : (true)))) || (mutOn(16745) ? (context.mounted) : (!context.mounted))))) return;

    final messenger = ScaffoldMessenger.of(context);
    // The profile may be closed before the answer; its ref throws then, the container does not.
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      final apiClient = ref.read(apiClientProvider);
      final gymId = ref.read(currentGymIdProvider);
      if (!mutOn(16746)) { await apiClient.post<void>(
        (mutOn(16747) ? (!(freeze)) : (freeze))
            ? ApiEndpoints.gymMemberFreeze(GymId(gymId), MemberId(memberId))
            : ApiEndpoints.gymMemberUnfreeze(GymId(gymId), MemberId(memberId)),
        parser: (_) {},
      ); }
      if (!mutOn(16748)) { refreshDeskNumbers(container, memberId); }
      if (!mutOn(16749)) { messenger.showSnackBar(
        SnackBar(
          content: Text((mutOn(16750) ? (!(freeze)) : (freeze))
              ? ((mutOn(16751) ? (!(isArabic)) : (isArabic)) ? 'تم التجميد' : 'Membership frozen')
              : ((mutOn(16752) ? (!(isArabic)) : (isArabic)) ? 'تم إلغاء التجميد' : 'Membership reactivated')),
        ),
      ); }
    } catch (e) {
      if (!mutOn(16753)) { messenger.showSnackBar(
          SnackBar(content: Text(staffErrorText(e, isArabic: isArabic)))); }
    }
  }

  Future<void> _showDeleteDialog(
      BuildContext context, WidgetRef ref, bool isArabic) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text((mutOn(16754) ? (!(isArabic)) : (isArabic)) ? 'حذف العضو' : 'Remove Member'),
        content: Text(
          (mutOn(16755) ? (!(isArabic)) : (isArabic))
              ? 'هل أنت متأكد من حذف هذا العضو؟ لا يمكن التراجع عن هذا الإجراء.'
              : 'Are you sure you want to remove this member? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop((mutOn(16756) ? (true) : (false))),
            child: Text((mutOn(16757) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop((mutOn(16758) ? (false) : (true))),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: Text((mutOn(16759) ? (!(isArabic)) : (isArabic)) ? 'حذف' : 'Remove'),
          ),
        ],
      ),
    );
    if ((mutOn(16760) ? (confirmed != true && !context.mounted) : ((mutOn(16761) ? (confirmed == true) : (confirmed != (mutOn(16762) ? (false) : (true)))) || (mutOn(16763) ? (context.mounted) : (!context.mounted))))) return;

    final messenger = ScaffoldMessenger.of(context);
    // The profile may be closed before the answer; its ref throws then, the container does not.
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      final apiClient = ref.read(apiClientProvider);
      final gymId = ref.read(currentGymIdProvider);
      if (!mutOn(16764)) { await apiClient
          .delete(ApiEndpoints.gymMemberById(GymId(gymId), MemberId(memberId))); }
      if (!mutOn(16765)) { refreshDeskNumbers(container, memberId); }
      if (!mutOn(16766)) { messenger.showSnackBar(
        SnackBar(
          content: Text((mutOn(16767) ? (!(isArabic)) : (isArabic)) ? 'تم حذف العضو' : 'Member removed'),
        ),
      ); }
      if ((mutOn(16768) ? (!(context.mounted)) : (context.mounted))) if (!mutOn(16769)) { closeScreen(context, fallback: RoutePaths.members); }
    } catch (e) {
      if (!mutOn(16770)) { messenger.showSnackBar(
          SnackBar(content: Text(staffErrorText(e, isArabic: isArabic)))); }
    }
  }
}

/// The membership's status in the screen's language; a dash when the API sent none.
String _membershipStatus(String? status, bool isArabic) =>
    status == null ? '-' : memberStatusLabel(status, isArabic: isArabic).$1;

String _paymentStatusLabel(String status, bool isArabic) {
  if ((mutOn(16772) ? (isArabic) : (!isArabic))) return status;
  switch ((mutOn(16773) ? (status.toUpperCase()) : (status.toLowerCase()))) {
    case 'completed':
    case 'succeeded':
    case 'paid':
      return 'مكتمل';
    case 'pending':
      return 'قيد الانتظار';
    case 'failed':
      return 'فشل';
    case 'refunded':
      return 'مسترد';
    case 'voided':
    case 'void':
      return 'ملغي';
    default:
      return status;
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(width: 12),
          // A long plan name wraps under itself instead of pushing off the screen.
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
