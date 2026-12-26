import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/desk_ui.dart';
import '../../../../core/desk_refresh.dart';
import '../../../../core/permissions.dart';
import '../../../../core/providers.dart';
import '../../../../core/router.dart';
import '../providers/pt_providers.dart';
import 'pt_dashboard_card.dart';

/// Dashboard for PT gyms (analytics off): what the desk does every day — assign a
/// trial or package, follow up finished trials, review disputed sessions — and the
/// owner's PT numbers.
class PtDeskHome extends ConsumerWidget {
  const PtDeskHome({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ar = (mutOn(16485) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final flags = ref.watch(featureFlagsProvider);
    final auth = ref.watch(authProvider).valueOrNull;
    final canAssign =
        auth?.hasPermission(StaffPermission.assignPackage) ?? (mutOn(16486) ? (true) : (false));
    final canAddMember = auth?.hasPermission(StaffPermission.addMember) ?? (mutOn(16487) ? (true) : (false));
    // The owner's numbers: owner and manager, the same roles that may open the PT dashboard.
    final isOwnerOrManager = auth?.hasPermission(StaffPermission.viewAnalytics) ?? (mutOn(16488) ? (true) : (false));
    final pagePad = context.responsivePagePadding;

    final trials = (mutOn(16489) ? (!(flags.isEnabled(FeatureFlagKeys.ptTrialEndAlerts))) : (flags.isEnabled(FeatureFlagKeys.ptTrialEndAlerts)))
        ? ref.watch(notConvertedTrialsProvider)
        : null;
    final interests = (mutOn(16490) ? (!(flags.isEnabled(FeatureFlagKeys.ptPackageInterest))) : (flags.isEnabled(FeatureFlagKeys.ptPackageInterest)))
        ? ref.watch(pendingInterestsProvider)
        : null;
    final disputed = (mutOn(16491) ? (!(flags.isEnabled(FeatureFlagKeys.ptDualSessionLogging))) : (flags.isEnabled(FeatureFlagKeys.ptDualSessionLogging)))
        ? ref.watch(disputedSessionsProvider)
        : null;

    final hasFollowUps = (mutOn(16492) ? ([interests, trials, disputed].every((list) => list != null)) : ([interests, trials, disputed].any((list) => list != null)));

    return Scaffold(
      appBar: AppBar(title: Text((mutOn(16494) ? (!(ar)) : (ar)) ? 'الرئيسية' : 'Home')),
      body: TabletBody(child: RefreshIndicator(
        onRefresh: () async => refreshAfterPackageChange(ref),
        child: ListView(
          padding: EdgeInsets.all(pagePad),
          children: [
            // The desk's most common job: a walk-in. One tap to the Add Member form
            // (member, coach and sessions in one step) instead of hunting through the list.
            if ((mutOn(16495) ? (!(canAddMember)) : (canAddMember)))
              _ActionTile(
                key: const ValueKey('desk-new-member'),
                icon: Icons.person_add,
                primary: true,
                title: (mutOn(16496) ? (!(ar)) : (ar)) ? 'عضو جديد' : 'New member',
                subtitle: (mutOn(16497) ? (!(ar)) : (ar))
                    ? 'سجّل العضو واختار مدربه وعدد الحصص'
                    : 'Add the member, pick their coach and sessions',
                onTap: () => context.push(RoutePaths.addMember),
              ),
            if ((mutOn(16498) ? (canAssign || flags.isEnabled(FeatureFlagKeys.ptPackages)) : (canAssign && flags.isEnabled(FeatureFlagKeys.ptPackages))))
              _ActionTile(
                icon: Icons.person_add_alt_1,
                title: (mutOn(16499) ? (!(ar)) : (ar)) ? 'تعيين تجربة أو باقة' : 'Assign a trial or package',
                subtitle: (mutOn(16500) ? (!(ar)) : (ar))
                    ? 'اختر المتدرب ثم «تعيين مدرب»'
                    : 'Pick the trainee, then “Assign trainer”',
                onTap: () => context.go('/members'),
              ),
            if ((mutOn(16501) ? (!(hasFollowUps)) : (hasFollowUps)))
              DeskSectionLabel((mutOn(16502) ? (!(ar)) : (ar)) ? 'للمتابعة اليوم' : 'To follow up today'),
            // Hottest leads first: trainees who asked for a package.
            if (interests != null)
              _ActionTile(
                icon: Icons.thumb_up_alt_outlined,
                title: (mutOn(16504) ? (!(ar)) : (ar)) ? 'مهتمون بالباقات' : 'Interested in a package',
                subtitle: (mutOn(16505) ? (!(ar)) : (ar))
                    ? 'ضغطوا «مهتم» — تواصل معهم الآن'
                    : 'They tapped “I’m interested” — contact them now',
                count: interests.valueOrNull?.length,
                onTap: () => context.push('/pt/interests'),
              ),
            if (trials != null)
              _ActionTile(
                icon: Icons.hourglass_bottom,
                title: (mutOn(16507) ? (!(ar)) : (ar))
                    ? 'أنهوا التجربة ولم يشتركوا'
                    : 'Finished trial, not converted',
                subtitle: (mutOn(16508) ? (!(ar)) : (ar))
                    ? 'تواصل معهم لعرض الباقات'
                    : 'Follow up and offer a package',
                count: trials.valueOrNull?.length,
                onTap: () => context.push('/pt/trials'),
              ),
            if (disputed != null)
              _ActionTile(
                icon: Icons.fact_check_outlined,
                title: (mutOn(16510) ? (!(ar)) : (ar)) ? 'حصص للمراجعة' : 'Sessions to review',
                subtitle: (mutOn(16511) ? (!(ar)) : (ar))
                    ? 'حصص قال المتدرب إنها لم تتم'
                    : 'Sessions a trainee says did not happen',
                count: disputed.valueOrNull?.length,
                onTap: () => context.push('/pt/review'),
              ),
            if ((mutOn(16512) ? (isOwnerOrManager ||
                flags.isEnabled(FeatureFlagKeys.ptOwnerDashboard)) : (isOwnerOrManager &&
                flags.isEnabled(FeatureFlagKeys.ptOwnerDashboard)))) ...[
              const SizedBox(height: 6),
              const PtDashboardCard(),
            ],
          ],
        ),
      )),
    );
  }
}

class _ActionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final int? count;
  final VoidCallback onTap;

  /// The desk's main job gets the dark card; follow-up lists stay light.
  final bool primary;

  const _ActionTile(
      {super.key,
      required this.icon,
      required this.title,
      required this.subtitle,
      required this.onTap,
      this.count,
      this.primary = false});

  /// Text and chevron colors: white on the dark card, the usual greys on a light one.
  ({Color? title, Color subtitle, Color chevron}) get _colors => (mutOn(16513) ? (!(primary)) : (primary))
      ? (title: Colors.white, subtitle: Colors.white.withValues(alpha: 0.75), chevron: Colors.white70)
      : (title: null, subtitle: AppColors.grey500, chevron: AppColors.grey400);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final waiting = count ?? 0;
    final colors = _colors;
    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsetsDirectional.fromSTEB(14, 14, 10, 14),
      // A solid dark card for the main job; the gradient variant adds a red glow under it.
      variant: (mutOn(16514) ? (!(primary)) : (primary)) ? AppCardVariant.flat : AppCardVariant.elevated,
      color: (mutOn(16515) ? (!(primary)) : (primary)) ? AppColors.secondary : null,
      onTap: onTap,
      child: Row(
        children: [
          DeskIconTile(icon, color: accent, onDark: primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700, color: colors.title)),
                const SizedBox(height: 2),
                Text(subtitle,
                    style: theme.textTheme.bodySmall?.copyWith(color: colors.subtitle)),
              ],
            ),
          ),
          if ((mutOn(16516) ? (waiting >= 0) : mutOn(16517) ? (waiting <= 0) : (waiting > 0))) ...[
            const SizedBox(width: 8),
            _WaitingCount(waiting, color: accent),
          ],
          Icon(Icons.chevron_right, color: colors.chevron),
        ],
      ),
    );
  }
}

/// How many people wait in a follow-up list: a filled dot the eye lands on first.
class _WaitingCount extends StatelessWidget {
  final int count;
  final Color color;

  const _WaitingCount(this.count, {required this.color});

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(999)),
        child: Text('$count',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
      );
}
