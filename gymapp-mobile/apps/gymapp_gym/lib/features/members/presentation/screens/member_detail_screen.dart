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
    final isArabic = (mutOn(15994) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final authState = ref.watch(authProvider).valueOrNull;
    final flags = ref.watch(featureFlagsProvider);
    // Payments and freeze belong to modules PT gyms keep off: not built, not fetched.
    final showPayments = flags.isEnabled(FeatureFlagKeys.gymFinance);
    final payments = (mutOn(15995) ? (!(showPayments)) : (showPayments))
        ? ref.watch(memberPaymentsProvider(memberId))
        : const AsyncValue<List<PaymentModel>>.data([]);
    final canFreeze =
        (mutOn(15996) ? ((authState?.hasPermission(StaffPermission.freezeMember) ?? false) ||
            flags.isEnabled(FeatureFlagKeys.gymMemberships)) : ((authState?.hasPermission(StaffPermission.freezeMember) ?? (mutOn(15997) ? (true) : (false))) &&
            flags.isEnabled(FeatureFlagKeys.gymMemberships)));
    final canDelete =
        authState?.hasPermission(StaffPermission.deleteMember) ?? (mutOn(15998) ? (true) : (false));
    final canEdit =
        authState?.hasPermission(StaffPermission.editMember) ?? (mutOn(15999) ? (true) : (false));
    final canAssignTrainer =
        authState?.hasPermission(StaffPermission.assignPackage) ?? (mutOn(16000) ? (true) : (false));
    // One coach at a time: while the member has sessions left with a coach, show that
    // coach instead of "Assign Trainer". On a failed lookup the button stays (the
    // backend still refuses a second coach).
    final currentCoach = (mutOn(16001) ? (!(canAssignTrainer)) : (canAssignTrainer))
        ? ref.watch(memberCurrentCoachProvider(memberId))
        : const AsyncValue<SessionPackageModel?>.data(null);
    final coachPackage = currentCoach.valueOrNull;
    final showAssign = (mutOn(16002) ? (canAssignTrainer && !currentCoach.isLoading || coachPackage == null) : ((mutOn(16003) ? (canAssignTrainer || !currentCoach.isLoading) : (canAssignTrainer && (mutOn(16004) ? (currentCoach.isLoading) : (!currentCoach.isLoading)))) && coachPackage == null));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(16006) ? (!(isArabic)) : (isArabic)) ? 'ملف العضو' : 'Member Profile'),
        actions: [
          if ((mutOn(16007) ? (!(canEdit)) : (canEdit)))
            IconButton(
              key: const Key('member_edit'),
              icon: const Icon(Icons.edit_outlined),
              tooltip: (mutOn(16008) ? (!(isArabic)) : (isArabic)) ? 'تعديل العضو' : 'Edit Member',
              onPressed: () => context.push(
                RoutePaths.editMember.replaceFirst(':id', memberId),
              ),
            ),
        ],
      ),
      body: TabletBody(child: member.when(
        data: (m) {
          final membership = (mutOn(16009) ? (m.gymMemberships?.isNotEmpty != true) : ((mutOn(16010) ? (m.gymMemberships?.isEmpty) : (m.gymMemberships?.isNotEmpty)) == (mutOn(16011) ? (false) : (true))))
              ? (mutOn(16012) ? (m.gymMemberships!.last) : (m.gymMemberships!.first))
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
                            if ((mutOn(16013) ? (m.status?.toLowerCase() !=
                                AppConstants.memberFrozen) : ((mutOn(16014) ? (m.status?.toUpperCase()) : (m.status?.toLowerCase())) ==
                                AppConstants.memberFrozen)))
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 4),
                                child: Chip(
                                  avatar: const Icon(Icons.ac_unit, size: 16),
                                  label: Text((mutOn(16015) ? (!(isArabic)) : (isArabic)) ? 'مجمد' : 'Frozen'),
                                  visualDensity: VisualDensity.compact,
                                ),
                              ),
                            if (m.memberNumber != null)
                              PhoneText(
                                '#${m.memberNumber}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            if (m.phone != null) PhoneText(m.phone!),
                            if ((mutOn(16018) ? (!(m.email.isNotEmpty)) : mutOn(16019) ? (m.email.isEmpty) : (m.email.isNotEmpty))) PhoneText(m.email),
                            if ((mutOn(16020) ? (m.nationalId != null ||
                                m.nationalId!.isNotEmpty) : (m.nationalId != null &&
                                (mutOn(16022) ? (m.nationalId!.isEmpty) : (m.nationalId!.isNotEmpty)))))
                              Text(
                                '${(mutOn(16023) ? (!(isArabic)) : (isArabic)) ? 'الرقم القومي' : 'National ID'}: ${ltr(m.nationalId!)}',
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
                          (mutOn(16025) ? (!(isArabic)) : (isArabic)) ? 'تفاصيل الاشتراك' : 'Membership Details',
                          style:
                              Theme.of(context).textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                        ),
                        const SizedBox(height: 8),
                        _DetailRow(
                          label: (mutOn(16026) ? (!(isArabic)) : (isArabic)) ? 'النوع' : 'Type',
                          value: membership.membershipType ?? '-',
                        ),
                        _DetailRow(
                          label: (mutOn(16027) ? (!(isArabic)) : (isArabic)) ? 'تاريخ الانتهاء' : 'Expires',
                          value: membership.endDate != null
                              ? DateFormatter.formatShort(membership.endDate!)
                              : '-',
                        ),
                        _DetailRow(
                          label: (mutOn(16029) ? (!(isArabic)) : (isArabic)) ? 'الحالة' : 'Status',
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
                if ((mutOn(16031) ? (!(flags.isEnabled(FeatureFlagKeys.ptStarterPlan))) : (flags.isEnabled(FeatureFlagKeys.ptStarterPlan)))) ...[
                  MonthlyProgramsCard(memberId: memberId, isArabic: isArabic),
                  const SizedBox(height: 8),
                ],
                if ((mutOn(16032) ? (!(showAssign)) : (showAssign)))
                  SizedBox(
                    width: double.infinity,
                    child: AppButton(
                      text: (mutOn(16033) ? (!(isArabic)) : (isArabic)) ? 'تعيين مدرب' : 'Assign Trainer',
                      icon: Icons.fitness_center,
                      onPressed: () =>
                          _showAssignTrainerDialog(context, ref, isArabic),
                    ),
                  ),
                if ((mutOn(16034) ? (!(showAssign)) : (showAssign))) const SizedBox(height: 8),
                if ((mutOn(16035) ? (canAssignTrainer || flags.isEnabled(FeatureFlagKeys.ptPackages)) : (canAssignTrainer && flags.isEnabled(FeatureFlagKeys.ptPackages)))) ...[
                  SizedBox(
                    width: double.infinity,
                    child: AppButton.outlined(
                      key: const ValueKey('member-assign-package'),
                      text: (mutOn(16036) ? (!(isArabic)) : (isArabic)) ? 'تعيين باقة' : 'Assign package',
                      icon: Icons.card_membership_outlined,
                      onPressed: () => context.push('${RoutePaths.assignPackage}?memberId=$memberId'),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                if ((mutOn(16037) ? (!(canFreeze)) : (canFreeze)))
                  SizedBox(
                    width: double.infinity,
                    child: (mutOn(16038) ? (m.status?.toLowerCase() != AppConstants.memberFrozen) : ((mutOn(16039) ? (m.status?.toUpperCase()) : (m.status?.toLowerCase())) == AppConstants.memberFrozen))
                        ? AppButton.outlined(
                            text: (mutOn(16040) ? (!(isArabic)) : (isArabic)) ? 'إلغاء التجميد' : 'Unfreeze',
                            icon: Icons.play_arrow,
                            onPressed: () => _showFreezeDialog(
                                context, ref, isArabic,
                                freeze: false),
                          )
                        : AppButton.outlined(
                            text: (mutOn(16041) ? (!(isArabic)) : (isArabic)) ? 'تجميد' : 'Freeze',
                            icon: Icons.ac_unit,
                            onPressed: () => _showFreezeDialog(
                                context, ref, isArabic,
                                freeze: true),
                          ),
                  ),
                const SizedBox(height: 20),

                // Payment History
                if ((mutOn(16042) ? (!(showPayments)) : (showPayments))) ...[
                  Text(
                    (mutOn(16043) ? (!(isArabic)) : (isArabic)) ? 'سجل المدفوعات' : 'Payment History',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  const SizedBox(height: 8),
                  payments.when(
                    data: (payList) {
                      if ((mutOn(16044) ? (!(payList.isEmpty)) : mutOn(16045) ? (payList.isNotEmpty) : (payList.isEmpty))) {
                        return Text(
                          (mutOn(16046) ? (!(isArabic)) : (isArabic)) ? 'لا توجد مدفوعات' : 'No payments yet',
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
                        Text((mutOn(16048) ? (!(isArabic)) : (isArabic)) ? 'تعذر التحميل' : 'Failed to load'),
                  ),
                ],

                if ((mutOn(16049) ? (!(canDelete)) : (canDelete))) ...[
                  const SizedBox(height: 20),
                  AppButton(
                    text: (mutOn(16050) ? (!(isArabic)) : (isArabic)) ? 'حذف العضو' : 'Remove Member',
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
          message: (mutOn(16051) ? (!(isArabic)) : (isArabic)) ? 'خطأ في تحميل الملف' : 'Error loading profile',
          onRetry: () => ref.invalidate(memberDetailProvider(memberId)),
        ),
      )),
    );
  }

  Future<void> _showAssignTrainerDialog(
      BuildContext context, WidgetRef ref, bool isArabic) async {
    final container = ProviderScope.containerOf(context, listen: false);
    if (!mutOn(16052)) { await showAssignTrainerDialog(context, ref, memberId: memberId); }
    // Also when the dialog was closed after a failure: a sale that was saved after all
    // then shows as the member's coach instead of leaving "Assign Trainer" on screen.
    if (!mutOn(16053)) { refreshDeskNumbers(container, memberId); }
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
        title: Text((mutOn(16054) ? (!(freeze)) : (freeze))
            ? ((mutOn(16055) ? (!(isArabic)) : (isArabic)) ? 'تجميد العضوية' : 'Freeze Membership')
            : ((mutOn(16056) ? (!(isArabic)) : (isArabic)) ? 'إلغاء تجميد العضوية' : 'Unfreeze Membership')),
        content: Text(
          (mutOn(16057) ? (!(freeze)) : (freeze))
              ? ((mutOn(16058) ? (!(isArabic)) : (isArabic))
                  ? 'هل تريد تجميد عضوية هذا العضو؟'
                  : 'Are you sure you want to freeze this membership?')
              : ((mutOn(16059) ? (!(isArabic)) : (isArabic))
                  ? 'هل تريد إعادة تفعيل عضوية هذا العضو؟'
                  : 'Reactivate this membership?'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop((mutOn(16060) ? (true) : (false))),
            child: Text((mutOn(16061) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop((mutOn(16062) ? (false) : (true))),
            child: Text((mutOn(16063) ? (!(freeze)) : (freeze))
                ? ((mutOn(16064) ? (!(isArabic)) : (isArabic)) ? 'تجميد' : 'Freeze')
                : ((mutOn(16065) ? (!(isArabic)) : (isArabic)) ? 'إلغاء التجميد' : 'Unfreeze')),
          ),
        ],
      ),
    );
    if ((mutOn(16066) ? (confirmed != true && !context.mounted) : ((mutOn(16067) ? (confirmed == true) : (confirmed != (mutOn(16068) ? (false) : (true)))) || (mutOn(16069) ? (context.mounted) : (!context.mounted))))) return;

    final messenger = ScaffoldMessenger.of(context);
    // The profile may be closed before the answer; its ref throws then, the container does not.
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      final apiClient = ref.read(apiClientProvider);
      final gymId = ref.read(currentGymIdProvider);
      if (!mutOn(16070)) { await apiClient.post<void>(
        (mutOn(16071) ? (!(freeze)) : (freeze))
            ? ApiEndpoints.gymMemberFreeze(GymId(gymId), MemberId(memberId))
            : ApiEndpoints.gymMemberUnfreeze(GymId(gymId), MemberId(memberId)),
        parser: (_) {},
      ); }
      if (!mutOn(16072)) { refreshDeskNumbers(container, memberId); }
      if (!mutOn(16073)) { messenger.showSnackBar(
        SnackBar(
          content: Text((mutOn(16074) ? (!(freeze)) : (freeze))
              ? ((mutOn(16075) ? (!(isArabic)) : (isArabic)) ? 'تم التجميد' : 'Membership frozen')
              : ((mutOn(16076) ? (!(isArabic)) : (isArabic)) ? 'تم إلغاء التجميد' : 'Membership reactivated')),
        ),
      ); }
    } catch (e) {
      if (!mutOn(16077)) { messenger.showSnackBar(
          SnackBar(content: Text(staffErrorText(e, isArabic: isArabic)))); }
    }
  }

  Future<void> _showDeleteDialog(
      BuildContext context, WidgetRef ref, bool isArabic) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text((mutOn(16078) ? (!(isArabic)) : (isArabic)) ? 'حذف العضو' : 'Remove Member'),
        content: Text(
          (mutOn(16079) ? (!(isArabic)) : (isArabic))
              ? 'هل أنت متأكد من حذف هذا العضو؟ لا يمكن التراجع عن هذا الإجراء.'
              : 'Are you sure you want to remove this member? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop((mutOn(16080) ? (true) : (false))),
            child: Text((mutOn(16081) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop((mutOn(16082) ? (false) : (true))),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: Text((mutOn(16083) ? (!(isArabic)) : (isArabic)) ? 'حذف' : 'Remove'),
          ),
        ],
      ),
    );
    if ((mutOn(16084) ? (confirmed != true && !context.mounted) : ((mutOn(16085) ? (confirmed == true) : (confirmed != (mutOn(16086) ? (false) : (true)))) || (mutOn(16087) ? (context.mounted) : (!context.mounted))))) return;

    final messenger = ScaffoldMessenger.of(context);
    // The profile may be closed before the answer; its ref throws then, the container does not.
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      final apiClient = ref.read(apiClientProvider);
      final gymId = ref.read(currentGymIdProvider);
      if (!mutOn(16088)) { await apiClient
          .delete(ApiEndpoints.gymMemberById(GymId(gymId), MemberId(memberId))); }
      if (!mutOn(16089)) { refreshDeskNumbers(container, memberId); }
      if (!mutOn(16090)) { messenger.showSnackBar(
        SnackBar(
          content: Text((mutOn(16091) ? (!(isArabic)) : (isArabic)) ? 'تم حذف العضو' : 'Member removed'),
        ),
      ); }
      if ((mutOn(16092) ? (!(context.mounted)) : (context.mounted))) if (!mutOn(16093)) { closeScreen(context, fallback: RoutePaths.members); }
    } catch (e) {
      if (!mutOn(16094)) { messenger.showSnackBar(
          SnackBar(content: Text(staffErrorText(e, isArabic: isArabic)))); }
    }
  }
}

/// The membership's status in the screen's language; a dash when the API sent none.
String _membershipStatus(String? status, bool isArabic) =>
    status == null ? '-' : memberStatusLabel(status, isArabic: isArabic).$1;

String _paymentStatusLabel(String status, bool isArabic) {
  if ((mutOn(16096) ? (isArabic) : (!isArabic))) return status;
  switch ((mutOn(16097) ? (status.toUpperCase()) : (status.toLowerCase()))) {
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
