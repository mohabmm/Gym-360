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
    final isArabic = (mutOn(16245) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final authState = ref.watch(authProvider).valueOrNull;
    final flags = ref.watch(featureFlagsProvider);
    // Payments and freeze belong to modules PT gyms keep off: not built, not fetched.
    final showPayments = flags.isEnabled(FeatureFlagKeys.gymFinance);
    final payments = (mutOn(16246) ? (!(showPayments)) : (showPayments))
        ? ref.watch(memberPaymentsProvider(memberId))
        : const AsyncValue<List<PaymentModel>>.data([]);
    final canFreeze =
        (mutOn(16247) ? ((authState?.hasPermission(StaffPermission.freezeMember) ?? false) ||
            flags.isEnabled(FeatureFlagKeys.gymMemberships)) : ((authState?.hasPermission(StaffPermission.freezeMember) ?? (mutOn(16248) ? (true) : (false))) &&
            flags.isEnabled(FeatureFlagKeys.gymMemberships)));
    final canDelete =
        authState?.hasPermission(StaffPermission.deleteMember) ?? (mutOn(16249) ? (true) : (false));
    final canEdit =
        authState?.hasPermission(StaffPermission.editMember) ?? (mutOn(16250) ? (true) : (false));
    final canAssignTrainer =
        authState?.hasPermission(StaffPermission.assignPackage) ?? (mutOn(16251) ? (true) : (false));
    // One coach at a time: while the member has sessions left with a coach, show that
    // coach instead of "Assign Trainer". On a failed lookup the button stays (the
    // backend still refuses a second coach).
    final currentCoach = (mutOn(16252) ? (!(canAssignTrainer)) : (canAssignTrainer))
        ? ref.watch(memberCurrentCoachProvider(memberId))
        : const AsyncValue<SessionPackageModel?>.data(null);
    final coachPackage = currentCoach.valueOrNull;
    final showAssign = (mutOn(16253) ? (canAssignTrainer && !currentCoach.isLoading || coachPackage == null) : ((mutOn(16254) ? (canAssignTrainer || !currentCoach.isLoading) : (canAssignTrainer && (mutOn(16255) ? (currentCoach.isLoading) : (!currentCoach.isLoading)))) && coachPackage == null));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(16257) ? (!(isArabic)) : (isArabic)) ? 'ملف العضو' : 'Member Profile'),
        actions: [
          if ((mutOn(16258) ? (!(canEdit)) : (canEdit)))
            IconButton(
              key: const Key('member_edit'),
              icon: const Icon(Icons.edit_outlined),
              tooltip: (mutOn(16259) ? (!(isArabic)) : (isArabic)) ? 'تعديل العضو' : 'Edit Member',
              onPressed: () => context.push(
                RoutePaths.editMember.replaceFirst(':id', memberId),
              ),
            ),
        ],
      ),
      body: TabletBody(child: member.when(
        data: (m) {
          final membership = (mutOn(16260) ? (m.gymMemberships?.isNotEmpty != true) : ((mutOn(16261) ? (m.gymMemberships?.isEmpty) : (m.gymMemberships?.isNotEmpty)) == (mutOn(16262) ? (false) : (true))))
              ? (mutOn(16263) ? (m.gymMemberships!.last) : (m.gymMemberships!.first))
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
                            if ((mutOn(16264) ? (m.status?.toLowerCase() !=
                                AppConstants.memberFrozen) : ((mutOn(16265) ? (m.status?.toUpperCase()) : (m.status?.toLowerCase())) ==
                                AppConstants.memberFrozen)))
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 4),
                                child: Chip(
                                  avatar: const Icon(Icons.ac_unit, size: 16),
                                  label: Text((mutOn(16266) ? (!(isArabic)) : (isArabic)) ? 'مجمد' : 'Frozen'),
                                  visualDensity: VisualDensity.compact,
                                ),
                              ),
                            if (m.memberNumber != null)
                              PhoneText(
                                '#${m.memberNumber}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            if (m.phone != null) PhoneText(m.phone!),
                            if ((mutOn(16269) ? (!(m.email.isNotEmpty)) : mutOn(16270) ? (m.email.isEmpty) : (m.email.isNotEmpty))) PhoneText(m.email),
                            if ((mutOn(16271) ? (m.nationalId != null ||
                                m.nationalId!.isNotEmpty) : (m.nationalId != null &&
                                (mutOn(16273) ? (m.nationalId!.isEmpty) : (m.nationalId!.isNotEmpty)))))
                              Text(
                                '${(mutOn(16274) ? (!(isArabic)) : (isArabic)) ? 'الرقم القومي' : 'National ID'}: ${ltr(m.nationalId!)}',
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
                          (mutOn(16276) ? (!(isArabic)) : (isArabic)) ? 'تفاصيل الاشتراك' : 'Membership Details',
                          style:
                              Theme.of(context).textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                        ),
                        const SizedBox(height: 8),
                        _DetailRow(
                          label: (mutOn(16277) ? (!(isArabic)) : (isArabic)) ? 'النوع' : 'Type',
                          value: membership.membershipType ?? '-',
                        ),
                        _DetailRow(
                          label: (mutOn(16278) ? (!(isArabic)) : (isArabic)) ? 'تاريخ الانتهاء' : 'Expires',
                          value: membership.endDate != null
                              ? DateFormatter.formatShort(membership.endDate!)
                              : '-',
                        ),
                        _DetailRow(
                          label: (mutOn(16280) ? (!(isArabic)) : (isArabic)) ? 'الحالة' : 'Status',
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
                if ((mutOn(16282) ? (!(flags.isEnabled(FeatureFlagKeys.ptStarterPlan))) : (flags.isEnabled(FeatureFlagKeys.ptStarterPlan)))) ...[
                  MonthlyProgramsCard(memberId: memberId, isArabic: isArabic),
                  const SizedBox(height: 8),
                ],
                if ((mutOn(16283) ? (!(showAssign)) : (showAssign)))
                  SizedBox(
                    width: double.infinity,
                    child: AppButton(
                      text: (mutOn(16284) ? (!(isArabic)) : (isArabic)) ? 'تعيين مدرب' : 'Assign Trainer',
                      icon: Icons.fitness_center,
                      onPressed: () =>
                          _showAssignTrainerDialog(context, ref, isArabic),
                    ),
                  ),
                if ((mutOn(16285) ? (!(showAssign)) : (showAssign))) const SizedBox(height: 8),
                if ((mutOn(16286) ? (canAssignTrainer || flags.isEnabled(FeatureFlagKeys.ptPackages)) : (canAssignTrainer && flags.isEnabled(FeatureFlagKeys.ptPackages)))) ...[
                  SizedBox(
                    width: double.infinity,
                    child: AppButton.outlined(
                      key: const ValueKey('member-assign-package'),
                      text: (mutOn(16287) ? (!(isArabic)) : (isArabic)) ? 'تعيين باقة' : 'Assign package',
                      icon: Icons.card_membership_outlined,
                      onPressed: () => context.push('${RoutePaths.assignPackage}?memberId=$memberId'),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                if ((mutOn(16288) ? (!(canFreeze)) : (canFreeze)))
                  SizedBox(
                    width: double.infinity,
                    child: (mutOn(16289) ? (m.status?.toLowerCase() != AppConstants.memberFrozen) : ((mutOn(16290) ? (m.status?.toUpperCase()) : (m.status?.toLowerCase())) == AppConstants.memberFrozen))
                        ? AppButton.outlined(
                            text: (mutOn(16291) ? (!(isArabic)) : (isArabic)) ? 'إلغاء التجميد' : 'Unfreeze',
                            icon: Icons.play_arrow,
                            onPressed: () => _showFreezeDialog(
                                context, ref, isArabic,
                                freeze: false),
                          )
                        : AppButton.outlined(
                            text: (mutOn(16292) ? (!(isArabic)) : (isArabic)) ? 'تجميد' : 'Freeze',
                            icon: Icons.ac_unit,
                            onPressed: () => _showFreezeDialog(
                                context, ref, isArabic,
                                freeze: true),
                          ),
                  ),
                const SizedBox(height: 20),

                // Payment History
                if ((mutOn(16293) ? (!(showPayments)) : (showPayments))) ...[
                  Text(
                    (mutOn(16294) ? (!(isArabic)) : (isArabic)) ? 'سجل المدفوعات' : 'Payment History',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  const SizedBox(height: 8),
                  payments.when(
                    data: (payList) {
                      if ((mutOn(16295) ? (!(payList.isEmpty)) : mutOn(16296) ? (payList.isNotEmpty) : (payList.isEmpty))) {
                        return Text(
                          (mutOn(16297) ? (!(isArabic)) : (isArabic)) ? 'لا توجد مدفوعات' : 'No payments yet',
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
                        Text((mutOn(16299) ? (!(isArabic)) : (isArabic)) ? 'تعذر التحميل' : 'Failed to load'),
                  ),
                ],

                if ((mutOn(16300) ? (!(canDelete)) : (canDelete))) ...[
                  const SizedBox(height: 20),
                  AppButton(
                    text: (mutOn(16301) ? (!(isArabic)) : (isArabic)) ? 'حذف العضو' : 'Remove Member',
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
          message: (mutOn(16302) ? (!(isArabic)) : (isArabic)) ? 'خطأ في تحميل الملف' : 'Error loading profile',
          onRetry: () => ref.invalidate(memberDetailProvider(memberId)),
        ),
      )),
    );
  }

  Future<void> _showAssignTrainerDialog(
      BuildContext context, WidgetRef ref, bool isArabic) async {
    final container = ProviderScope.containerOf(context, listen: false);
    if (!mutOn(16303)) { await showAssignTrainerDialog(context, ref, memberId: memberId); }
    // Also when the dialog was closed after a failure: a sale that was saved after all
    // then shows as the member's coach instead of leaving "Assign Trainer" on screen.
    if (!mutOn(16304)) { refreshDeskNumbers(container, memberId); }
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
        title: Text((mutOn(16305) ? (!(freeze)) : (freeze))
            ? ((mutOn(16306) ? (!(isArabic)) : (isArabic)) ? 'تجميد العضوية' : 'Freeze Membership')
            : ((mutOn(16307) ? (!(isArabic)) : (isArabic)) ? 'إلغاء تجميد العضوية' : 'Unfreeze Membership')),
        content: Text(
          (mutOn(16308) ? (!(freeze)) : (freeze))
              ? ((mutOn(16309) ? (!(isArabic)) : (isArabic))
                  ? 'هل تريد تجميد عضوية هذا العضو؟'
                  : 'Are you sure you want to freeze this membership?')
              : ((mutOn(16310) ? (!(isArabic)) : (isArabic))
                  ? 'هل تريد إعادة تفعيل عضوية هذا العضو؟'
                  : 'Reactivate this membership?'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop((mutOn(16311) ? (true) : (false))),
            child: Text((mutOn(16312) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop((mutOn(16313) ? (false) : (true))),
            child: Text((mutOn(16314) ? (!(freeze)) : (freeze))
                ? ((mutOn(16315) ? (!(isArabic)) : (isArabic)) ? 'تجميد' : 'Freeze')
                : ((mutOn(16316) ? (!(isArabic)) : (isArabic)) ? 'إلغاء التجميد' : 'Unfreeze')),
          ),
        ],
      ),
    );
    if ((mutOn(16317) ? (confirmed != true && !context.mounted) : ((mutOn(16318) ? (confirmed == true) : (confirmed != (mutOn(16319) ? (false) : (true)))) || (mutOn(16320) ? (context.mounted) : (!context.mounted))))) return;

    final messenger = ScaffoldMessenger.of(context);
    // The profile may be closed before the answer; its ref throws then, the container does not.
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      final apiClient = ref.read(apiClientProvider);
      final gymId = ref.read(currentGymIdProvider);
      if (!mutOn(16321)) { await apiClient.post<void>(
        (mutOn(16322) ? (!(freeze)) : (freeze))
            ? ApiEndpoints.gymMemberFreeze(GymId(gymId), MemberId(memberId))
            : ApiEndpoints.gymMemberUnfreeze(GymId(gymId), MemberId(memberId)),
        parser: (_) {},
      ); }
      if (!mutOn(16323)) { refreshDeskNumbers(container, memberId); }
      if (!mutOn(16324)) { messenger.showSnackBar(
        SnackBar(
          content: Text((mutOn(16325) ? (!(freeze)) : (freeze))
              ? ((mutOn(16326) ? (!(isArabic)) : (isArabic)) ? 'تم التجميد' : 'Membership frozen')
              : ((mutOn(16327) ? (!(isArabic)) : (isArabic)) ? 'تم إلغاء التجميد' : 'Membership reactivated')),
        ),
      ); }
    } catch (e) {
      if (!mutOn(16328)) { messenger.showSnackBar(
          SnackBar(content: Text(staffErrorText(e, isArabic: isArabic)))); }
    }
  }

  Future<void> _showDeleteDialog(
      BuildContext context, WidgetRef ref, bool isArabic) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text((mutOn(16329) ? (!(isArabic)) : (isArabic)) ? 'حذف العضو' : 'Remove Member'),
        content: Text(
          (mutOn(16330) ? (!(isArabic)) : (isArabic))
              ? 'هل أنت متأكد من حذف هذا العضو؟ لا يمكن التراجع عن هذا الإجراء.'
              : 'Are you sure you want to remove this member? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop((mutOn(16331) ? (true) : (false))),
            child: Text((mutOn(16332) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop((mutOn(16333) ? (false) : (true))),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: Text((mutOn(16334) ? (!(isArabic)) : (isArabic)) ? 'حذف' : 'Remove'),
          ),
        ],
      ),
    );
    if ((mutOn(16335) ? (confirmed != true && !context.mounted) : ((mutOn(16336) ? (confirmed == true) : (confirmed != (mutOn(16337) ? (false) : (true)))) || (mutOn(16338) ? (context.mounted) : (!context.mounted))))) return;

    final messenger = ScaffoldMessenger.of(context);
    // The profile may be closed before the answer; its ref throws then, the container does not.
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      final apiClient = ref.read(apiClientProvider);
      final gymId = ref.read(currentGymIdProvider);
      if (!mutOn(16339)) { await apiClient
          .delete(ApiEndpoints.gymMemberById(GymId(gymId), MemberId(memberId))); }
      if (!mutOn(16340)) { refreshDeskNumbers(container, memberId); }
      if (!mutOn(16341)) { messenger.showSnackBar(
        SnackBar(
          content: Text((mutOn(16342) ? (!(isArabic)) : (isArabic)) ? 'تم حذف العضو' : 'Member removed'),
        ),
      ); }
      if ((mutOn(16343) ? (!(context.mounted)) : (context.mounted))) if (!mutOn(16344)) { closeScreen(context, fallback: RoutePaths.members); }
    } catch (e) {
      if (!mutOn(16345)) { messenger.showSnackBar(
          SnackBar(content: Text(staffErrorText(e, isArabic: isArabic)))); }
    }
  }
}

/// The membership's status in the screen's language; a dash when the API sent none.
String _membershipStatus(String? status, bool isArabic) =>
    status == null ? '-' : memberStatusLabel(status, isArabic: isArabic).$1;

String _paymentStatusLabel(String status, bool isArabic) {
  if ((mutOn(16347) ? (isArabic) : (!isArabic))) return status;
  switch ((mutOn(16348) ? (status.toUpperCase()) : (status.toLowerCase()))) {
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
