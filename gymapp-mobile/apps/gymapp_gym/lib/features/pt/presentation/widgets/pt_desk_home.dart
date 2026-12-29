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
    final flags = ref.watch(featureFlagsProvider);
    final auth = ref.watch(authProvider).valueOrNull;
    final canAssign =
        auth?.hasPermission(StaffPermission.assignPackage) ?? false;
    final canAddMember = auth?.hasPermission(StaffPermission.addMember) ?? false;
    // The owner's numbers: owner and manager, the same roles that may open the PT dashboard.
    final isOwnerOrManager = auth?.hasPermission(StaffPermission.viewAnalytics) ?? false;
    final pagePad = context.responsivePagePadding;

    final trials = flags.isEnabled(FeatureFlagKeys.ptTrialEndAlerts)
        ? ref.watch(notConvertedTrialsProvider)
        : null;
    final interests = flags.isEnabled(FeatureFlagKeys.ptPackageInterest)
        ? ref.watch(pendingInterestsProvider)
        : null;
    final finished = flags.isEnabled(FeatureFlagKeys.ptPackages) ? ref.watch(finishedPackagesProvider) : null;
    final disputed = flags.isEnabled(FeatureFlagKeys.ptDualSessionLogging)
        ? ref.watch(disputedSessionsProvider)
        : null;

    final decides = auth?.hasPermission(StaffPermission.moderateTestimonials) ?? false;
    final stories = decides && flags.isEnabled(FeatureFlagKeys.ptSuccessStories) ? ref.watch(pendingStoriesProvider) : null;

    final hasFollowUps = [interests, trials, finished, disputed].any((list) => list != null);

    return Scaffold(
      appBar: AppBar(title: Text(ar ? 'الرئيسية' : 'Home'), actions: const [NoticesBell()]),
      body: TabletBody(child: RefreshIndicator(
        onRefresh: () async => refreshAfterPackageChange(ref),
        child: ListView(
          padding: EdgeInsets.all(pagePad),
          children: [
            // The desk's most common job: a walk-in. One tap to the Add Member form
            // (member, coach and sessions in one step) instead of hunting through the list.
            if (canAddMember)
              _ActionTile(
                key: const ValueKey('desk-new-member'),
                icon: Icons.person_add,
                primary: true,
                title: ar ? 'عضو جديد' : 'New member',
                subtitle: ar
                    ? 'سجّل العضو واختار مدربه وعدد الحصص'
                    : 'Add the member, pick their coach and sessions',
                onTap: () => context.push(RoutePaths.addMember),
              ),
            if (canAssign && flags.isEnabled(FeatureFlagKeys.ptPackages))
              _ActionTile(
                icon: Icons.person_add_alt_1,
                title: ar ? 'بيع باقة أو تجربة' : 'Sell a package or a trial',
                subtitle: ar
                    ? 'اختار العضو والمدرب والباقة'
                    : 'Pick the member, the coach and the package',
                onTap: () => context.push(RoutePaths.assignPackage),
              ),
            if (hasFollowUps)
              DeskSectionLabel(ar ? 'للمتابعة اليوم' : 'To follow up today'),
            // Hottest leads first: trainees who asked for a package.
            if (interests != null)
              _ActionTile(
                icon: Icons.thumb_up_alt_outlined,
                title: ar ? 'مهتمون بالباقات' : 'Interested in a package',
                subtitle: ar
                    ? 'ضغطوا «مهتم» — تواصل معهم الآن'
                    : 'They tapped “I’m interested” — contact them now',
                waiting: interests,
                onTap: () => context.push('/pt/interests'),
              ),
            if (trials != null)
              _ActionTile(
                icon: Icons.hourglass_bottom,
                title: ar
                    ? 'أنهوا التجربة ولم يشتركوا'
                    : 'Finished trial, not converted',
                subtitle: ar
                    ? 'تواصل معهم لعرض الباقات'
                    : 'Follow up and offer a package',
                waiting: trials,
                onTap: () => context.push('/pt/trials'),
              ),
            if (finished != null)
              _ActionTile(
                icon: Icons.autorenew,
                title: ar ? 'خلصوا ومجددوش' : 'Finished, not renewed',
                subtitle: ar ? 'باقتهم خلصت. ده وقت التجديد' : 'Their package is used up. Time to renew',
                waiting: finished,
                onTap: () => context.push(RoutePaths.ptFinished),
              ),
            if (disputed != null)
              _ActionTile(
                icon: Icons.fact_check_outlined,
                title: ar ? 'حصص للمراجعة' : 'Sessions to review',
                subtitle: ar
                    ? 'حصص قال العضو إنها لم تتم'
                    : 'Sessions a trainee says did not happen',
                waiting: disputed,
                onTap: () => context.push('/pt/review'),
              ),
            // Only when one waits: it is not a job of every day.
            if (stories?.valueOrNull?.isNotEmpty ?? false)
              _ActionTile(
                icon: Icons.auto_awesome_outlined,
                title: ar ? 'قصص نجاح مستنية موافقتك' : 'Success stories to approve',
                subtitle: ar ? 'شوف الصور قبل ما الأعضاء يشوفوها' : 'See the photos before members do',
                waiting: stories,
                onTap: () => context.push(RoutePaths.moderateStories),
              ),
            if (isOwnerOrManager &&
                flags.isEnabled(FeatureFlagKeys.ptOwnerDashboard)) ...[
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
  ({Color? title, Color subtitle, Color chevron}) get _colors => primary
      ? (title: Colors.white, subtitle: Colors.white.withValues(alpha: 0.75), chevron: Colors.white70)
      : (title: null, subtitle: AppColors.grey500, chevron: AppColors.grey400);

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
    final colors = _colors;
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
