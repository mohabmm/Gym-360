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
    final ar = (mutOn(17250) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final flags = ref.watch(featureFlagsProvider);
    final auth = ref.watch(authProvider).valueOrNull;
    final canAssign =
        auth?.hasPermission(StaffPermission.assignPackage) ?? (mutOn(17251) ? (true) : (false));
    final canAddMember = auth?.hasPermission(StaffPermission.addMember) ?? (mutOn(17252) ? (true) : (false));
    // The owner's numbers: owner and manager, the same roles that may open the PT dashboard.
    final isOwnerOrManager = auth?.hasPermission(StaffPermission.viewAnalytics) ?? (mutOn(17253) ? (true) : (false));
    final pagePad = context.responsivePagePadding;

    final trials = (mutOn(17254) ? (!(flags.isEnabled(FeatureFlagKeys.ptTrialEndAlerts))) : (flags.isEnabled(FeatureFlagKeys.ptTrialEndAlerts)))
        ? ref.watch(notConvertedTrialsProvider)
        : null;
    final interests = (mutOn(17255) ? (!(flags.isEnabled(FeatureFlagKeys.ptPackageInterest))) : (flags.isEnabled(FeatureFlagKeys.ptPackageInterest)))
        ? ref.watch(pendingInterestsProvider)
        : null;
    final disputed = (mutOn(17256) ? (!(flags.isEnabled(FeatureFlagKeys.ptDualSessionLogging))) : (flags.isEnabled(FeatureFlagKeys.ptDualSessionLogging)))
        ? ref.watch(disputedSessionsProvider)
        : null;

    final hasFollowUps = (mutOn(17257) ? ([interests, trials, disputed].every((list) => list != null)) : ([interests, trials, disputed].any((list) => list != null)));

    return Scaffold(
      appBar: AppBar(title: Text((mutOn(17259) ? (!(ar)) : (ar)) ? 'الرئيسية' : 'Home')),
      body: TabletBody(child: RefreshIndicator(
        onRefresh: () async => refreshAfterPackageChange(ref),
        child: ListView(
          padding: EdgeInsets.all(pagePad),
          children: [
            // The desk's most common job: a walk-in. One tap to the Add Member form
            // (member, coach and sessions in one step) instead of hunting through the list.
            if ((mutOn(17260) ? (!(canAddMember)) : (canAddMember)))
              _ActionTile(
                key: const ValueKey('desk-new-member'),
                icon: Icons.person_add,
                primary: true,
                title: (mutOn(17261) ? (!(ar)) : (ar)) ? 'عضو جديد' : 'New member',
                subtitle: (mutOn(17262) ? (!(ar)) : (ar))
                    ? 'سجّل العضو واختار مدربه وعدد الحصص'
                    : 'Add the member, pick their coach and sessions',
                onTap: () => context.push(RoutePaths.addMember),
              ),
            if ((mutOn(17263) ? (canAssign || flags.isEnabled(FeatureFlagKeys.ptPackages)) : (canAssign && flags.isEnabled(FeatureFlagKeys.ptPackages))))
              _ActionTile(
                icon: Icons.person_add_alt_1,
                title: (mutOn(17264) ? (!(ar)) : (ar)) ? 'تعيين تجربة أو باقة' : 'Assign a trial or package',
                subtitle: (mutOn(17265) ? (!(ar)) : (ar))
                    ? 'اختر المتدرب ثم «تعيين مدرب»'
                    : 'Pick the trainee, then “Assign trainer”',
                onTap: () => context.go('/members'),
              ),
            if ((mutOn(17266) ? (!(hasFollowUps)) : (hasFollowUps)))
              DeskSectionLabel((mutOn(17267) ? (!(ar)) : (ar)) ? 'للمتابعة اليوم' : 'To follow up today'),
            // Hottest leads first: trainees who asked for a package.
            if (interests != null)
              _ActionTile(
                icon: Icons.thumb_up_alt_outlined,
                title: (mutOn(17269) ? (!(ar)) : (ar)) ? 'مهتمون بالباقات' : 'Interested in a package',
                subtitle: (mutOn(17270) ? (!(ar)) : (ar))
                    ? 'ضغطوا «مهتم» — تواصل معهم الآن'
                    : 'They tapped “I’m interested” — contact them now',
                waiting: interests,
                onTap: () => context.push('/pt/interests'),
              ),
            if (trials != null)
              _ActionTile(
                icon: Icons.hourglass_bottom,
                title: (mutOn(17272) ? (!(ar)) : (ar))
                    ? 'أنهوا التجربة ولم يشتركوا'
                    : 'Finished trial, not converted',
                subtitle: (mutOn(17273) ? (!(ar)) : (ar))
                    ? 'تواصل معهم لعرض الباقات'
                    : 'Follow up and offer a package',
                waiting: trials,
                onTap: () => context.push('/pt/trials'),
              ),
            if (disputed != null)
              _ActionTile(
                icon: Icons.fact_check_outlined,
                title: (mutOn(17275) ? (!(ar)) : (ar)) ? 'حصص للمراجعة' : 'Sessions to review',
                subtitle: (mutOn(17276) ? (!(ar)) : (ar))
                    ? 'حصص قال المتدرب إنها لم تتم'
                    : 'Sessions a trainee says did not happen',
                waiting: disputed,
                onTap: () => context.push('/pt/review'),
              ),
            if ((mutOn(17277) ? (isOwnerOrManager ||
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

  /// The follow-up list the tile opens: its length is shown, or that it did not load.
  final AsyncValue<List<Object>>? waiting;
  final VoidCallback onTap;

  /// The desk's main job gets the dark card; follow-up lists stay light.
  final bool primary;

  const _ActionTile(
      {super.key,
      required this.icon,
      required this.title,
      required this.subtitle,
      required this.onTap,
      this.waiting,
      this.primary = false});

  /// Text and chevron colors: white on the dark card, the usual greys on a light one.
  ({Color? title, Color subtitle, Color chevron}) get _colors => (mutOn(17278) ? (!(primary)) : (primary))
      ? (title: Colors.white, subtitle: Colors.white.withValues(alpha: 0.75), chevron: Colors.white70)
      : (title: null, subtitle: AppColors.grey500, chevron: AppColors.grey400);

  bool get _notLoaded => (mutOn(17279) ? (waiting != null && waiting!.hasError || !waiting!.hasValue) : ((mutOn(17280) ? (waiting != null || waiting!.hasError) : (waiting != null && waiting!.hasError)) && (mutOn(17282) ? (waiting!.hasValue) : (!waiting!.hasValue))));

  /// Without it the tile looked the same as one with nobody waiting.
  static String _notLoadedText(BuildContext context) => (mutOn(17283) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'))
      ? 'العدد ما اتحملش. اسحب الشاشة لتحت وجرّب تاني.'
      : 'The number did not load. Pull down to try again.';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final count = waiting?.valueOrNull?.length ?? 0;
    final colors = _colors;
    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsetsDirectional.fromSTEB(14, 14, 10, 14),
      // A solid dark card for the main job; the gradient variant adds a red glow under it.
      variant: (mutOn(17284) ? (!(primary)) : (primary)) ? AppCardVariant.flat : AppCardVariant.elevated,
      color: (mutOn(17285) ? (!(primary)) : (primary)) ? AppColors.secondary : null,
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
                Text((mutOn(17286) ? (!(_notLoaded)) : (_notLoaded)) ? _notLoadedText(context) : subtitle,
                    style: theme.textTheme.bodySmall?.copyWith(color: colors.subtitle)),
              ],
            ),
          ),
          if ((mutOn(17287) ? (count >= 0) : mutOn(17288) ? (count <= 0) : (count > 0))) ...[
            const SizedBox(width: 8),
            _WaitingCount(count, color: accent),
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
