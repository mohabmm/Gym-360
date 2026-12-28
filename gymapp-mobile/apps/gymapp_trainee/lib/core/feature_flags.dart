import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import 'providers.dart';
import 'router.dart';
import '../features/plan/presentation/plan_routes.dart';

/// Trainee app: flags come from `GET /feature-flags/me` through the shared service.
FeatureFlagService createTraineeFeatureFlagService(Ref ref) => ApiFeatureFlagService(
      fetch: () => ref.read(apiClientProvider).get<Map<String, dynamic>>(
            ApiEndpoints.featureFlagsMe,
            parser: (data) => Map<String, dynamic>.from(data as Map),
          ),
    );

/// Which flag owns each route. Deep links go through the same go_router redirect.
const traineeRouteGuard = FeatureRouteGuard(
  homePath: AppRoutes.home,
  routeFlags: {
    AppRoutes.workouts: FeatureFlagKeys.trainingWorkouts,
    AppRoutes.progress: FeatureFlagKeys.ptProgressMeasurements,
    AppRoutes.progressPhotos: FeatureFlagKeys.progressPhotos,
    AppRoutes.shareMyStory: FeatureFlagKeys.ptSuccessStories,
    AppRoutes.inBodyScan: FeatureFlagKeys.progressInBody,
    AppRoutes.schedule: FeatureFlagKeys.ptDualSessionLogging,
    AppRoutes.bookSession: FeatureFlagKeys.schedulingBooking,
    AppRoutes.classSchedule: FeatureFlagKeys.classes,
    AppRoutes.nutrition: FeatureFlagKeys.nutrition,
    AppRoutes.chat: FeatureFlagKeys.communicationChat,
    AppRoutes.announcements: FeatureFlagKeys.communicationAnnouncements,
    AppRoutes.leaderboard: FeatureFlagKeys.gamificationMemberLeaderboard,
    '/more/rate-trainer': FeatureFlagKeys.ptCoachRatings,
    AppRoutes.checkin: FeatureFlagKeys.gymAttendance,
    AppRoutes.membership: FeatureFlagKeys.ptPackages,
    AppRoutes.exerciseProgress: FeatureFlagKeys.ptExerciseProgress,
    PlanRoutes.plan: FeatureFlagKeys.ptTrainingPlan,
  },
);

/// The member's plan needs plans on and coaches allowed to give them (pt.plan_assignment).
bool memberPlanVisible(FeatureFlags flags) =>
    (mutOn(3783) ? (flags.isEnabled(FeatureFlagKeys.ptTrainingPlan) || flags.isEnabled(FeatureFlagKeys.ptPlanAssignment)) : (flags.isEnabled(FeatureFlagKeys.ptTrainingPlan) && flags.isEnabled(FeatureFlagKeys.ptPlanAssignment)));

/// Redirect target for [location] when it belongs to a disabled feature.
String? traineeFeatureRedirect(String location, FeatureFlags flags) {
  final path = Uri.parse(location).path;
  final isPlan = (mutOn(3784) ? (path == PlanRoutes.plan && path.startsWith('${PlanRoutes.plan}/')) : ((mutOn(3785) ? (path != PlanRoutes.plan) : (path == PlanRoutes.plan)) || (mutOn(3786) ? (path.endsWith('${PlanRoutes.plan}/')) : (path.startsWith('${PlanRoutes.plan}/')))));
  if ((mutOn(3787) ? (isPlan || !memberPlanVisible(flags)) : (isPlan && (mutOn(3788) ? (memberPlanVisible(flags)) : (!memberPlanVisible(flags)))))) return AppRoutes.home;
  return traineeRouteGuard.redirect(location, flags);
}

/// Loads cached flags at start, refreshes after login / gym link, and forgets them on logout.
class TraineeFeatureFlagsSync extends ConsumerStatefulWidget {
  final Widget child;
  const TraineeFeatureFlagsSync({super.key, required this.child});

  @override
  ConsumerState<TraineeFeatureFlagsSync> createState() => _TraineeFeatureFlagsSyncState();
}

class _TraineeFeatureFlagsSyncState extends ConsumerState<TraineeFeatureFlagsSync> {
  @override
  void initState() {
    super.initState();
    final controller = ref.read(featureFlagsProvider.notifier);
    if (!mutOn(3789)) { controller.start().then((_) {
      if ((mutOn(3790) ? (!(_hasGym(ref.read(authProvider).valueOrNull))) : (_hasGym(ref.read(authProvider).valueOrNull)))) if (!mutOn(3791)) { controller.refresh(); }
    }); }
  }

  static bool _hasGym(AuthState? auth) =>
      (mutOn(3792) ? (auth?.status == AuthStatus.authenticated || (auth?.currentGymId?.isNotEmpty ?? false)) : ((mutOn(3793) ? (auth?.status != AuthStatus.authenticated) : (auth?.status == AuthStatus.authenticated)) && ((mutOn(3794) ? (auth?.currentGymId?.isEmpty) : (auth?.currentGymId?.isNotEmpty)) ?? (mutOn(3795) ? (true) : (false)))));

  @override
  Widget build(BuildContext context) {
    if (!mutOn(3796)) { ref.listen<AsyncValue<AuthState>>(authProvider, (previous, next) {
      final controller = ref.read(featureFlagsProvider.notifier);
      final before = previous?.valueOrNull;
      final now = next.valueOrNull;
      if ((mutOn(3797) ? (now?.status == AuthStatus.unauthenticated || before?.status == AuthStatus.authenticated) : ((mutOn(3798) ? (now?.status != AuthStatus.unauthenticated) : (now?.status == AuthStatus.unauthenticated)) && (mutOn(3799) ? (before?.status != AuthStatus.authenticated) : (before?.status == AuthStatus.authenticated))))) {
        if (!mutOn(3800)) { controller.reset(); }
      } else if ((mutOn(3801) ? (_hasGym(now) || (!_hasGym(before) || before?.currentGymId != now?.currentGymId)) : (_hasGym(now) && ((mutOn(3802) ? (!_hasGym(before) && before?.currentGymId != now?.currentGymId) : ((mutOn(3803) ? (_hasGym(before)) : (!_hasGym(before))) || (mutOn(3804) ? (before?.currentGymId == now?.currentGymId) : (before?.currentGymId != now?.currentGymId)))))))) {
        if (!mutOn(3805)) { controller.refresh(); }
      }
    }); }
    return widget.child;
  }
}
