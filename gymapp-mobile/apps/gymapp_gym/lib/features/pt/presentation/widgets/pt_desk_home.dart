import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/desk_ui.dart';
import '../../../../core/desk_refresh.dart';
import '../../../../core/permissions.dart';
import '../../../../core/providers.dart';
import '../../../../core/router.dart';
import '../../../success_stories/data/stories.dart';
import '../providers/pt_providers.dart';
import '../../../notices/presentation/notices_bell.dart';
import 'pt_dashboard_card.dart';

/// Dashboard for PT gyms (analytics off): what the desk does every day — assign a
/// trial or package, follow up finished trials, review disputed sessions — and the
/// owner's PT numbers.
class PtDeskHome extends ConsumerWidget {
  const PtDeskHome({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    final followUps = _followUps(context, ref, ar);
    // The owner's numbers: owner and manager, the same roles that may open the PT dashboard.
    final seesNumbers = _may(ref, StaffPermission.viewAnalytics) && _has(ref, FeatureFlagKeys.ptOwnerDashboard);
    return Scaffold(
      appBar: AppBar(title: Text(ar ? 'الرئيسية' : 'Home'), actions: const [NoticesBell()]),
      body: TabletBody(child: RefreshIndicator(
        onRefresh: () async => refreshAfterPackageChange(ref),
        child: ListView(
          padding: EdgeInsets.all(context.responsivePagePadding),
          children: [
            ..._sales(context, ref, ar),
            if (followUps.isNotEmpty) DeskSectionLabel(ar ? 'للمتابعة اليوم' : 'To follow up today'),
            ...followUps,
            ..._stories(context, ref, ar),
            if (seesNumbers) ...const [SizedBox(height: 6), PtDashboardCard()],
          ],
        ),
      )),
    );
  }

  static bool _has(WidgetRef ref, String feature) => ref.watch(featureFlagsProvider).isEnabled(feature);

  static bool _may(WidgetRef ref, StaffPermission permission) =>
      ref.watch(authProvider).valueOrNull?.hasPermission(permission) ?? false;

  static String _t(bool isArabic, String arabic, String english) => isArabic ? arabic : english;

  List<Widget> _sales(BuildContext context, WidgetRef ref, bool ar) => [
        // The desk's most common job: a walk-in. One tap to the Add Member form
        // (member, coach and sessions in one step) instead of hunting through the list.
        if (_may(ref, StaffPermission.addMember))
          _ActionTile(
            key: const ValueKey('desk-new-member'),
            icon: Icons.person_add,
            primary: true,
            title: _t(ar, 'عضو جديد', 'New member'),
            subtitle: _t(ar, 'سجّل العضو واختار مدربه وعدد الحصص', 'Add the member, pick their coach and sessions'),
            onTap: () => context.push(RoutePaths.addMember),
          ),
        if (_may(ref, StaffPermission.assignPackage) && _has(ref, FeatureFlagKeys.ptPackages))
          _ActionTile(
            icon: Icons.person_add_alt_1,
            title: _t(ar, 'بيع باقة أو تجربة', 'Sell a package or a trial'),
            subtitle: _t(ar, 'اختار العضو والمدرب والباقة', 'Pick the member, the coach and the package'),
            onTap: () => context.push(RoutePaths.assignPackage),
          ),
      ];

  List<Widget> _followUps(BuildContext context, WidgetRef ref, bool ar) => [
        // Hottest leads first: trainees who asked for a package.
        if (_has(ref, FeatureFlagKeys.ptPackageInterest))
          _ActionTile(
            icon: Icons.thumb_up_alt_outlined,
            title: _t(ar, 'مهتمون بالباقات', 'Interested in a package'),
            subtitle: _t(ar, 'ضغطوا «مهتم» — تواصل معهم الآن', 'They tapped “I’m interested” — contact them now'),
            waiting: ref.watch(pendingInterestsProvider),
            onTap: () => context.push(RoutePaths.ptInterests),
          ),
        if (_has(ref, FeatureFlagKeys.ptTrialEndAlerts))
          _ActionTile(
            icon: Icons.hourglass_bottom,
            title: _t(ar, 'أنهوا التجربة ولم يشتركوا', 'Finished trial, not converted'),
            subtitle: _t(ar, 'تواصل معهم لعرض الباقات', 'Follow up and offer a package'),
            waiting: ref.watch(notConvertedTrialsProvider),
            onTap: () => context.push(RoutePaths.ptTrials),
          ),
        if (_has(ref, FeatureFlagKeys.ptPackages))
          _ActionTile(
            icon: Icons.autorenew,
            title: _t(ar, 'خلصوا ومجددوش', 'Finished, not renewed'),
            subtitle: _t(ar, 'باقتهم خلصت. ده وقت التجديد', 'Their package is used up. Time to renew'),
            waiting: ref.watch(finishedPackagesProvider),
            onTap: () => context.push(RoutePaths.ptFinished),
          ),
        if (_has(ref, FeatureFlagKeys.ptDualSessionLogging))
          _ActionTile(
            icon: Icons.fact_check_outlined,
            title: _t(ar, 'حصص للمراجعة', 'Sessions to review'),
            subtitle: _t(ar, 'حصص قال العضو إنها لم تتم', 'Sessions a trainee says did not happen'),
            waiting: ref.watch(disputedSessionsProvider),
            onTap: () => context.push(RoutePaths.ptReview),
          ),
      ];

  /// Only when one waits: it is not a job of every day.
  List<Widget> _stories(BuildContext context, WidgetRef ref, bool ar) {
    if (!_may(ref, StaffPermission.moderateTestimonials) || !_has(ref, FeatureFlagKeys.ptSuccessStories)) return const [];
    final stories = ref.watch(pendingStoriesProvider);
    return [
      if (stories.valueOrNull?.isNotEmpty ?? false)
        _ActionTile(
          icon: Icons.auto_awesome_outlined,
          title: _t(ar, 'قصص نجاح مستنية موافقتك', 'Success stories to approve'),
          subtitle: _t(ar, 'شوف الصور قبل ما الأعضاء يشوفوها', 'See the photos before members do'),
          waiting: stories,
          onTap: () => context.push(RoutePaths.moderateStories),
        ),
    ];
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
  ({Color? title, Color subtitle, Color chevron}) _colors(BuildContext context) => primary
      ? (title: Colors.white, subtitle: Colors.white.withValues(alpha: 0.75), chevron: Colors.white70)
      : (title: null, subtitle: context.mutedText, chevron: AppColors.grey400);

  bool get _notLoaded => waiting != null && waiting!.hasError && !waiting!.hasValue;

  /// Without it the tile looked the same as one with nobody waiting.
  static String _notLoadedText(BuildContext context) => Localizations.localeOf(context).languageCode == 'ar'
      ? 'العدد ما اتحملش. اسحب الشاشة لتحت وجرّب تاني.'
      : 'The number did not load. Pull down to try again.';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final count = waiting?.valueOrNull?.length ?? 0;
    final colors = _colors(context);
    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsetsDirectional.fromSTEB(14, 14, 10, 14),
      // A solid dark card for the main job; the gradient variant adds a red glow under it.
      variant: primary ? AppCardVariant.flat : AppCardVariant.elevated,
      color: primary ? AppColors.secondary : null,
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
                Text(_notLoaded ? _notLoadedText(context) : subtitle,
                    style: theme.textTheme.bodySmall?.copyWith(color: colors.subtitle)),
              ],
            ),
          ),
          if (count > 0) ...[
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
