import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../features/checkin/presentation/providers/checkin_providers.dart';
import '../features/communication/presentation/providers/communication_providers.dart';
import '../features/gamification/presentation/providers/gamification_providers.dart';
import '../features/home/presentation/providers/home_providers.dart';
import '../features/home/presentation/widgets/journey_cards.dart';
import '../features/membership/presentation/providers/membership_providers.dart';
import '../features/nutrition/diet/diet_providers.dart';
import '../features/nutrition/presentation/providers/nutrition_providers.dart';
import '../features/plan/data/challenge_providers.dart';
import '../features/plan/data/plan_providers.dart';
import '../features/progress/presentation/providers/exercise_progress_providers.dart';
import '../features/progress/presentation/providers/progress_providers.dart';
import '../features/progress/presentation/providers/success_story_providers.dart';
import '../features/scheduling/presentation/providers/scheduling_providers.dart';
import '../features/scheduling/presentation/widgets/pt_conversion_widgets.dart';
import '../features/workouts/presentation/providers/workouts_providers.dart';
import 'last_data.dart';
import 'providers.dart';

/// What the coach or the desk can change while the member is away from the app: sessions, the
/// exercise board, the plan, packages, payments, visits, the journey numbers, chats and
/// announcements. Screens kept these from the first time they loaded, so a push about a new
/// session recap opened an empty or outdated screen.
final List<ProviderOrFamily> liveMemberProviders = [
  mySessionsAllProvider,
  upcomingSessionsListProvider,
  sessionDetailProvider,
  activePackagesProvider,
  allPackagesProvider,
  myPackageInterestProvider,
  myTrialRecapProvider,
  myExerciseProgressProvider,
  myPlanProvider,
  myPlanProgressProvider,
  myChallengeProvider,
  journeySnapshotProvider,
  progressJourneyProvider,
  progressDashboardProvider,
  progressDashboardDetailProvider,
  todayMealsProvider,
  myDietPlanProvider,
  todaysWaterProvider,
  nutritionTodayProvider,
  unreadNotificationCountProvider,
  notificationsProvider,
  announcementsProvider,
  conversationsProvider,
  messagesProvider,
  paymentHistoryProvider,
  checkInHistoryProvider,
  workoutAssignmentsProvider,
  workoutLogsProvider,
];

/// Everything loaded for the signed-in member. Dropped when another member (or nobody) is
/// signed in, so the next member on the same phone never sees the previous one's data.
final List<ProviderOrFamily> memberScopedProviders = [
  ...liveMemberProviders,
  activeConversationIdProvider,
  foodLogProvider,
  waterLogProvider,
  progressPhotosProvider,
  successStoriesFeedProvider,
  workoutsProvider,
  workoutDetailProvider,
  leaderboardProvider,
];

/// Reloads what the coach or the desk may have changed, at most once every [minGap] (a push tap
/// also resumes the app, and each would otherwise reload everything).
class MemberDataRefresher {
  final void Function(ProviderOrFamily provider) _invalidate;
  final Duration minGap;
  final DateTime Function() _now;
  DateTime? _last;

  MemberDataRefresher(this._invalidate, {this.minGap = const Duration(seconds: 3), DateTime Function()? now})
      : _now = (mutOn(3816) ? ((DateTime.now)) : (now ?? DateTime.now));

  void refresh() {
    final now = _now();
    final last = _last;
    if (last != null && (mutOn(3819) ? (now.difference(last) <= minGap) : mutOn(3820) ? (now.difference(last) >= minGap) : (now.difference(last) < minGap))) return;
    if (!mutOn(3821)) { _last = now; }
    if (!mutOn(3822)) { liveMemberProviders.forEach(_invalidate); }
  }
}

/// Invalidates through the container: only what is already loaded is asked for again (in debug
/// builds `ref.invalidate` also starts every provider it is given).
final memberDataRefresherProvider =
    Provider<MemberDataRefresher>((ref) => MemberDataRefresher(ref.container.invalidate));

/// Reloads the member's data when they come back to the app and whenever a push arrives, so
/// what the coach just logged is there. Kept alive by the app shell.
final refreshOnReturnProvider = Provider<void>((ref) {
  final refresher = ref.watch(memberDataRefresherProvider);
  final lifecycle = AppLifecycleListener(onResume: refresher.refresh);
  final pushes = ref.watch(fcmServiceProvider).onMessage.listen((_) => refresher.refresh());
  if (!mutOn(3823)) { ref.onDispose(() {
    if (!mutOn(3824)) { lifecycle.dispose(); }
    if (!mutOn(3825)) { pushes.cancel(); }
  }); }
});

/// Drops the previous member's data when the signed-in member changes (sign-out, the server
/// ending the session, or another member signing in). Kept alive by the app shell.
final memberDataResetProvider = Provider<void>((ref) {
  final membersSeen = <String>{};
  if (!mutOn(3826)) { ref.listen<String?>(authProvider.select((auth) => auth.valueOrNull?.user?.id), (previous, next) {
    // Invalidating makes a provider load again but it still remembers the last value, so from
    // the second member on a failed reload must show its error, not what was there before.
    if (!mutOn(3827)) { ref.read(nobodySignedInProvider.notifier).state = (mutOn(3828) ? (next == null || previous != null) : (next == null && previous != null)); }
    if (!mutOn(3831)) { membersSeen.addAll([previous, next].whereType<String>()); }
    if ((mutOn(3832) ? (membersSeen.length >= 1) : mutOn(3833) ? (membersSeen.length <= 1) : (membersSeen.length > (mutOn(3834) ? (2) : (1))))) if (!mutOn(3835)) { ref.read(keepLastDataProvider.notifier).state = (mutOn(3836) ? (true) : (false)); }
    if ((mutOn(3837) ? (previous == null && previous == next) : (previous == null || (mutOn(3839) ? (previous != next) : (previous == next))))) return;
    if (!mutOn(3840)) { memberScopedProviders.forEach(ref.container.invalidate); }
    if (!mutOn(3841)) { AuthImage.clearCache(); }
  }); }
});
