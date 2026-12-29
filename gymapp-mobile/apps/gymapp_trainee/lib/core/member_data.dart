import 'dart:async';

import 'package:flutter/widgets.dart';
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
import 'net_watch.dart';
import 'providers.dart';
import 'router.dart';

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
  foodLogProvider,
  waterLogProvider,
  progressPhotosProvider,
  successStoriesFeedProvider,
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
  final DateTime _started;
  DateTime? _last;
  Timer? _again;

  MemberDataRefresher(this._invalidate, {this.minGap = const Duration(seconds: 3), DateTime Function()? now})
      : _now = now ?? DateTime.now,
        _started = (now ?? DateTime.now)();

  void refresh() {
    final now = _now();
    final last = _last;
    if (last != null && now.difference(last) < minGap) return;
    _last = now;
    liveMemberProviders.forEach(_invalidate);
  }

  /// The member moves to another tab. A browser gets no pushes, so what was read more than a few
  /// seconds ago is read again.
  void refreshIfOld() {
    if (_now().difference(_last ?? _started) >= const Duration(seconds: 20)) refresh();
  }

  /// A push goes out together with what it tells of, and the package is counted some seconds later:
  /// read once now and once more when it is.
  void refreshNowAndSoon() {
    refresh();
    _again?.cancel();
    _again = Timer(const Duration(seconds: 15), () => liveMemberProviders.forEach(_invalidate));
  }

  void dispose() => _again?.cancel();
}

/// Invalidates through the container: only what is already loaded is asked for again (in debug
/// builds `ref.invalidate` also starts every provider it is given).
final memberDataRefresherProvider = Provider<MemberDataRefresher>((ref) {
  final refresher = MemberDataRefresher(ref.container.invalidate);
  ref.onDispose(refresher.dispose);
  return refresher;
});

/// Reloads the member's data when they come back to the app and whenever a push arrives, so
/// what the coach just logged is there. Kept alive by the app shell.
final refreshOnReturnProvider = Provider<void>((ref) {
  final refresher = ref.watch(memberDataRefresherProvider);
  final lifecycle = AppLifecycleListener(onResume: () {
    refresher.refresh();
    // Someone the gym removed may have been taken back meanwhile.
    final auth = ref.read(authProvider.notifier);
    if (ref.read(authProvider).valueOrNull?.user?.hasLeftTheGym ?? false) unawaited(auth.askWhichGym());
  });
  final pushes = ref.watch(fcmServiceProvider).onMessage.listen((_) => refresher.refreshNowAndSoon());
  ref.onDispose(() {
    lifecycle.dispose();
    pushes.cancel();
  });
});

/// While the server cannot be reached one small question goes out every few seconds; the first
/// answer to anything reloads what the member is looking at. Kept alive by the app shell.
final refreshWhenBackOnlineProvider = Provider<void>((ref) {
  Timer? asking;
  ref.listen<bool>(serverReachableProvider, (_, reachable) {
    asking?.cancel();
    if (reachable) return ref.read(memberDataRefresherProvider).refresh();
    asking = Timer.periodic(const Duration(seconds: 10), (_) => unawaited(_knock(ref.read(apiClientProvider))));
  });
  ref.onDispose(() => asking?.cancel());
});

Future<void> _knock(ApiClient api) async {
  try {
    await api.get(ApiEndpoints.notificationsUnreadCount, parser: (data) => data);
  } on ApiException {
    // Still gone: asked again in a few seconds.
  }
}

/// The gym removed the member, or another one took them in, while the app was open: asks again who
/// they are instead of going on with the sessions of the old gym. Kept alive by the app shell.
final gymStandingProvider = Provider<void>((ref) {
  ref.listen<int>(notAMemberProvider, (_, __) => unawaited(ref.read(authProvider.notifier).askWhichGym()));
  ref.listen<bool>(startingOverProvider, (_, starting) => starting ? ref.read(routerProvider).go(AppRoutes.home) : null);
});

/// Drops the previous member's data when the signed-in member changes (sign-out, the server
/// ending the session, or another member signing in). Kept alive by the app shell.
final memberDataResetProvider = Provider<void>((ref) {
  final membersSeen = <String>{};
  ref.listen<String?>(authProvider.select((auth) => auth.valueOrNull?.user?.id), (previous, next) {
    // Invalidating makes a provider load again but it still remembers the last value, so from
    // the second member on a failed reload must show its error, not what was there before.
    ref.read(nobodySignedInProvider.notifier).state = next == null && previous != null;
    membersSeen.addAll([previous, next].whereType<String>());
    if (membersSeen.length > 1) ref.read(keepLastDataProvider.notifier).state = false;
    if (previous == null || previous == next) return;
    memberScopedProviders.forEach(ref.container.invalidate);
    AuthImage.clearCache();
  });
});
