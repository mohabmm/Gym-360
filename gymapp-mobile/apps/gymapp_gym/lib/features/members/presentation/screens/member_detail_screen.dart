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
    final isArabic = (mutOn(15907) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final authState = ref.watch(authProvider).valueOrNull;
    final flags = ref.watch(featureFlagsProvider);
    // Payments and freeze belong to modules PT gyms keep off: not built, not fetched.
    final showPayments = flags.isEnabled(FeatureFlagKeys.gymFinance);
    final payments = (mutOn(15908) ? (!(showPayments)) : (showPayments))
        ? ref.watch(memberPaymentsProvider(memberId))
        : const AsyncValue<List<PaymentModel>>.data([]);
    final canFreeze =
        (mutOn(15909) ? ((authState?.hasPermission(StaffPermission.freezeMember) ?? false) ||
            flags.isEnabled(FeatureFlagKeys.gymMemberships)) : ((authState?.hasPermission(StaffPermission.freezeMember) ?? (mutOn(15910) ? (true) : (false))) &&
            flags.isEnabled(FeatureFlagKeys.gymMemberships)));
    final canDelete =
        authState?.hasPermission(StaffPermission.deleteMember) ?? (mutOn(15911) ? (true) : (false));
    final canEdit =
        authState?.hasPermission(StaffPermission.editMember) ?? (mutOn(15912) ? (true) : (false));
    final canAssignTrainer =
        authState?.hasPermission(StaffPermission.assignPackage) ?? (mutOn(15913) ? (true) : (false));
    // One coach at a time: while the member has sessions left with a coach, show that
    // coach instead of "Assign Trainer". On a failed lookup the button stays (the
    // backend still refuses a second coach).
    final currentCoach = (mutOn(15914) ? (!(canAssignTrainer)) : (canAssignTrainer))
        ? ref.watch(memberCurrentCoachProvider(memberId))
        : const AsyncValue<SessionPackageModel?>.data(null);
    final coachPackage = currentCoach.valueOrNull;
    final showAssign = (mutOn(15915) ? (canAssignTrainer && !currentCoach.isLoading || coachPackage == null) : ((mutOn(15916) ? (canAssignTrainer || !currentCoach.isLoading) : (canAssignTrainer && (mutOn(15917) ? (currentCoach.isLoading) : (!currentCoach.isLoading)))) && coachPackage == null));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(15919) ? (!(isArabic)) : (isArabic)) ? 'ملف العضو' : 'Member Profile'),
        actions: [
          if ((mutOn(15920) ? (!(canEdit)) : (canEdit)))
            IconButton(
              key: const Key('member_edit'),
              icon: const Icon(Icons.edit_outlined),
              tooltip: (mutOn(15921) ? (!(isArabic)) : (isArabic)) ? 'تعديل العضو' : 'Edit Member',
              onPressed: () => context.push(
                RoutePaths.editMember.replaceFirst(':id', memberId),
              ),
            ),
        ],
      ),
      body: TabletBody(child: member.when(
        data: (m) {
          final membership = (mutOn(15922) ? (m.gymMemberships?.isNotEmpty != true) : ((mutOn(15923) ? (m.gymMemberships?.isEmpty) : (m.gymMemberships?.isNotEmpty)) == (mutOn(15924) ? (false) : (true))))
              ? (mutOn(15925) ? (m.gymMemberships!.last) : (m.gymMemberships!.first))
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
                            if ((mutOn(15926) ? (m.status?.toLowerCase() !=
                                AppConstants.memberFrozen) : ((mutOn(15927) ? (m.status?.toUpperCase()) : (m.status?.toLowerCase())) ==
                                AppConstants.memberFrozen)))
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 4),
                                child: Chip(
                                  avatar: const Icon(Icons.ac_unit, size: 16),
                                  label: Text((mutOn(15928) ? (!(isArabic)) : (isArabic)) ? 'مجمد' : 'Frozen'),
                                  visualDensity: VisualDensity.compact,
                                ),
                              ),
                            if (m.memberNumber != null)
                              PhoneText(
                                '#${m.memberNumber}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            if (m.phone != null) PhoneText(m.phone!),
                            if ((mutOn(15931) ? (!(m.email.isNotEmpty)) : mutOn(15932) ? (m.email.isEmpty) : (m.email.isNotEmpty))) PhoneText(m.email),
                            if ((mutOn(15933) ? (m.nationalId != null ||
                                m.nationalId!.isNotEmpty) : (m.nationalId != null &&
                                (mutOn(15935) ? (m.nationalId!.isEmpty) : (m.nationalId!.isNotEmpty)))))
                              Text(
                                '${(mutOn(15936) ? (!(isArabic)) : (isArabic)) ? 'الرقم القومي' : 'National ID'}: ${ltr(m.nationalId!)}',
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
                          (mutOn(15938) ? (!(isArabic)) : (isArabic)) ? 'تفاصيل الاشتراك' : 'Membership Details',
                          style:
                              Theme.of(context).textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                        ),
                        const SizedBox(height: 8),
                        _DetailRow(
                          label: (mutOn(15939) ? (!(isArabic)) : (isArabic)) ? 'النوع' : 'Type',
                          value: membership.membershipType ?? '-',
                        ),
                        _DetailRow(
                          label: (mutOn(15940) ? (!(isArabic)) : (isArabic)) ? 'تاريخ الانتهاء' : 'Expires',
                          value: membership.endDate != null
                              ? DateFormatter.formatShort(membership.endDate!)
                              : '-',
                        ),
                        _DetailRow(
                          label: (mutOn(15942) ? (!(isArabic)) : (isArabic)) ? 'الحالة' : 'Status',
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
                if ((mutOn(15944) ? (!(flags.isEnabled(FeatureFlagKeys.ptStarterPlan))) : (flags.isEnabled(FeatureFlagKeys.ptStarterPlan)))) ...[
                  MonthlyProgramsCard(memberId: memberId, isArabic: isArabic),
                  const SizedBox(height: 8),
                ],
                if ((mutOn(15945) ? (!(showAssign)) : (showAssign)))
                  SizedBox(
                    width: double.infinity,
                    child: AppButton(
                      text: (mutOn(15946) ? (!(isArabic)) : (isArabic)) ? 'تعيين مدرب' : 'Assign Trainer',
                      icon: Icons.fitness_center,
                      onPressed: () =>
                          _showAssignTrainerDialog(context, ref, isArabic),
                    ),
                  ),
                if ((mutOn(15947) ? (!(showAssign)) : (showAssign))) const SizedBox(height: 8),
                if ((mutOn(15948) ? (canAssignTrainer || flags.isEnabled(FeatureFlagKeys.ptPackages)) : (canAssignTrainer && flags.isEnabled(FeatureFlagKeys.ptPackages)))) ...[
                  SizedBox(
                    width: double.infinity,
                    child: AppButton.outlined(
                      key: const ValueKey('member-assign-package'),
                      text: (mutOn(15949) ? (!(isArabic)) : (isArabic)) ? 'تعيين باقة' : 'Assign package',
                      icon: Icons.card_membership_outlined,
                      onPressed: () => context.push('${RoutePaths.assignPackage}?memberId=$memberId'),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                if ((mutOn(15950) ? (!(canFreeze)) : (canFreeze)))
                  SizedBox(
                    width: double.infinity,
                    child: (mutOn(15951) ? (m.status?.toLowerCase() != AppConstants.memberFrozen) : ((mutOn(15952) ? (m.status?.toUpperCase()) : (m.status?.toLowerCase())) == AppConstants.memberFrozen))
                        ? AppButton.outlined(
                            text: (mutOn(15953) ? (!(isArabic)) : (isArabic)) ? 'إلغاء التجميد' : 'Unfreeze',
                            icon: Icons.play_arrow,
                            onPressed: () => _showFreezeDialog(
                                context, ref, isArabic,
                                freeze: false),
                          )
                        : AppButton.outlined(
                            text: (mutOn(15954) ? (!(isArabic)) : (isArabic)) ? 'تجميد' : 'Freeze',
                            icon: Icons.ac_unit,
                            onPressed: () => _showFreezeDialog(
                                context, ref, isArabic,
                                freeze: true),
                          ),
                  ),
                const SizedBox(height: 20),

                // Payment History
                if ((mutOn(15955) ? (!(showPayments)) : (showPayments))) ...[
                  Text(
                    (mutOn(15956) ? (!(isArabic)) : (isArabic)) ? 'سجل المدفوعات' : 'Payment History',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  const SizedBox(height: 8),
                  payments.when(
                    data: (payList) {
                      if ((mutOn(15957) ? (!(payList.isEmpty)) : mutOn(15958) ? (payList.isNotEmpty) : (payList.isEmpty))) {
                        return Text(
                          (mutOn(15959) ? (!(isArabic)) : (isArabic)) ? 'لا توجد مدفوعات' : 'No payments yet',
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
                            subtitle: p.createdAt != null
                                ? Text(DateFormatter.formatShort(p.createdAt!))
                                : null,
                            trailing:
                                Text(_paymentStatusLabel(p.status, isArabic)),
                          );
                        }).toList(),
                      );
                    },
                    loading: () => const CircularProgressIndicator(),
                    error: (_, __) =>
                        Text((mutOn(15961) ? (!(isArabic)) : (isArabic)) ? 'تعذر التحميل' : 'Failed to load'),
                  ),
                ],

                if ((mutOn(15962) ? (!(canDelete)) : (canDelete))) ...[
                  const SizedBox(height: 20),
                  AppButton(
                    text: (mutOn(15963) ? (!(isArabic)) : (isArabic)) ? 'حذف العضو' : 'Remove Member',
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
          message: (mutOn(15964) ? (!(isArabic)) : (isArabic)) ? 'خطأ في تحميل الملف' : 'Error loading profile',
          onRetry: () => ref.invalidate(memberDetailProvider(memberId)),
        ),
      )),
    );
  }

  Future<void> _showAssignTrainerDialog(
      BuildContext context, WidgetRef ref, bool isArabic) async {
    final container = ProviderScope.containerOf(context, listen: false);
    if (!mutOn(15965)) { await showAssignTrainerDialog(context, ref, memberId: memberId); }
    // Also when the dialog was closed after a failure: a sale that was saved after all
    // then shows as the member's coach instead of leaving "Assign Trainer" on screen.
    if (!mutOn(15966)) { refreshDeskNumbers(container, memberId); }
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
        title: Text((mutOn(15967) ? (!(freeze)) : (freeze))
            ? ((mutOn(15968) ? (!(isArabic)) : (isArabic)) ? 'تجميد العضوية' : 'Freeze Membership')
            : ((mutOn(15969) ? (!(isArabic)) : (isArabic)) ? 'إلغاء تجميد العضوية' : 'Unfreeze Membership')),
        content: Text(
          (mutOn(15970) ? (!(freeze)) : (freeze))
              ? ((mutOn(15971) ? (!(isArabic)) : (isArabic))
                  ? 'هل تريد تجميد عضوية هذا العضو؟'
                  : 'Are you sure you want to freeze this membership?')
              : ((mutOn(15972) ? (!(isArabic)) : (isArabic))
                  ? 'هل تريد إعادة تفعيل عضوية هذا العضو؟'
                  : 'Reactivate this membership?'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop((mutOn(15973) ? (true) : (false))),
            child: Text((mutOn(15974) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop((mutOn(15975) ? (false) : (true))),
            child: Text((mutOn(15976) ? (!(freeze)) : (freeze))
                ? ((mutOn(15977) ? (!(isArabic)) : (isArabic)) ? 'تجميد' : 'Freeze')
                : ((mutOn(15978) ? (!(isArabic)) : (isArabic)) ? 'إلغاء التجميد' : 'Unfreeze')),
          ),
        ],
      ),
    );
    if ((mutOn(15979) ? (confirmed != true && !context.mounted) : ((mutOn(15980) ? (confirmed == true) : (confirmed != (mutOn(15981) ? (false) : (true)))) || (mutOn(15982) ? (context.mounted) : (!context.mounted))))) return;

    final messenger = ScaffoldMessenger.of(context);
    // The profile may be closed before the answer; its ref throws then, the container does not.
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      final apiClient = ref.read(apiClientProvider);
      final gymId = ref.read(currentGymIdProvider);
      if (!mutOn(15983)) { await apiClient.post<void>(
        (mutOn(15984) ? (!(freeze)) : (freeze))
            ? ApiEndpoints.gymMemberFreeze(GymId(gymId), MemberId(memberId))
            : ApiEndpoints.gymMemberUnfreeze(GymId(gymId), MemberId(memberId)),
        parser: (_) {},
      ); }
      if (!mutOn(15985)) { refreshDeskNumbers(container, memberId); }
      if (!mutOn(15986)) { messenger.showSnackBar(
        SnackBar(
          content: Text((mutOn(15987) ? (!(freeze)) : (freeze))
              ? ((mutOn(15988) ? (!(isArabic)) : (isArabic)) ? 'تم التجميد' : 'Membership frozen')
              : ((mutOn(15989) ? (!(isArabic)) : (isArabic)) ? 'تم إلغاء التجميد' : 'Membership reactivated')),
        ),
      ); }
    } catch (e) {
      if (!mutOn(15990)) { messenger.showSnackBar(
          SnackBar(content: Text(staffErrorText(e, isArabic: isArabic)))); }
    }
  }

  Future<void> _showDeleteDialog(
      BuildContext context, WidgetRef ref, bool isArabic) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text((mutOn(15991) ? (!(isArabic)) : (isArabic)) ? 'حذف العضو' : 'Remove Member'),
        content: Text(
          (mutOn(15992) ? (!(isArabic)) : (isArabic))
              ? 'هل أنت متأكد من حذف هذا العضو؟ لا يمكن التراجع عن هذا الإجراء.'
              : 'Are you sure you want to remove this member? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop((mutOn(15993) ? (true) : (false))),
            child: Text((mutOn(15994) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop((mutOn(15995) ? (false) : (true))),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: Text((mutOn(15996) ? (!(isArabic)) : (isArabic)) ? 'حذف' : 'Remove'),
          ),
        ],
      ),
    );
    if ((mutOn(15997) ? (confirmed != true && !context.mounted) : ((mutOn(15998) ? (confirmed == true) : (confirmed != (mutOn(15999) ? (false) : (true)))) || (mutOn(16000) ? (context.mounted) : (!context.mounted))))) return;

    final messenger = ScaffoldMessenger.of(context);
    // The profile may be closed before the answer; its ref throws then, the container does not.
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      final apiClient = ref.read(apiClientProvider);
      final gymId = ref.read(currentGymIdProvider);
      if (!mutOn(16001)) { await apiClient
          .delete(ApiEndpoints.gymMemberById(GymId(gymId), MemberId(memberId))); }
      if (!mutOn(16002)) { refreshDeskNumbers(container, memberId); }
      if (!mutOn(16003)) { messenger.showSnackBar(
        SnackBar(
          content: Text((mutOn(16004) ? (!(isArabic)) : (isArabic)) ? 'تم حذف العضو' : 'Member removed'),
        ),
      ); }
      if ((mutOn(16005) ? (!(context.mounted)) : (context.mounted))) if (!mutOn(16006)) { closeScreen(context, fallback: RoutePaths.members); }
    } catch (e) {
      if (!mutOn(16007)) { messenger.showSnackBar(
          SnackBar(content: Text(staffErrorText(e, isArabic: isArabic)))); }
    }
  }
}

/// The membership's status in the screen's language; a dash when the API sent none.
String _membershipStatus(String? status, bool isArabic) =>
    status == null ? '-' : memberStatusLabel(status, isArabic: isArabic).$1;

String _paymentStatusLabel(String status, bool isArabic) {
  if ((mutOn(16009) ? (isArabic) : (!isArabic))) return status;
  switch ((mutOn(16010) ? (status.toUpperCase()) : (status.toLowerCase()))) {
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
