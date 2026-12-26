import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/communication/presentation/providers/communication_providers.dart';
import '../features/home/presentation/providers/home_providers.dart';
import '../features/home/presentation/widgets/journey_cards.dart';
import '../features/membership/presentation/providers/membership_providers.dart';
import '../features/nutrition/diet/diet_providers.dart';
import '../features/nutrition/presentation/providers/nutrition_providers.dart';
import '../features/plan/data/challenge_providers.dart';
import '../features/plan/data/plan_providers.dart';
import '../features/progress/presentation/providers/exercise_progress_providers.dart';
import '../features/progress/presentation/providers/progress_providers.dart';
import '../features/scheduling/presentation/providers/scheduling_providers.dart';
import '../features/scheduling/presentation/widgets/pt_conversion_widgets.dart';
import 'providers.dart';

/// What the coach or the desk can change while the member is away from the app: sessions, the
/// exercise board, the plan, packages and the journey numbers. Screens kept these from the first
/// time they loaded, so a push about a new session recap opened an empty or outdated screen.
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
  todaysWaterProvider,
  nutritionTodayProvider,
  unreadNotificationCountProvider,
  notificationsProvider,
];

/// Reloads what the coach or the desk may have changed, at most once every [minGap] (a push tap
/// also resumes the app, and each would otherwise reload everything).
class MemberDataRefresher {
  final void Function(ProviderOrFamily provider) _invalidate;
  final Duration minGap;
  final DateTime Function() _now;
  DateTime? _last;

  MemberDataRefresher(this._invalidate, {this.minGap = const Duration(seconds: 3), DateTime Function()? now})
      : _now = now ?? DateTime.now;

  void refresh() {
    final now = _now();
    final last = _last;
    if (last != null && now.difference(last) < minGap) return;
    _last = now;
    liveMemberProviders.forEach(_invalidate);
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
  ref.onDispose(() {
    lifecycle.dispose();
    pushes.cancel();
  });
});
