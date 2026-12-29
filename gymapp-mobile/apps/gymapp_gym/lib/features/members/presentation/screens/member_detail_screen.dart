import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/contact_buttons.dart';
import '../../../../core/desk_ui.dart';
import '../../../../core/permissions.dart';
import '../../../../core/error_text.dart';
import '../../../../core/first_login.dart';
import '../../../../core/give_first_password.dart';
import '../../../../core/providers.dart';
import '../../../../core/router.dart';
import '../providers/members_provider.dart';
import 'member_list_screen.dart' show memberStatusLabel;
import '../widgets/current_coach.dart';
import '../widgets/deleted_account.dart';
import '../widgets/member_packages_card.dart';
import '../widgets/member_sessions_card.dart';
import '../widgets/monthly_programs_card.dart';
import '../widgets/remove_member_question.dart';
import '../../../../core/close_screen.dart';
import '../../../../core/desk_refresh.dart';

class MemberDetailScreen extends ConsumerWidget {
  final String memberId;

  const MemberDetailScreen({super.key, required this.memberId});

  Widget _newPassword(UserModel member) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: GiveFirstPasswordButton(
          person: member,
          app: LoginApp.member,
          refresh: (desk) => desk.invalidate(memberDetailProvider(memberId)),
        ),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final member = ref.watch(memberDetailProvider(memberId));
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final authState = ref.watch(authProvider).valueOrNull;
    final flags = ref.watch(featureFlagsProvider);
    // Payments and freeze belong to modules PT gyms keep off: not built, not fetched.
    final showPayments = flags.isEnabled(FeatureFlagKeys.gymFinance);
    final payments = showPayments
        ? ref.watch(memberPaymentsProvider(memberId))
        : const AsyncValue<List<PaymentModel>>.data([]);
    final canFreeze =
        (authState?.hasPermission(StaffPermission.freezeMember) ?? false) &&
            flags.isEnabled(FeatureFlagKeys.gymMemberships);
    final canDelete =
        authState?.hasPermission(StaffPermission.deleteMember) ?? false;
    final canEdit =
        authState?.hasPermission(StaffPermission.editMember) ?? false;
    final canAssignTrainer =
        authState?.hasPermission(StaffPermission.assignPackage) ?? false;
    // One coach at a time: while the member has sessions left, the page says with whom.
    final currentCoach = canAssignTrainer
        ? ref.watch(memberCurrentCoachProvider(memberId))
        : const AsyncValue<SessionPackageModel?>.data(null);
    final coachPackage = currentCoach.valueOrNull;
    // Nothing is sold, given or changed on an account that was deleted.
    final isDeleted = member.valueOrNull?.hasDeletedAccount ?? false;

    return Scaffold(
      appBar: AppBar(
        title: Text(isArabic ? 'ملف العضو' : 'Member Profile'),
        actions: [
          if (canEdit && !isDeleted)
            IconButton(
              key: const Key('member_edit'),
              icon: const Icon(Icons.edit_outlined),
              tooltip: isArabic ? 'تعديل العضو' : 'Edit Member',
              onPressed: () => context.push(
                RoutePaths.editMember.replaceFirst(':id', memberId),
              ),
            ),
        ],
      ),
      body: TabletBody(child: member.when(
        skipError: true,
        data: (m) {
          final membership = m.gymMemberships?.isNotEmpty == true
              ? m.gymMemberships!.first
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
                            if (m.status?.toLowerCase() ==
                                AppConstants.memberFrozen)
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 4),
                                child: Chip(
                                  avatar: const Icon(Icons.ac_unit, size: 16),
                                  label: Text(isArabic ? 'مجمد' : 'Frozen'),
                                  visualDensity: VisualDensity.compact,
                                ),
                              ),
                            if (m.memberNumber != null)
                              PhoneText(
                                '#${m.memberNumber}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            if (!isDeleted) ...[
                              if (m.phone != null) PhoneText(m.phone!),
                              ContactButtons(m.phone),
                              if (m.email.isNotEmpty) PhoneText(m.email),
                            ],
                            if (m.nationalId != null &&
                                m.nationalId!.isNotEmpty)
                              Text(
                                '${isArabic ? 'الرقم القومي' : 'National ID'}: ${ltr(m.nationalId!)}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (isDeleted)
                  DeletedAccountCard(
                    member: m,
                    canAdd: authState?.hasPermission(StaffPermission.addMember) ?? false,
                  ),

                // Membership Details
                if (membership != null)
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isArabic ? 'تفاصيل الاشتراك' : 'Membership Details',
                          style:
                              Theme.of(context).textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                        ),
                        const SizedBox(height: 8),
                        _DetailRow(
                          label: isArabic ? 'النوع' : 'Type',
                          value: membership.membershipType ?? '-',
                        ),
                        _DetailRow(
                          label: isArabic ? 'تاريخ الانتهاء' : 'Expires',
                          value: membership.endDate != null
                              ? DateFormatter.formatShort(membership.endDate!)
                              : '-',
                        ),
                        _DetailRow(
                          label: isArabic ? 'الحالة' : 'Status',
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
                if (canAssignTrainer) MemberPackagesCard(memberId: memberId),
                if (canAssignTrainer && flags.isEnabled(FeatureFlagKeys.ptDualSessionLogging))
                  MemberSessionsCard(memberId: memberId),
                // pt.starter_plan: the desk opens the coach's monthly programs for this member.
                if (flags.isEnabled(FeatureFlagKeys.ptStarterPlan)) ...[
                  MonthlyProgramsCard(memberId: memberId, isArabic: isArabic),
                  const SizedBox(height: 8),
                ],
                if (canAssignTrainer && !isDeleted && flags.isEnabled(FeatureFlagKeys.ptPackages)) ...[
                  SizedBox(
                    width: double.infinity,
                    child: AppButton(
                      key: const ValueKey('member-assign-package'),
                      text: isArabic ? 'بيع باقة' : 'Sell a package',
                      icon: Icons.card_membership_outlined,
                      onPressed: () => context.push('${RoutePaths.assignPackage}?memberId=$memberId'),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                if (!isDeleted) _newPassword(m),
                if (canFreeze && !isDeleted)
                  SizedBox(
                    width: double.infinity,
                    child: m.status?.toLowerCase() == AppConstants.memberFrozen
                        ? AppButton.outlined(
                            text: isArabic ? 'إلغاء التجميد' : 'Unfreeze',
                            icon: Icons.play_arrow,
                            onPressed: () => _showFreezeDialog(
                                context, ref, isArabic,
                                freeze: false),
                          )
                        : AppButton.outlined(
                            text: isArabic ? 'تجميد' : 'Freeze',
                            icon: Icons.ac_unit,
                            onPressed: () => _showFreezeDialog(
                                context, ref, isArabic,
                                freeze: true),
                          ),
                  ),
                const SizedBox(height: 20),

                // Payment History
                if (showPayments) ...[
                  Text(
                    isArabic ? 'سجل المدفوعات' : 'Payment History',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  const SizedBox(height: 8),
                  payments.when(
                    skipError: true,
                    data: (payList) {
                      if (payList.isEmpty) {
                        return Text(
                          isArabic ? 'لا توجد مدفوعات' : 'No payments yet',
                          style: Theme.of(context).textTheme.bodyMedium,
                        );
                      }
                      return Column(
                        children: payList.map((p) {
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.receipt),
                            title: Text(
                              givenBackText(p.amount, isArabic: isArabic),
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
                        Text(isArabic ? 'تعذر التحميل' : 'Failed to load'),
                  ),
                ],

                if (canDelete) ...[
                  const SizedBox(height: 20),
                  AppButton(
                    text: isArabic ? 'حذف العضو' : 'Remove Member',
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
          message: isArabic ? 'خطأ في تحميل الملف' : 'Error loading profile',
          onRetry: () => ref.invalidate(memberDetailProvider(memberId)),
        ),
      )),
    );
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
        title: Text(freeze
            ? (isArabic ? 'تجميد العضوية' : 'Freeze Membership')
            : (isArabic ? 'إلغاء تجميد العضوية' : 'Unfreeze Membership')),
        content: Text(
          freeze
              ? (isArabic
                  ? 'هل تريد تجميد عضوية هذا العضو؟'
                  : 'Are you sure you want to freeze this membership?')
              : (isArabic
                  ? 'هل تريد إعادة تفعيل عضوية هذا العضو؟'
                  : 'Reactivate this membership?'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(isArabic ? 'إلغاء' : 'Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(freeze
                ? (isArabic ? 'تجميد' : 'Freeze')
                : (isArabic ? 'إلغاء التجميد' : 'Unfreeze')),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    // The profile may be closed before the answer; its ref throws then, the container does not.
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      final apiClient = ref.read(apiClientProvider);
      final gymId = ref.read(currentGymIdProvider);
      await apiClient.post<void>(
        freeze
            ? ApiEndpoints.gymMemberFreeze(GymId(gymId), MemberId(memberId))
            : ApiEndpoints.gymMemberUnfreeze(GymId(gymId), MemberId(memberId)),
        parser: (_) {},
      );
      refreshDeskNumbers(container, memberId);
      messenger.showSnackBar(
        SnackBar(
          content: Text(freeze
              ? (isArabic ? 'تم التجميد' : 'Membership frozen')
              : (isArabic ? 'تم إلغاء التجميد' : 'Membership reactivated')),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
          SnackBar(content: Text(staffErrorText(e, isArabic: isArabic))));
    }
  }

  Future<void> _showDeleteDialog(
      BuildContext context, WidgetRef ref, bool isArabic) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => RemoveMemberQuestion(memberId: memberId),
    );
    if (confirmed != true || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    // The profile may be closed before the answer; its ref throws then, the container does not.
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      final apiClient = ref.read(apiClientProvider);
      final gymId = ref.read(currentGymIdProvider);
      await apiClient
          .delete(ApiEndpoints.gymMemberById(GymId(gymId), MemberId(memberId)));
      refreshDeskNumbers(container, memberId);
      messenger.showSnackBar(
        SnackBar(
          content: Text(isArabic ? 'تم حذف العضو' : 'Member removed'),
        ),
      );
      if (context.mounted) closeScreen(context, fallback: RoutePaths.members);
    } catch (e) {
      messenger.showSnackBar(
          SnackBar(content: Text(staffErrorText(e, isArabic: isArabic))));
    }
  }
}

/// The membership's status in the screen's language; a dash when the API sent none.
String _membershipStatus(String? status, bool isArabic) =>
    status == null ? '-' : memberStatusLabel(status, isArabic: isArabic).$1;

String _paymentStatusLabel(String status, bool isArabic) {
  if (!isArabic) return status;
  switch (status.toLowerCase()) {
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
