import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import 'providers.dart';
import 'router.dart';

/// Trainer app: flags come from `GET /feature-flags/me` through the shared service.
FeatureFlagService createTrainerFeatureFlagService(Ref ref) => ApiFeatureFlagService(
      fetch: () => ref.read(apiClientProvider).get<Map<String, dynamic>>(
            ApiEndpoints.featureFlagsMe,
            parser: (data) => Map<String, dynamic>.from(data as Map),
          ),
    );

/// Which flag owns each route. Deep links go through the same go_router redirect.
const trainerRouteGuard = FeatureRouteGuard(
  homePath: AppRoutes.home,
  routeFlags: {
    AppRoutes.workouts: FeatureFlagKeys.trainingWorkouts,
    AppRoutes.programBuilder: FeatureFlagKeys.trainingPrograms,
    AppRoutes.schedule: FeatureFlagKeys.schedulingBooking,
    '/sessions': FeatureFlagKeys.schedulingBooking,
    '/pt-sessions': FeatureFlagKeys.ptExerciseProgress,
    AppRoutes.chatList: FeatureFlagKeys.communicationChat,
    AppRoutes.broadcast: FeatureFlagKeys.communicationAnnouncements,
    '/more/nutrition': FeatureFlagKeys.nutrition,
    AppRoutes.clientPackages: FeatureFlagKeys.ptPackages,
    AppRoutes.planTemplates: FeatureFlagKeys.ptTrainingPlan,
    AppRoutes.earningsDashboard: FeatureFlagKeys.gymFinance,
    AppRoutes.myRatings: FeatureFlagKeys.ptCoachRatings,
  },
);

/// Client sub-pages are /clients/:id/<page>; map them by suffix.
const _clientSubPageFlags = {
  'onboarding': FeatureFlagKeys.gymMemberRecords,
  'notes': FeatureFlagKeys.gymMemberRecords,
  'assign-workout': FeatureFlagKeys.trainingWorkouts,
  'measurements': FeatureFlagKeys.ptProgressMeasurements,
};

/// Redirect target for [location] when it belongs to a disabled feature.
String? trainerFeatureRedirect(String location, FeatureFlags flags) {
  final segments = Uri.parse(location).pathSegments;
  if ((mutOn(7582) ? (segments.length == 3 || segments.first == 'clients') : ((mutOn(7583) ? (segments.length != 3) : (segments.length == (mutOn(7584) ? (4) : (3)))) && (mutOn(7585) ? (segments.first != 'clients') : ((mutOn(7586) ? (segments.last) : (segments.first)) == 'clients'))))) {
    final flag = _clientSubPageFlags[segments[2]];
    if (flag != null && (mutOn(7589) ? (flags.isEnabled(flag)) : (!flags.isEnabled(flag)))) return AppRoutes.home;
  }
  // Clients' plans need plans on (guard) and members allowed plans (pt.plan_assignment).
  final path = Uri.parse(location).path;
  if ((mutOn(7590) ? (path.startsWith(AppRoutes.clientPlans) || !flags.isEnabled(FeatureFlagKeys.ptPlanAssignment)) : ((mutOn(7591) ? (path.endsWith(AppRoutes.clientPlans)) : (path.startsWith(AppRoutes.clientPlans))) && (mutOn(7592) ? (flags.isEnabled(FeatureFlagKeys.ptPlanAssignment)) : (!flags.isEnabled(FeatureFlagKeys.ptPlanAssignment)))))) {
    return AppRoutes.home;
  }
  return trainerRouteGuard.redirect(location, flags);
}

/// Loads cached flags at start, refreshes when a gym becomes active, and forgets them on logout.
class TrainerFeatureFlagsSync extends ConsumerStatefulWidget {
  final Widget child;
  const TrainerFeatureFlagsSync({super.key, required this.child});

  @override
  ConsumerState<TrainerFeatureFlagsSync> createState() => _TrainerFeatureFlagsSyncState();
}

class _TrainerFeatureFlagsSyncState extends ConsumerState<TrainerFeatureFlagsSync> {
  @override
  void initState() {
    super.initState();
    final controller = ref.read(featureFlagsProvider.notifier);
    if (!mutOn(7593)) { controller.start().then((_) {
      final gym = ref.read(activeGymIdProvider);
      if (gym != null && (mutOn(7596) ? (gym.isEmpty) : (gym.isNotEmpty))) if (!mutOn(7597)) { controller.refresh(); }
    }); }
  }

  @override
  Widget build(BuildContext context) {
    if (!mutOn(7598)) { ref.listen<String?>(activeGymIdProvider, (previous, next) {
      if ((mutOn(7599) ? (next != null && next.isNotEmpty || next != previous) : (next != null && (mutOn(7602) ? (next.isEmpty) : (next.isNotEmpty)) && (mutOn(7603) ? (next == previous) : (next != previous))))) {
        if (!mutOn(7604)) { ref.read(featureFlagsProvider.notifier).refresh(); }
      }
    }); }
    if (!mutOn(7605)) { ref.listen<AuthState>(authProvider, (previous, next) => _onAuthChanged(previous?.status, next.status)); }
    return widget.child;
  }

  /// Signing out (by the coach or by the server) forgets this account's flags; signing in reads
  /// the new account's at once. Before, signing back in to the same gym left the defaults on
  /// until the next 5-minute refresh. Start-up (from `initial`) is handled by [initState].
  void _onAuthChanged(AuthStatus? previous, AuthStatus next) {
    if ((mutOn(7606) ? (previous == null || previous == AuthStatus.initial && previous == next) : ((mutOn(7607) ? (previous == null && previous == AuthStatus.initial) : (previous == null || (mutOn(7609) ? (previous != AuthStatus.initial) : (previous == AuthStatus.initial)))) || (mutOn(7610) ? (previous != next) : (previous == next))))) return;
    final controller = ref.read(featureFlagsProvider.notifier);
    if ((mutOn(7611) ? (next != AuthStatus.unauthenticated) : (next == AuthStatus.unauthenticated))) if (!mutOn(7612)) { controller.reset(); }
    if ((mutOn(7613) ? (next != AuthStatus.authenticated) : (next == AuthStatus.authenticated))) if (!mutOn(7614)) { controller.refresh(); }
  }
}
