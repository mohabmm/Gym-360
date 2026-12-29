import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/load_failed.dart';
import '../../../../core/reloads.dart';
import '../../../../core/router.dart';
import '../../../membership/presentation/providers/membership_providers.dart';
import '../providers/progress_providers.dart';
import '../widgets/inbody_card.dart';
import '../widgets/progress_conversion_card.dart';
import '../widgets/progress_overview.dart';
import '../widgets/progress_pilot_cards.dart';
import 'exercise_progress_screen.dart';
import '../../../../core/last_data.dart';

/// The Progress tab. With pt.exercise_progress on it has three tabs — Overview (proof first,
/// pitch last), Strength (the coach's numbers, as "My training") and Body (measurements since
/// day one); otherwise just the Body view, without a tab bar.
class ProgressDashboardScreen extends ConsumerWidget {
  const ProgressDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final showStrength = ref.watch(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptExerciseProgress);
    final title = Text(isArabic ? 'تقدمي' : 'My Progress');
    final actions = [
      IconButton(
        icon: const Icon(Icons.add),
        tooltip: isArabic ? 'تسجيل قياس' : 'Log Measurement',
        onPressed: () => context.push(AppRoutes.logMeasurements),
      ),
    ];
    if (!showStrength) {
      return Scaffold(appBar: AppBar(title: title, actions: actions), body: TabletBody(child: const _BodyTab()));
    }
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: title,
          actions: actions,
          bottom: TabBar(tabs: [
            _tab('overview', isArabic ? 'نظرة عامة' : 'Overview'),
            _tab('strength', isArabic ? 'القوة' : 'Strength'),
            _tab('body', isArabic ? 'الجسم' : 'Body'),
          ]),
        ),
        body: TabletBody(child: const TabBarView(children: [
          ProgressOverview(),
          ExerciseProgressScreen(embedded: true),
          _BodyTab(),
        ])),
      ),
    );
  }

  /// With big letters the name gets as large as its third of the page lets it, and is never cut.
  static Widget _tab(String name, String text) =>
      Tab(key: Key('progress_tab_$name'), child: FittedBox(fit: BoxFit.scaleDown, child: Text(text)));
}

/// Measurements since day one, plus the streak / check-in / photo sections when those are on.
class _BodyTab extends ConsumerWidget {
  const _BodyTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final flags = ref.watch(featureFlagsProvider);
    final showStreaks = flags.isEnabled(FeatureFlagKeys.gamificationStreaks);
    final showCheckIns = flags.isEnabled(FeatureFlagKeys.gymAttendance);
    final showPhotos = flags.isEnabled(FeatureFlagKeys.progressPhotos);
    final showInBody = flags.isEnabled(FeatureFlagKeys.progressInBody);

    return RefreshIndicator(
      onRefresh: () async {
        refreshProgress(appOf(context));
        if (showPhotos) ref.invalidate(progressPhotosProvider);
        await reloadOrSay(context, [ref.read(progressJourneyProvider.future)]);
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (showStreaks || showCheckIns || showPhotos)
            _ExtrasSection(
              showStreaks: showStreaks,
              showCheckIns: showCheckIns,
              showPhotos: showPhotos,
              isArabic: isArabic,
            ),
          const _ConversionSection(),
          const _JourneySection(),
          const SizedBox(height: 12),
          if (showInBody) ...[
            InBodyCard(isArabic: isArabic),
            const SizedBox(height: 12),
          ],
          if (showPhotos) _PhotosRow(isArabic: isArabic),
        ],
      ),
    );
  }
}

/// "Continue with your coach" while the trial ends, beside the results the member already has.
class _ConversionSection extends ConsumerWidget {
  const _ConversionSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final journey = ref.watch(progressJourneyProvider).valueOrNull;
    if (journey == null || journey.isEmpty || ref.watch(conversionTrialProvider) == null) return const SizedBox.shrink();
    return Padding(padding: const EdgeInsets.only(bottom: 12), child: ProgressConversionCard(journey: journey));
  }
}

/// Day one → now: the way to the target, the chart, the rest of the body and the check-ins (shared
/// with the coach app). Measurements are logged from the + on top, and from the card when they are due.
class _JourneySection extends ConsumerWidget {
  const _JourneySection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return ref.watch(progressJourneyProvider).when(
          skipError: ref.watch(keepLastDataProvider),
          data: (journey) => ProgressJourneyView(
            journey: journey,
            isArabic: isArabic,
            viewer: MemberViewer(coachNames: ref.watch(coachNamesProvider)),
            onEditGoal: () => editMyGoal(context, ref, journey),
            onRecordMeasurements: () => context.push(AppRoutes.logMeasurements),
          ),
          loading: () => const Column(children: [ShimmerCard(height: 160), ShimmerCard(height: 220)]),
          error: (_, __) => LoadFailed(
            message: "Couldn't load your progress",
            messageAr: 'ماقدرناش نحمّل تقدمك',
            onRetry: () => ref.invalidate(progressJourneyProvider),
          ),
        );
  }

}

/// Streak card and check-in / photo counters (each behind its own flag).
class _ExtrasSection extends ConsumerWidget {
  final bool showStreaks;
  final bool showCheckIns;
  final bool showPhotos;
  final bool isArabic;

  const _ExtrasSection({
    required this.showStreaks,
    required this.showCheckIns,
    required this.showPhotos,
    required this.isArabic,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(progressDashboardDetailProvider).when(
          skipError: ref.watch(keepLastDataProvider),
          data: (dashboard) => _extras(
            dashboard,
            hideZeros: ref.watch(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptStrengthWins),
          ),
          loading: () => const ShimmerCard(height: 80),
          error: (_, __) => const SizedBox.shrink(),
        );
  }

  /// pt.strength_wins hides cards that would only show a 0 (they read as "you did nothing").
  Widget _extras(ProgressDashboardModel dashboard, {required bool hideZeros}) {
    final noStreak = dashboard.currentWorkoutStreak == 0 && dashboard.longestWorkoutStreak == 0;
    final streaks = showStreaks && !(hideZeros && noStreak);
    final checkIns = showCheckIns && !(hideZeros && dashboard.currentCheckInStreak == 0);
    final photos = showPhotos && !(hideZeros && dashboard.photoCount == 0);
    if (!streaks && !checkIns && !photos) return const SizedBox.shrink();
    return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              children: [
                if (streaks)
                  _StreakCard(
                    currentStreak: dashboard.currentWorkoutStreak,
                    longestStreak: dashboard.longestWorkoutStreak,
                    isArabic: isArabic,
                  ),
                if (checkIns || photos) ...[
                  if (streaks) const SizedBox(height: 8),
                  _Counters(dashboard: dashboard, showCheckIns: checkIns, showPhotos: photos, isArabic: isArabic),
                ],
              ],
            ),
          );
  }
}

class _Counters extends StatelessWidget {
  final ProgressDashboardModel dashboard;
  final bool showCheckIns;
  final bool showPhotos;
  final bool isArabic;

  const _Counters({
    required this.dashboard,
    required this.showCheckIns,
    required this.showPhotos,
    required this.isArabic,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (showCheckIns)
          Expanded(
            child: StatCard(
              label: isArabic ? 'أيام الحضور' : 'Check-In Streak',
              value: '${dashboard.currentCheckInStreak}',
              icon: Icons.event_available,
              iconColor: Colors.green,
              compact: true,
            ),
          ),
        if (showCheckIns && showPhotos) const SizedBox(width: 8),
        if (showPhotos)
          Expanded(
            child: StatCard(
              label: isArabic ? 'الصور' : 'Photos',
              value: '${dashboard.photoCount}',
              icon: Icons.photo_library_outlined,
              iconColor: Colors.purple,
              compact: true,
            ),
          ),
      ],
    );
  }
}

class _PhotosRow extends StatelessWidget {
  final bool isArabic;

  const _PhotosRow({required this.isArabic});

  @override
  Widget build(BuildContext context) => AppCard(
        onTap: () => context.push(AppRoutes.progressPhotos),
        child: Row(children: [
          const IconTile(Icons.photo_camera_rounded, tone: IconTileTone.quiet),
          const SizedBox(width: 12),
          Expanded(
            child: Text(isArabic ? 'صور التقدم' : 'Progress photos',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          ),
          Icon(Icons.chevron_right, color: context.mutedText),
        ]),
      );
}

class _StreakCard extends StatelessWidget {
  final int currentStreak;
  final int longestStreak;
  final bool isArabic;

  const _StreakCard({
    required this.currentStreak,
    required this.longestStreak,
    required this.isArabic,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            const Icon(Icons.local_fire_department,
                color: Colors.orange, size: 36),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isArabic ? 'السلسلة الحالية' : 'Current Streak',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  Text(
                    streakDays(currentStreak, isArabic: isArabic),
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: Colors.orange,
                        ),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  isArabic ? 'أطول سلسلة' : 'Longest',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                Text(
                  streakDays(longestStreak, isArabic: isArabic),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A streak length in words: "يومين", "5 أيام", "12 يوم" / "1 day", "5 days".
String streakDays(int days, {required bool isArabic}) =>
    isArabic ? ArabicNoun.days.of(days) : (days == 1 ? '1 day' : '$days days');
