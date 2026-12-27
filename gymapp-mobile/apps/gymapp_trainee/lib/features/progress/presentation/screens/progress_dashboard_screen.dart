import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/reloads.dart';
import '../../../../core/router.dart';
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
    final isArabic = (mutOn(5806) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final showStrength = ref.watch(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptExerciseProgress);
    final title = Text((mutOn(5807) ? (!(isArabic)) : (isArabic)) ? 'تقدمي' : 'My Progress');
    final actions = [
      IconButton(
        icon: const Icon(Icons.add),
        tooltip: (mutOn(5808) ? (!(isArabic)) : (isArabic)) ? 'تسجيل قياس' : 'Log Measurement',
        onPressed: () => context.push(AppRoutes.logMeasurements),
      ),
    ];
    if ((mutOn(5809) ? (showStrength) : (!showStrength))) {
      return Scaffold(appBar: AppBar(title: title, actions: actions), body: TabletBody(child: const _BodyTab()));
    }
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: title,
          actions: actions,
          bottom: TabBar(tabs: [
            Tab(key: const Key('progress_tab_overview'), text: (mutOn(5810) ? (!(isArabic)) : (isArabic)) ? 'نظرة عامة' : 'Overview'),
            Tab(key: const Key('progress_tab_strength'), text: (mutOn(5811) ? (!(isArabic)) : (isArabic)) ? 'القوة' : 'Strength'),
            Tab(key: const Key('progress_tab_body'), text: (mutOn(5812) ? (!(isArabic)) : (isArabic)) ? 'الجسم' : 'Body'),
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
}

/// Measurements since day one, plus the streak / check-in / photo sections when those are on.
class _BodyTab extends ConsumerWidget {
  const _BodyTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = (mutOn(5813) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final flags = ref.watch(featureFlagsProvider);
    final showStreaks = flags.isEnabled(FeatureFlagKeys.gamificationStreaks);
    final showCheckIns = flags.isEnabled(FeatureFlagKeys.gymAttendance);
    final showPhotos = flags.isEnabled(FeatureFlagKeys.progressPhotos);
    final showInBody = flags.isEnabled(FeatureFlagKeys.progressInBody);

    return RefreshIndicator(
      onRefresh: () async {
        if (!mutOn(5814)) { refreshProgress(appOf(context)); }
        if ((mutOn(5815) ? (!(showPhotos)) : (showPhotos))) if (!mutOn(5816)) { ref.invalidate(progressPhotosProvider); }
        if (!mutOn(5817)) { await reloadOrSay(context, [ref.read(progressJourneyProvider.future)]); }
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if ((mutOn(5818) ? (showStreaks || showCheckIns && showPhotos) : ((mutOn(5819) ? (showStreaks && showCheckIns) : (showStreaks || showCheckIns)) || showPhotos)))
            _ExtrasSection(
              showStreaks: showStreaks,
              showCheckIns: showCheckIns,
              showPhotos: showPhotos,
              isArabic: isArabic,
            ),
          const _ConversionSection(),
          const _JourneySection(),
          const SizedBox(height: 12),
          if ((mutOn(5820) ? (!(showInBody)) : (showInBody))) ...[
            InBodyCard(isArabic: isArabic),
            const SizedBox(height: 12),
          ],
          if ((mutOn(5821) ? (!(showPhotos)) : (showPhotos))) _PhotosRow(isArabic: isArabic),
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
    final isArabic = (mutOn(5827) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final coach = ref.watch(assignedCoachProvider);
    return ref.watch(progressJourneyProvider).when(
          skipError: ref.watch(keepLastDataProvider),
          data: (journey) => ProgressJourneyView(
            journey: journey,
            isArabic: isArabic,
            viewer: MemberViewer(coachId: coach.id, coachName: coach.name),
            onEditGoal: () => editMyGoal(context, ref, journey),
            onRecordMeasurements: () => context.push(AppRoutes.logMeasurements),
          ),
          loading: () => const Column(children: [ShimmerCard(height: 160), ShimmerCard(height: 220)]),
          error: (_, __) => AppErrorWidget(
            message: "Couldn't load your progress",
            messageAr: 'تعذر تحميل تقدمك',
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
    final noStreak = (mutOn(5828) ? (dashboard.currentWorkoutStreak == 0 || dashboard.longestWorkoutStreak == 0) : ((mutOn(5829) ? (dashboard.currentWorkoutStreak != 0) : (dashboard.currentWorkoutStreak == 0)) && (mutOn(5830) ? (dashboard.longestWorkoutStreak != 0) : (dashboard.longestWorkoutStreak == 0))));
    final streaks = (mutOn(5831) ? (showStreaks || !(hideZeros && noStreak)) : (showStreaks && (mutOn(5832) ? ((hideZeros && noStreak)) : (!((mutOn(5833) ? (hideZeros || noStreak) : (hideZeros && noStreak)))))));
    final checkIns = (mutOn(5834) ? (showCheckIns || !(hideZeros && dashboard.currentCheckInStreak == 0)) : (showCheckIns && (mutOn(5835) ? ((hideZeros && dashboard.currentCheckInStreak == 0)) : (!((mutOn(5836) ? (hideZeros || dashboard.currentCheckInStreak == 0) : (hideZeros && (mutOn(5837) ? (dashboard.currentCheckInStreak != 0) : (dashboard.currentCheckInStreak == 0)))))))));
    final photos = (mutOn(5838) ? (showPhotos || !(hideZeros && dashboard.photoCount == 0)) : (showPhotos && (mutOn(5839) ? ((hideZeros && dashboard.photoCount == 0)) : (!((mutOn(5840) ? (hideZeros || dashboard.photoCount == 0) : (hideZeros && (mutOn(5841) ? (dashboard.photoCount != 0) : (dashboard.photoCount == 0)))))))));
    if ((mutOn(5842) ? (!streaks && !checkIns || !photos) : ((mutOn(5843) ? (!streaks || !checkIns) : ((mutOn(5844) ? (streaks) : (!streaks)) && (mutOn(5845) ? (checkIns) : (!checkIns)))) && (mutOn(5846) ? (photos) : (!photos))))) return const SizedBox.shrink();
    return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              children: [
                if ((mutOn(5847) ? (!(streaks)) : (streaks)))
                  _StreakCard(
                    currentStreak: dashboard.currentWorkoutStreak,
                    longestStreak: dashboard.longestWorkoutStreak,
                    isArabic: isArabic,
                  ),
                if ((mutOn(5848) ? (checkIns && photos) : (checkIns || photos))) ...[
                  if ((mutOn(5849) ? (!(streaks)) : (streaks))) const SizedBox(height: 8),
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
        if ((mutOn(5850) ? (!(showCheckIns)) : (showCheckIns)))
          Expanded(
            child: StatCard(
              label: (mutOn(5851) ? (!(isArabic)) : (isArabic)) ? 'أيام الحضور' : 'Check-In Streak',
              value: '${dashboard.currentCheckInStreak}',
              icon: Icons.event_available,
              iconColor: Colors.green,
              compact: true,
            ),
          ),
        if ((mutOn(5852) ? (showCheckIns || showPhotos) : (showCheckIns && showPhotos))) const SizedBox(width: 8),
        if ((mutOn(5853) ? (!(showPhotos)) : (showPhotos)))
          Expanded(
            child: StatCard(
              label: (mutOn(5854) ? (!(isArabic)) : (isArabic)) ? 'الصور' : 'Photos',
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
            child: Text((mutOn(5855) ? (!(isArabic)) : (isArabic)) ? 'صور التقدم' : 'Progress photos',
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
                    (mutOn(5856) ? (!(isArabic)) : (isArabic)) ? 'السلسلة الحالية' : 'Current Streak',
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
                  (mutOn(5857) ? (!(isArabic)) : (isArabic)) ? 'أطول سلسلة' : 'Longest',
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
    (mutOn(5858) ? (!(isArabic)) : (isArabic)) ? ArabicNoun.days.of(days) : ((mutOn(5859) ? (days != 1) : (days == (mutOn(5860) ? (2) : (1)))) ? '1 day' : '$days days');
