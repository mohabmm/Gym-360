import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/permissions.dart';
import '../../../../core/error_text.dart';
import '../../../../core/first_login.dart';
import '../../../../core/give_first_password.dart';
import '../../../../core/providers.dart';
import '../../../../core/router.dart';
import '../providers/members_provider.dart';
import '../widgets/current_coach.dart';
import '../widgets/deleted_account.dart';
import '../widgets/member_packages_card.dart';
import '../widgets/member_sessions_card.dart';
import '../widgets/member_profile_parts.dart';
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
    // Nothing is sold, given or changed on an account that was deleted.
    final isDeleted = member.valueOrNull?.hasDeletedAccount ?? false;

    return Scaffold(
      appBar: AppBar(
        title: Text(isArabic ? 'ملف العضو' : 'Member Profile'),
        actions: [
          if (_may(ref, StaffPermission.editMember) && !isDeleted)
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
        data: (m) => _page(context, ref, m),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => AppErrorWidget(
          message: isArabic ? 'خطأ في تحميل الملف' : 'Error loading profile',
          onRetry: () => ref.invalidate(memberDetailProvider(memberId)),
        ),
      )),
    );
  }

  static bool _may(WidgetRef ref, StaffPermission permission) =>
      ref.watch(authProvider).valueOrNull?.hasPermission(permission) ?? false;

  static bool _has(WidgetRef ref, String feature) => ref.watch(featureFlagsProvider).isEnabled(feature);

  Widget _page(BuildContext context, WidgetRef ref, UserModel m) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return RefreshIndicator(
      onRefresh: () async => refreshAfterPackageChange(ref, memberId),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          MemberHeaderCard(m),
          const SizedBox(height: 12),
          if (m.hasDeletedAccount) DeletedAccountCard(member: m, canAdd: _may(ref, StaffPermission.addMember)),
          MembershipCard(m),
          const SizedBox(height: 12),
          ..._training(ref, m),
          if (!m.hasDeletedAccount) ..._actions(context, ref, m),
          const SizedBox(height: 20),
          // Payments and freeze belong to modules PT gyms keep off: not built, not fetched.
          if (_has(ref, FeatureFlagKeys.gymFinance)) MemberPaymentHistory(memberId),
          if (_may(ref, StaffPermission.deleteMember)) ...[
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
  }

  /// The coach, the packages and the sessions.
  List<Widget> _training(WidgetRef ref, UserModel m) {
    final isArabic = Localizations.localeOf(ref.context).languageCode == 'ar';
    final mayAssign = _may(ref, StaffPermission.assignPackage);
    // One coach at a time: while the member has sessions left, the page says with whom.
    final withCoach = mayAssign ? ref.watch(memberCurrentCoachProvider(memberId)).valueOrNull : null;
    return [
      if (withCoach != null) ...[
        CurrentCoachCard(package: withCoach, isArabic: isArabic),
        const SizedBox(height: 8),
      ],
      if (mayAssign) MemberPackagesCard(memberId: memberId),
      if (mayAssign && _has(ref, FeatureFlagKeys.ptDualSessionLogging)) MemberSessionsCard(memberId: memberId),
      // pt.starter_plan: the desk opens the coach's monthly programs for this member.
      if (_has(ref, FeatureFlagKeys.ptStarterPlan) && !m.hasDeletedAccount) ...[
        MonthlyProgramsCard(memberId: memberId, isArabic: isArabic),
        const SizedBox(height: 8),
      ],
    ];
  }

  List<Widget> _actions(BuildContext context, WidgetRef ref, UserModel m) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    String t(String arabic, String english) => isArabic ? arabic : english;
    final isFrozen = m.status?.toLowerCase() == AppConstants.memberFrozen;
    return [
      if (_may(ref, StaffPermission.assignPackage) && _has(ref, FeatureFlagKeys.ptPackages)) ...[
        SizedBox(
          width: double.infinity,
          child: AppButton(
            key: const ValueKey('member-assign-package'),
            text: t('بيع باقة', 'Sell a package'),
            icon: Icons.card_membership_outlined,
            onPressed: () => context.push('${RoutePaths.assignPackage}?memberId=$memberId'),
          ),
        ),
        const SizedBox(height: 8),
      ],
      _newPassword(m),
      if (_may(ref, StaffPermission.freezeMember) && _has(ref, FeatureFlagKeys.gymMemberships))
        SizedBox(
          width: double.infinity,
          child: AppButton.outlined(
            text: isFrozen ? t('إلغاء التجميد', 'Unfreeze') : t('تجميد', 'Freeze'),
            icon: isFrozen ? Icons.play_arrow : Icons.ac_unit,
            onPressed: () => _showFreezeDialog(context, ref, isArabic, freeze: !isFrozen),
          ),
        ),
    ];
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
