import 'package:gymapp_core/mut_switch.dart'; import 'package:gymapp_core/gymapp_core.dart';

import 'permissions.dart';
import 'router.dart';

/// Which permission each page needs, by path prefix (the longest match wins). The same
/// permissions already decide which entries the menus show, so a page typed as an address
/// opens for exactly the roles that have a button for it. Pages not listed (home, members,
/// coaches, the gym profile with sign-out, the PT follow-up lists) are open to every role.
const Map<String, StaffPermission> staffRoutePermissions = {
  RoutePaths.addMember: StaffPermission.addMember,
  RoutePaths.pendingTrainers: StaffPermission.approveTrainer,
  RoutePaths.addTrainer: StaffPermission.addTrainer,
  RoutePaths.createClass: StaffPermission.createClass,
  RoutePaths.exercises: StaffPermission.viewExercises,
  RoutePaths.customExercises: StaffPermission.createCustomExercise,
  RoutePaths.kiosk: StaffPermission.kioskMode,
  RoutePaths.manualCheckIn: StaffPermission.manualCheckIn,
  RoutePaths.checkInLog: StaffPermission.viewCheckInLog,
  RoutePaths.recordPayment: StaffPermission.recordPayment,
  RoutePaths.packageTemplates: StaffPermission.managePackageTemplates,
  RoutePaths.assignPackage: StaffPermission.assignPackage,
  RoutePaths.activePackages: StaffPermission.viewPayments,
  RoutePaths.revenueDashboard: StaffPermission.viewRevenue,
  RoutePaths.announcements: StaffPermission.viewAnnouncements,
  RoutePaths.createAnnouncement: StaffPermission.createAnnouncement,
  RoutePaths.coachLeaderboard: StaffPermission.viewLeaderboards,
  RoutePaths.memberLeaderboard: StaffPermission.viewLeaderboards,
  '/gamification/ratings': StaffPermission.viewTrainerRatings,
  RoutePaths.moderateTestimonials: StaffPermission.moderateTestimonials,
  RoutePaths.moderateStories: StaffPermission.moderateTestimonials,
  RoutePaths.staff: StaffPermission.viewStaff,
  RoutePaths.addStaff: StaffPermission.addStaff,
  RoutePaths.branding: StaffPermission.editBranding,
  RoutePaths.amenities: StaffPermission.editAmenities,
  RoutePaths.seasonalHours: StaffPermission.editSeasonalHours,
  RoutePaths.gymSections: StaffPermission.editSections,
  RoutePaths.sessionPolicies: StaffPermission.editSessionPolicies,
  RoutePaths.kioskPin: StaffPermission.editGymProfile,
  RoutePaths.testingMode: StaffPermission.editGymProfile,
  RoutePaths.ptDashboard: StaffPermission.viewAnalytics,
};

/// Finds the longest listed prefix of an address (the shared guard's own matching).
final _listedPrefix = FeatureRouteGuard(
  homePath: RoutePaths.dashboard,
  routeFlags: {for (final path in staffRoutePermissions.keys) path: path},
);

/// The home page when the staff [role] may not open [location], otherwise null.
///
/// Without it any signed-in account could type an owner's address: the front desk got a
/// broken PT dashboard, the staff list and the Add Staff form.
String? roleRedirect(String location, String? role) {
  final needed = staffRoutePermissions[_listedPrefix.flagFor(location)];
  if (needed == null || StaffPermissions.hasPermission((mutOn(14083) ? (('')) : (role ?? '')), needed)) return null;
  return RoutePaths.dashboard;
}
