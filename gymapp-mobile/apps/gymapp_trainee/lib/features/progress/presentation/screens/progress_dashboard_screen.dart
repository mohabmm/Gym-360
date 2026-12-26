import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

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
            Tab(key: const Key('progress_tab_overview'), text: isArabic ? 'نظرة عامة' : 'Overview'),
            Tab(key: const Key('progress_tab_strength'), text: isArabic ? 'القوة' : 'Strength'),
            Tab(key: const Key('progress_tab_body'), text: isArabic ? 'الجسم' : 'Body'),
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
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final flags = ref.watch(featureFlagsProvider);
    final showStreaks = flags.isEnabled(FeatureFlagKeys.gamificationStreaks);
    final showCheckIns = flags.isEnabled(FeatureFlagKeys.gymAttendance);
    final showPhotos = flags.isEnabled(FeatureFlagKeys.progressPhotos);
    final showInBody = flags.isEnabled(FeatureFlagKeys.progressInBody);

    return RefreshIndicator(
      onRefresh: () async {
        refreshProgress(ref);
        if (showPhotos) ref.invalidate(progressPhotosProvider);
        await ref.read(progressJourneyProvider.future);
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
          const _MotivationSection(),
          const _JourneySection(),
          const SizedBox(height: 12),
          if (showInBody) ...[
            InBodyCard(isArabic: isArabic),
            const SizedBox(height: 12),
          ],
          _QuickActions(showPhotos: showPhotos, isArabic: isArabic),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

/// Wins since day one, the check-in rhythm and (while the trial ends) "continue with your coach".
class _MotivationSection extends ConsumerWidget {
  const _MotivationSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final journey = ref.watch(progressJourneyProvider).valueOrNull;
    if (journey == null || journey.isEmpty) return const SizedBox.shrink();
    final strings = ProgressJourneyStrings(Localizations.localeOf(context).languageCode == 'ar');
    final now = DateTime.now();
    final cards = [
      ProgressWinsCard(journey: journey, strings: strings, now: now),
      NextCheckInCard(
        journey: journey,
        strings: strings,
        now: now,
        onLog: () => context.push(AppRoutes.logMeasurements),
      ),
      ProgressConversionCard(journey: journey, now: now),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [for (final card in cards) Padding(padding: const EdgeInsets.only(bottom: 12), child: card)],
    );
  }
}

/// Day one → now: hero, chart, comparison and check-ins (shared with the coach app).
class _JourneySection extends ConsumerWidget {
  const _JourneySection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final coach = ref.watch(assignedCoachProvider);
    return ref.watch(progressJourneyProvider).when(
          skipError: ref.watch(keepLastDataProvider),
          data: (journey) => ProgressJourneyView(
            journey: journey,
            isArabic: isArabic,
            viewer: MemberViewer(coachId: coach.id, coachName: coach.name),
            onEditGoal: () => editMyGoal(context, ref, journey),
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

class _QuickActions extends StatelessWidget {
  final bool showPhotos;
  final bool isArabic;

  const _QuickActions({required this.showPhotos, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _ActionCard(
            icon: Icons.straighten,
            label: isArabic ? 'سجّل قياساتك' : 'Log measurements',
            onTap: () => context.push(AppRoutes.logMeasurements),
          ),
        ),
        if (showPhotos) const SizedBox(width: 12),
        if (showPhotos)
          Expanded(
            child: _ActionCard(
              icon: Icons.photo_camera,
              label: isArabic ? 'صور التقدم' : 'Progress Photos',
              onTap: () => context.push(AppRoutes.progressPhotos),
            ),
          ),
      ],
    );
  }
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

class _ActionCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _ActionCard(
      {required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Icon(icon,
                  size: 28, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A streak length in words: "يومين", "5 أيام", "12 يوم" / "1 day", "5 days".
String streakDays(int days, {required bool isArabic}) =>
    isArabic ? ArabicNoun.days.of(days) : (days == 1 ? '1 day' : '$days days');
