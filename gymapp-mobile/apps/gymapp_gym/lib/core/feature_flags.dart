import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import 'providers.dart';
import 'router.dart';

/// Staff mobile app: flags come from `GET /feature-flags/me` through the shared service.
FeatureFlagService createStaffFeatureFlagService(Ref ref) =>
    ApiFeatureFlagService(
      fetch: () => ref.read(apiClientProvider).get<Map<String, dynamic>>(
            ApiEndpoints.featureFlagsMe,
            parser: (data) => Map<String, dynamic>.from(data as Map),
          ),
    );

/// Which flag owns each route. Deep links go through the same go_router redirect.
const staffRouteGuard = FeatureRouteGuard(
  homePath: RoutePaths.dashboard,
  routeFlags: {
    RoutePaths.classes: FeatureFlagKeys.classes,
    RoutePaths.exercises: FeatureFlagKeys.trainingWorkouts,
    RoutePaths.kiosk: FeatureFlagKeys.gymAttendance,
    '/checkin': FeatureFlagKeys.gymAttendance,
    RoutePaths.recordPayment: FeatureFlagKeys.gymFinance,
    RoutePaths.revenueDashboard: FeatureFlagKeys.gymFinance,
    RoutePaths.packageTemplates: FeatureFlagKeys.ptPackages,
    RoutePaths.assignPackage: FeatureFlagKeys.ptPackages,
    RoutePaths.activePackages: FeatureFlagKeys.ptPackages,
    RoutePaths.announcements: FeatureFlagKeys.communicationAnnouncements,
    RoutePaths.coachLeaderboard: FeatureFlagKeys.coachLeaderboard,
    '/gamification/ratings': FeatureFlagKeys.ptCoachRatings,
    RoutePaths.moderateTestimonials: FeatureFlagKeys.coachTestimonials,
    RoutePaths.moderateStories: FeatureFlagKeys.ptSuccessStories,
    RoutePaths.memberLeaderboard: FeatureFlagKeys.gamificationMemberLeaderboard,
    RoutePaths.permissionMatrix: FeatureFlagKeys.staffCustomPermissions,
    RoutePaths.branding: FeatureFlagKeys.gymBranding,
    RoutePaths.kioskPin: FeatureFlagKeys.gymAttendance,
    RoutePaths.ptTrials: FeatureFlagKeys.ptTrialEndAlerts,
    RoutePaths.ptReview: FeatureFlagKeys.ptDualSessionLogging,
    RoutePaths.ptDashboard: FeatureFlagKeys.ptOwnerDashboard,
    RoutePaths.ptInterests: FeatureFlagKeys.ptPackageInterest,
    RoutePaths.ptChallenge: FeatureFlagKeys.memFirstMonthChallenge,
  },
);

/// Loads cached flags at start, refreshes after login / gym switch, and forgets them on logout.
class StaffFeatureFlagsSync extends ConsumerStatefulWidget {
  final Widget child;
  const StaffFeatureFlagsSync({super.key, required this.child});

  @override
  ConsumerState<StaffFeatureFlagsSync> createState() =>
      _StaffFeatureFlagsSyncState();
}

class _StaffFeatureFlagsSyncState extends ConsumerState<StaffFeatureFlagsSync> {
  @override
  void initState() {
    super.initState();
    final controller = ref.read(featureFlagsProvider.notifier);
    if (!mutOn(14793)) { controller.start().then((_) {
      if ((mutOn(14794) ? (!(_hasGym(ref.read(authProvider).valueOrNull))) : (_hasGym(ref.read(authProvider).valueOrNull)))) if (!mutOn(14795)) { controller.refresh(); }
    }); }
  }

  static bool _hasGym(AuthState? auth) =>
      (mutOn(14796) ? (auth?.status == AuthStatus.authenticated ||
      (auth?.currentGymId?.isNotEmpty ?? false)) : ((mutOn(14797) ? (auth?.status != AuthStatus.authenticated) : (auth?.status == AuthStatus.authenticated)) &&
      ((mutOn(14798) ? (auth?.currentGymId?.isEmpty) : (auth?.currentGymId?.isNotEmpty)) ?? (mutOn(14799) ? (true) : (false)))));

  @override
  Widget build(BuildContext context) {
    if (!mutOn(14800)) { ref.listen<AsyncValue<AuthState>>(authProvider, (previous, next) {
      final controller = ref.read(featureFlagsProvider.notifier);
      final before = previous?.valueOrNull;
      final now = next.valueOrNull;
      if ((mutOn(14801) ? (now?.status == AuthStatus.unauthenticated ||
          before?.status == AuthStatus.authenticated) : ((mutOn(14802) ? (now?.status != AuthStatus.unauthenticated) : (now?.status == AuthStatus.unauthenticated)) &&
          (mutOn(14803) ? (before?.status != AuthStatus.authenticated) : (before?.status == AuthStatus.authenticated))))) {
        if (!mutOn(14804)) { controller.reset(); }
      } else if ((mutOn(14805) ? (_hasGym(now) ||
          (!_hasGym(before) || before?.currentGymId != now?.currentGymId)) : (_hasGym(now) &&
          ((mutOn(14806) ? (!_hasGym(before) && before?.currentGymId != now?.currentGymId) : ((mutOn(14807) ? (_hasGym(before)) : (!_hasGym(before))) || (mutOn(14808) ? (before?.currentGymId == now?.currentGymId) : (before?.currentGymId != now?.currentGymId)))))))) {
        if (!mutOn(14809)) { controller.refresh(); }
      }
    }); }
    return widget.child;
  }
}
