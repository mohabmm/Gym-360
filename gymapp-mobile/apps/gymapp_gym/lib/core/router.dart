import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../features/announcements/presentation/screens/announcement_list_screen.dart';
import '../features/announcements/presentation/screens/create_announcement_screen.dart';
import '../features/auth/presentation/screens/login_screen.dart';
import '../features/billing/presentation/screens/active_packages_screen.dart';
import '../features/billing/presentation/screens/assign_package_screen.dart';
import '../features/billing/presentation/screens/package_templates_screen.dart';
import '../features/billing/presentation/screens/record_payment_screen.dart';
import '../features/billing/presentation/screens/revenue_dashboard_screen.dart';
import '../features/checkin/presentation/screens/check_in_kiosk_screen.dart';
import '../features/checkin/presentation/screens/check_in_log_screen.dart';
import '../features/checkin/presentation/screens/manual_check_in_screen.dart';
import '../features/classes/presentation/screens/class_detail_screen.dart';
import '../features/classes/presentation/screens/class_list_screen.dart';
import '../features/classes/presentation/screens/create_class_screen.dart';
import '../features/dashboard/presentation/screens/gym_dashboard_screen.dart';
import '../features/exercises/presentation/screens/custom_exercise_screen.dart';
import '../features/exercises/presentation/screens/exercise_library_screen.dart';
import '../features/gamification/presentation/screens/coach_leaderboard_screen.dart';
import '../features/gamification/presentation/screens/member_leaderboard_screen.dart';
import '../features/gamification/presentation/screens/moderate_testimonials_screen.dart';
import '../features/success_stories/presentation/screens/moderate_stories_screen.dart';
import '../features/gamification/presentation/screens/trainer_ratings_detail_screen.dart';
import '../features/members/presentation/screens/add_member_screen.dart';
import '../features/members/presentation/screens/edit_member_screen.dart';
import '../features/members/presentation/screens/member_detail_screen.dart';
import '../features/members/presentation/screens/member_list_screen.dart';
import '../features/settings/presentation/screens/amenities_screen.dart';
import '../features/settings/presentation/screens/branding_screen.dart';
import '../features/settings/presentation/screens/gym_profile_screen.dart';
import '../features/settings/presentation/screens/gym_sections_screen.dart';
import '../features/settings/presentation/screens/kiosk_pin_screen.dart';
import '../features/settings/presentation/screens/testing_mode_screen.dart';
import '../features/settings/presentation/screens/notification_settings_screen.dart';
import '../features/settings/presentation/screens/seasonal_hours_screen.dart';
import '../features/settings/presentation/screens/session_policies_screen.dart';
import '../features/staff/presentation/screens/add_staff_screen.dart';
import '../features/staff/presentation/screens/permission_matrix_screen.dart';
import '../features/staff/presentation/screens/staff_list_screen.dart';
import '../features/trainers/presentation/screens/add_trainer_screen.dart';
import '../features/trainers/presentation/screens/pending_trainer_approval_screen.dart';
import '../features/trainers/presentation/screens/trainer_detail_screen.dart';
import '../features/trainers/presentation/screens/trainer_list_screen.dart';
import '../features/pt/presentation/screens/not_converted_trials_screen.dart';
import '../features/pt/presentation/screens/challenge_awards_screen.dart';
import '../features/pt/presentation/screens/package_interests_screen.dart';
import '../features/pt/presentation/screens/pt_dashboard_screen.dart';
import '../features/pt/presentation/screens/session_review_screen.dart';
import 'feature_flags.dart';
import 'permissions.dart';
import 'providers.dart';
import 'role_guard.dart';

// Route paths
abstract class RoutePaths {
  static const String login = '/login';
  static const String dashboard = '/';
  static const String members = '/members';
  static const String memberDetail = '/members/:id';
  static const String addMember = '/members/add';
  static const String editMember = '/members/:id/edit';
  static const String trainers = '/trainers';
  static const String trainerDetail = '/trainers/:id';
  static const String pendingTrainers = '/trainers/pending';
  static const String addTrainer = '/trainers/add';
  static const String classes = '/classes';
  static const String classDetail = '/classes/:id';
  static const String createClass = '/classes/create';
  static const String exercises = '/exercises';
  static const String customExercises = '/exercises/custom';
  static const String kiosk = '/kiosk';
  static const String manualCheckIn = '/checkin/manual';
  static const String checkInLog = '/checkin/log';
  static const String recordPayment = '/billing/record';
  static const String packageTemplates = '/billing/templates';
  static const String assignPackage = '/billing/assign';
  static const String activePackages = '/billing/packages';
  static const String revenueDashboard = '/billing/revenue';
  static const String announcements = '/announcements';
  static const String createAnnouncement = '/announcements/create';
  static const String coachLeaderboard = '/gamification/coaches';
  static const String trainerRatings = '/gamification/ratings/:id';
  static const String moderateTestimonials = '/gamification/testimonials';
  static const String moderateStories = '/progress/stories';
  static const String memberLeaderboard = '/gamification/members';
  static const String staff = '/staff';
  static const String addStaff = '/staff/add';
  static const String permissionMatrix = '/staff/permissions';
  static const String gymProfile = '/settings/profile';
  static const String branding = '/settings/branding';
  static const String amenities = '/settings/amenities';
  static const String notificationSettings = '/settings/notifications';
  static const String seasonalHours = '/settings/seasonal-hours';
  static const String gymSections = '/settings/sections';
  static const String sessionPolicies = '/settings/policies';
  static const String kioskPin = '/settings/kiosk-pin';
  static const String testingMode = '/settings/testing-mode';

  // PT module
  static const String ptTrials = '/pt/trials';
  static const String ptReview = '/pt/review';
  static const String ptDashboard = '/pt/dashboard';
  static const String ptInterests = '/pt/interests';
  static const String ptChallenge = '/pt/challenge';
}

/// Re-runs the router's redirect when the gym's flags really change, so an open screen whose
/// feature was switched off closes — without building a new GoRouter.
///
/// Flags are fetched again every 5 minutes and whenever the app comes back to the front, and
/// each fetch yields a new object even when nothing changed. Watching them in [routerProvider]
/// built a new router each time, which threw the desk back to the dashboard out of a
/// half-filled form (Add Member, Record Payment, …).
class _FlagsRefresh extends ChangeNotifier {
  _FlagsRefresh(Ref ref) {
    if (!mutOn(14961)) { ref.listen<FeatureFlags>(featureFlagsProvider, (previous, next) {
      if ((mutOn(14962) ? (mapEquals(previous?.values, next.values)) : (!mapEquals(previous?.values, next.values)))) if (!mutOn(14963)) { notifyListeners(); }
    }); }
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final authState = ref.watch(authProvider);
  // The redirect outlives this ref: the router on screen still redirects once more right
  // after a sign-in or sign-out, when a new router is about to take its place.
  final container = ref.container;
  final flagsRefresh = _FlagsRefresh(ref);
  if (!mutOn(14964)) { ref.onDispose(flagsRefresh.dispose); }

  return GoRouter(
    initialLocation: RoutePaths.dashboard,
    debugLogDiagnostics: (mutOn(14965) ? (false) : (true)),
    observers: [TelemetryNavigatorObserver(ref.read(telemetryServiceProvider))],
    refreshListenable: flagsRefresh,
    redirect: (context, state) {
      // Read at redirect time: the flags as they are now, not as they were when the router was built.
      final flags = container.read(featureFlagsProvider);
      final auth = authState.valueOrNull;
      final isLoggedIn = (mutOn(14966) ? (auth?.status != AuthStatus.authenticated) : (auth?.status == AuthStatus.authenticated));
      final isLoginPage = (mutOn(14967) ? (state.matchedLocation != RoutePaths.login) : (state.matchedLocation == RoutePaths.login));
      final isKioskPage = (mutOn(14968) ? (state.matchedLocation != RoutePaths.kiosk) : (state.matchedLocation == RoutePaths.kiosk));

      // Disabled features and pages this staff role may not use: back to the dashboard
      // (covers typed addresses and links too).
      String? guarded() {
        final location = state.uri.toString();
        return (mutOn(14969) ? ((roleRedirect(location, auth?.staffRole))) : (staffRouteGuard.redirect(location, flags) ?? roleRedirect(location, auth?.staffRole)));
      }

      // Allow kiosk if authenticated (and attendance is on for this gym)
      if ((mutOn(14970) ? (isKioskPage || isLoggedIn) : (isKioskPage && isLoggedIn))) return guarded();

      if ((mutOn(14971) ? (!isLoggedIn || !isLoginPage) : ((mutOn(14972) ? (isLoggedIn) : (!isLoggedIn)) && (mutOn(14973) ? (isLoginPage) : (!isLoginPage))))) return RoutePaths.login;
      if ((mutOn(14974) ? (isLoggedIn || isLoginPage) : (isLoggedIn && isLoginPage))) return RoutePaths.dashboard;
      return guarded();
    },
    routes: [
      // Login
      GoRoute(
        path: RoutePaths.login,
        builder: (context, state) => const LoginScreen(),
      ),

      // Main shell with bottom navigation
      ShellRoute(
        builder: (context, state, child) => MainShell(child: child),
        routes: [
          // Dashboard
          GoRoute(
            path: RoutePaths.dashboard,
            builder: (context, state) => const GymDashboardScreen(),
          ),

          // Members
          GoRoute(
            path: RoutePaths.members,
            builder: (context, state) => const MemberListScreen(),
          ),
          GoRoute(
            path: RoutePaths.addMember,
            builder: (context, state) => const AddMemberScreen(),
          ),
          GoRoute(
            path: RoutePaths.memberDetail,
            builder: (context, state) => MemberDetailScreen(
              memberId: state.pathParameters['id']!,
            ),
          ),
          GoRoute(
            path: RoutePaths.editMember,
            builder: (context, state) => EditMemberScreen(
              memberId: state.pathParameters['id']!,
            ),
          ),

          // Trainers
          GoRoute(
            path: RoutePaths.trainers,
            builder: (context, state) => const TrainerListScreen(),
          ),
          // `/trainers/pending` and `/trainers/add` must come before `/trainers/:id`, otherwise
          // go_router matches the dynamic route first and treats "pending"
          // as an id, routing to the trainer-detail screen.
          GoRoute(
            path: RoutePaths.pendingTrainers,
            builder: (context, state) => const PendingTrainerApprovalScreen(),
          ),
          GoRoute(
            path: RoutePaths.addTrainer,
            builder: (context, state) => const AddTrainerScreen(),
          ),
          GoRoute(
            path: RoutePaths.trainerDetail,
            builder: (context, state) => TrainerDetailScreen(
              trainerId: state.pathParameters['id']!,
            ),
          ),

          // Classes
          GoRoute(
            path: RoutePaths.classes,
            builder: (context, state) => const ClassListScreen(),
          ),
          GoRoute(
            path: RoutePaths.createClass,
            builder: (context, state) => const CreateClassScreen(),
          ),
          GoRoute(
            path: RoutePaths.classDetail,
            builder: (context, state) => ClassDetailScreen(
              classId: state.pathParameters['id']!,
            ),
          ),

          // Exercises
          GoRoute(
            path: RoutePaths.exercises,
            builder: (context, state) => const ExerciseLibraryScreen(),
          ),
          GoRoute(
            path: RoutePaths.customExercises,
            builder: (context, state) => const CustomExerciseScreen(),
          ),

          // Check-in
          GoRoute(
            path: RoutePaths.manualCheckIn,
            builder: (context, state) => const ManualCheckInScreen(),
          ),
          GoRoute(
            path: RoutePaths.checkInLog,
            builder: (context, state) => const CheckInLogScreen(),
          ),

          // Billing
          GoRoute(
            path: RoutePaths.recordPayment,
            builder: (context, state) => const RecordPaymentScreen(),
          ),
          GoRoute(
            path: RoutePaths.packageTemplates,
            builder: (context, state) => const PackageTemplatesScreen(),
          ),
          GoRoute(
            path: RoutePaths.assignPackage,
            builder: (context, state) =>
                AssignPackageScreen(initialMemberId: state.uri.queryParameters['memberId']),
          ),
          GoRoute(
            path: RoutePaths.activePackages,
            builder: (context, state) => const ActivePackagesScreen(),
          ),
          GoRoute(
            path: RoutePaths.revenueDashboard,
            builder: (context, state) => const RevenueDashboardScreen(),
          ),

          // Announcements
          GoRoute(
            path: RoutePaths.announcements,
            builder: (context, state) => const AnnouncementListScreen(),
          ),
          GoRoute(
            path: RoutePaths.createAnnouncement,
            builder: (context, state) => const CreateAnnouncementScreen(),
          ),

          // Gamification
          GoRoute(
            path: RoutePaths.coachLeaderboard,
            builder: (context, state) => const CoachLeaderboardScreen(),
          ),
          GoRoute(
            path: RoutePaths.trainerRatings,
            builder: (context, state) => TrainerRatingsDetailScreen(
              trainerId: state.pathParameters['id']!,
            ),
          ),
          GoRoute(
            path: RoutePaths.moderateTestimonials,
            builder: (context, state) => const ModerateTestimonialsScreen(),
          ),
          GoRoute(
            path: RoutePaths.moderateStories,
            builder: (context, state) => const ModerateStoriesScreen(),
          ),
          GoRoute(
            path: RoutePaths.memberLeaderboard,
            builder: (context, state) => const MemberLeaderboardScreen(),
          ),

          // Staff
          GoRoute(
            path: RoutePaths.staff,
            builder: (context, state) => const StaffListScreen(),
          ),
          GoRoute(
            path: RoutePaths.addStaff,
            builder: (context, state) => const AddStaffScreen(),
          ),
          GoRoute(
            path: RoutePaths.permissionMatrix,
            builder: (context, state) => const PermissionMatrixScreen(),
          ),

          // Settings
          GoRoute(
            path: RoutePaths.gymProfile,
            builder: (context, state) => const GymProfileScreen(),
          ),
          GoRoute(
            path: RoutePaths.branding,
            builder: (context, state) => const BrandingScreen(),
          ),
          GoRoute(
            path: RoutePaths.amenities,
            builder: (context, state) => const AmenitiesScreen(),
          ),
          GoRoute(
            path: RoutePaths.notificationSettings,
            builder: (context, state) => const NotificationSettingsScreen(),
          ),
          GoRoute(
            path: RoutePaths.seasonalHours,
            builder: (context, state) => const SeasonalHoursScreen(),
          ),
          GoRoute(
            path: RoutePaths.gymSections,
            builder: (context, state) => const GymSectionsScreen(),
          ),
          GoRoute(
            path: RoutePaths.sessionPolicies,
            builder: (context, state) => const SessionPoliciesScreen(),
          ),
          GoRoute(
            path: RoutePaths.kioskPin,
            builder: (context, state) => const KioskPinScreen(),
          ),
          GoRoute(
            path: RoutePaths.testingMode,
            builder: (context, state) => const TestingModeScreen(),
          ),
          GoRoute(
            path: RoutePaths.ptTrials,
            builder: (context, state) => const NotConvertedTrialsScreen(),
          ),
          GoRoute(
            path: RoutePaths.ptReview,
            builder: (context, state) => const SessionReviewScreen(),
          ),
          GoRoute(
            path: RoutePaths.ptDashboard,
            builder: (context, state) => const PtDashboardScreen(),
          ),
          GoRoute(
            path: RoutePaths.ptInterests,
            builder: (context, state) => const PackageInterestsScreen(),
          ),
          GoRoute(
            path: RoutePaths.ptChallenge,
            builder: (context, state) => const ChallengeAwardsScreen(),
          ),
        ],
      ),

      // Kiosk — full screen, no shell
      GoRoute(
        path: RoutePaths.kiosk,
        builder: (context, state) => const CheckInKioskScreen(),
      ),
    ],
  );
});

/// Main shell with bottom navigation bar.
class MainShell extends ConsumerStatefulWidget {
  final Widget child;

  const MainShell({super.key, required this.child});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  int _currentIndex = 0;

  // Main tabs: route, owning flag (null = always on), icons, labels.
  static const _allTabs =
      <(String, String?, IconData, IconData, String, String)>[
    (
      RoutePaths.dashboard,
      null,
      Icons.dashboard_outlined,
      Icons.dashboard,
      'الرئيسية',
      'Dashboard'
    ),
    (
      RoutePaths.members,
      null,
      Icons.people_outline,
      Icons.people,
      'الأعضاء',
      'Members'
    ),
    (
      RoutePaths.trainers,
      null,
      Icons.fitness_center_outlined,
      Icons.fitness_center,
      'المدربين',
      'Trainers'
    ),
    (
      RoutePaths.classes,
      FeatureFlagKeys.classes,
      Icons.event_outlined,
      Icons.event,
      'الحصص',
      'Classes'
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final isSuspended = ref.watch(gymSuspendedProvider);
    final isArabic = (mutOn(14975) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final flags = ref.watch(featureFlagsProvider);
    final tabs =
        _allTabs.where((t) => (mutOn(14976) ? (t.$2 == null && flags.isEnabled(t.$2!)) : (t.$2 == null || flags.isEnabled(t.$2!)))).toList();
    final mainRoutes = [for (final t in tabs) t.$1];

    // Update index based on current route. Match each tab to its route
    // prefix so pushed sub-screens (e.g. /members/:id) still highlight the
    // parent tab. Everything else falls through to the "More" tab.
    // Screens opened with context.push are imperative matches that the shell's
    // own GoRouterState does not reflect, so read the top-most leaf instead.
    final configuration =
        GoRouter.of(context).routerDelegate.currentConfiguration;
    final currentLocation = (mutOn(14978) ? (!(configuration.isEmpty)) : mutOn(14979) ? (configuration.isNotEmpty) : (configuration.isEmpty))
        ? GoRouterState.of(context).matchedLocation
        : configuration.last.matchedLocation;
    int matchedIndex = mainRoutes.length; // default: More
    for (int i = 0; i < mainRoutes.length; i++) {
      final route = mainRoutes[i];
      final isDashboard = (mutOn(14981) ? (route != RoutePaths.dashboard) : (route == RoutePaths.dashboard));
      if ((mutOn(14982) ? (!(isDashboard)) : (isDashboard))) {
        if ((mutOn(14983) ? (currentLocation != route) : (currentLocation == route))) {
          if (!mutOn(14984)) { matchedIndex = i; }
          break;
        }
      } else if ((mutOn(14985) ? (currentLocation == route &&
          currentLocation.startsWith('$route/')) : ((mutOn(14986) ? (currentLocation != route) : (currentLocation == route)) ||
          (mutOn(14987) ? (currentLocation.endsWith('$route/')) : (currentLocation.startsWith('$route/')))))) {
        if (!mutOn(14988)) { matchedIndex = i; }
        break;
      }
    }
    if (!mutOn(14989)) { _currentIndex = matchedIndex; }

    Widget body = widget.child;

    // Wrap with suspension banner for staff (read-only mode, not full block)
    if ((mutOn(14990) ? (!(isSuspended)) : (isSuspended))) {
      if (!mutOn(14991)) { body = GymSuspensionOverlay(
        isStaffApp: true,
        child: body,
      ); }
    }

    return Scaffold(
      body: body,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) {
          if ((mutOn(14992) ? (index <= mainRoutes.length) : mutOn(14993) ? (index >= mainRoutes.length) : (index < mainRoutes.length))) {
            if (!mutOn(14994)) { context.go(mainRoutes[index]); }
          } else {
            if (!mutOn(14995)) { _showMoreMenu(context, isArabic); }
          }
          if (!mutOn(14996)) { setState(() => _currentIndex = index); }
        },
        destinations: [
          for (final t in tabs)
            NavigationDestination(
              icon: Icon(t.$3),
              selectedIcon: Icon(t.$4),
              label: (mutOn(14997) ? (!(isArabic)) : (isArabic)) ? t.$5 : t.$6,
            ),
          NavigationDestination(
            icon: const Icon(Icons.more_horiz),
            selectedIcon: const Icon(Icons.more_horiz),
            label: (mutOn(14998) ? (!(isArabic)) : (isArabic)) ? 'المزيد' : 'More',
          ),
        ],
      ),
    );
  }

  void _showMoreMenu(BuildContext context, bool isArabic) {
    final role = ref.read(staffRoleProvider) ?? '';
    final flags = ref.read(featureFlagsProvider);
    bool on(String key) => flags.isEnabled(key);
    final isOwnerOrManager = StaffPermissions.hasPermission(role, StaffPermission.viewAnalytics);

    if (!mutOn(14999)) { showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      // A handle to drag, and never under the status bar or the notch.
      showDragHandle: true,
      useSafeArea: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: (mutOn(15000) ? (MainAxisSize.max) : (MainAxisSize.min)),
            children: [
              if ((mutOn(15001) ? (StaffPermissions.hasPermission(
                      role, StaffPermission.viewExercises) ||
                  on(FeatureFlagKeys.trainingWorkouts)) : (StaffPermissions.hasPermission(
                      role, StaffPermission.viewExercises) &&
                  on(FeatureFlagKeys.trainingWorkouts))))
                _MoreMenuItem(
                  icon: Icons.sports_gymnastics,
                  label: (mutOn(15002) ? (!(isArabic)) : (isArabic)) ? 'التمارين' : 'Exercises',
                  onTap: () {
                    if (!mutOn(15003)) { Navigator.pop(context); }
                    if (!mutOn(15004)) { context.push(RoutePaths.exercises); }
                  },
                ),
              if ((mutOn(15005) ? (StaffPermissions.hasPermission(
                      role, StaffPermission.viewRevenue) ||
                  on(FeatureFlagKeys.gymFinance)) : (StaffPermissions.hasPermission(
                      role, StaffPermission.viewRevenue) &&
                  on(FeatureFlagKeys.gymFinance))))
                _MoreMenuItem(
                  icon: Icons.monetization_on_outlined,
                  label: (mutOn(15006) ? (!(isArabic)) : (isArabic)) ? 'لوحة الإيرادات' : 'Revenue Dashboard',
                  onTap: () {
                    if (!mutOn(15007)) { Navigator.pop(context); }
                    if (!mutOn(15008)) { context.push(RoutePaths.revenueDashboard); }
                  },
                ),
              if ((mutOn(15009) ? (StaffPermissions.hasPermission(
                      role, StaffPermission.recordPayment) ||
                  on(FeatureFlagKeys.gymFinance)) : (StaffPermissions.hasPermission(
                      role, StaffPermission.recordPayment) &&
                  on(FeatureFlagKeys.gymFinance))))
                _MoreMenuItem(
                  icon: Icons.attach_money,
                  label: (mutOn(15010) ? (!(isArabic)) : (isArabic)) ? 'تسجيل دفع' : 'Record Payment',
                  onTap: () {
                    if (!mutOn(15011)) { Navigator.pop(context); }
                    if (!mutOn(15012)) { context.push(RoutePaths.recordPayment); }
                  },
                ),
              if ((mutOn(15013) ? (StaffPermissions.hasPermission(
                      role, StaffPermission.viewPayments) ||
                  on(FeatureFlagKeys.ptPackages)) : (StaffPermissions.hasPermission(
                      role, StaffPermission.viewPayments) &&
                  on(FeatureFlagKeys.ptPackages))))
                _MoreMenuItem(
                  icon: Icons.card_membership_outlined,
                  label: (mutOn(15014) ? (!(isArabic)) : (isArabic)) ? 'الباقات النشطة' : 'Active Packages',
                  onTap: () {
                    if (!mutOn(15015)) { Navigator.pop(context); }
                    if (!mutOn(15016)) { context.push(RoutePaths.activePackages); }
                  },
                ),
              if ((mutOn(15017) ? (StaffPermissions.hasPermission(
                      role, StaffPermission.assignPackage) ||
                  on(FeatureFlagKeys.ptPackages)) : (StaffPermissions.hasPermission(
                      role, StaffPermission.assignPackage) &&
                  on(FeatureFlagKeys.ptPackages))))
                _MoreMenuItem(
                  icon: Icons.assignment_outlined,
                  label: (mutOn(15018) ? (!(isArabic)) : (isArabic)) ? 'تعيين باقة' : 'Assign Package',
                  onTap: () {
                    if (!mutOn(15019)) { Navigator.pop(context); }
                    if (!mutOn(15020)) { context.push(RoutePaths.assignPackage); }
                  },
                ),
              if ((mutOn(15021) ? (StaffPermissions.hasPermission(
                      role, StaffPermission.managePackageTemplates) ||
                  on(FeatureFlagKeys.ptPackages)) : (StaffPermissions.hasPermission(
                      role, StaffPermission.managePackageTemplates) &&
                  on(FeatureFlagKeys.ptPackages))))
                _MoreMenuItem(
                  icon: Icons.layers_outlined,
                  label: (mutOn(15022) ? (!(isArabic)) : (isArabic)) ? 'قوالب الباقات' : 'Package Templates',
                  onTap: () {
                    if (!mutOn(15023)) { Navigator.pop(context); }
                    if (!mutOn(15024)) { context.push(RoutePaths.packageTemplates); }
                  },
                ),
              if ((mutOn(15025) ? (StaffPermissions.hasPermission(
                      role, StaffPermission.viewAnnouncements) ||
                  on(FeatureFlagKeys.communicationAnnouncements)) : (StaffPermissions.hasPermission(
                      role, StaffPermission.viewAnnouncements) &&
                  on(FeatureFlagKeys.communicationAnnouncements))))
                _MoreMenuItem(
                  icon: Icons.campaign_outlined,
                  label: (mutOn(15026) ? (!(isArabic)) : (isArabic)) ? 'الإعلانات' : 'Announcements',
                  onTap: () {
                    if (!mutOn(15027)) { Navigator.pop(context); }
                    if (!mutOn(15028)) { context.push(RoutePaths.announcements); }
                  },
                ),
              if ((mutOn(15029) ? (StaffPermissions.hasPermission(
                      role, StaffPermission.viewCheckInLog) ||
                  on(FeatureFlagKeys.gymAttendance)) : (StaffPermissions.hasPermission(
                      role, StaffPermission.viewCheckInLog) &&
                  on(FeatureFlagKeys.gymAttendance))))
                _MoreMenuItem(
                  icon: Icons.qr_code_scanner,
                  label: (mutOn(15030) ? (!(isArabic)) : (isArabic)) ? 'تسجيل الحضور' : 'Check-in',
                  onTap: () {
                    if (!mutOn(15031)) { Navigator.pop(context); }
                    if (!mutOn(15032)) { context.push(RoutePaths.checkInLog); }
                  },
                ),
              if ((mutOn(15033) ? (StaffPermissions.hasPermission(
                      role, StaffPermission.viewLeaderboards) ||
                  on(FeatureFlagKeys.coachLeaderboard)) : (StaffPermissions.hasPermission(
                      role, StaffPermission.viewLeaderboards) &&
                  on(FeatureFlagKeys.coachLeaderboard))))
                _MoreMenuItem(
                  icon: Icons.leaderboard_outlined,
                  label: (mutOn(15034) ? (!(isArabic)) : (isArabic)) ? 'لوحة المدربين' : 'Coach Leaderboard',
                  onTap: () {
                    if (!mutOn(15035)) { Navigator.pop(context); }
                    if (!mutOn(15036)) { context.push(RoutePaths.coachLeaderboard); }
                  },
                ),
              if ((mutOn(15037) ? (StaffPermissions.hasPermission(
                      role, StaffPermission.viewLeaderboards) ||
                  on(FeatureFlagKeys.gamificationMemberLeaderboard)) : (StaffPermissions.hasPermission(
                      role, StaffPermission.viewLeaderboards) &&
                  on(FeatureFlagKeys.gamificationMemberLeaderboard))))
                _MoreMenuItem(
                  icon: Icons.emoji_events_outlined,
                  label: (mutOn(15038) ? (!(isArabic)) : (isArabic)) ? 'ترتيب الأعضاء' : 'Member Leaderboard',
                  onTap: () {
                    if (!mutOn(15039)) { Navigator.pop(context); }
                    if (!mutOn(15040)) { context.push(RoutePaths.memberLeaderboard); }
                  },
                ),
              if ((mutOn(15041) ? (StaffPermissions.hasPermission(
                      role, StaffPermission.moderateTestimonials) ||
                  on(FeatureFlagKeys.coachTestimonials)) : (StaffPermissions.hasPermission(
                      role, StaffPermission.moderateTestimonials) &&
                  on(FeatureFlagKeys.coachTestimonials))))
                _MoreMenuItem(
                  icon: Icons.reviews_outlined,
                  label: (mutOn(15042) ? (!(isArabic)) : (isArabic))
                      ? 'مراجعة آراء العملاء'
                      : 'Moderate Testimonials',
                  onTap: () {
                    if (!mutOn(15043)) { Navigator.pop(context); }
                    if (!mutOn(15044)) { context.push(RoutePaths.moderateTestimonials); }
                  },
                ),
              if ((mutOn(15045) ? (StaffPermissions.hasPermission(
                      role, StaffPermission.moderateTestimonials) ||
                  on(FeatureFlagKeys.ptSuccessStories)) : (StaffPermissions.hasPermission(
                      role, StaffPermission.moderateTestimonials) &&
                  on(FeatureFlagKeys.ptSuccessStories))))
                _MoreMenuItem(
                  icon: Icons.auto_awesome_outlined,
                  label: (mutOn(15046) ? (!(isArabic)) : (isArabic)) ? 'قصص النجاح' : 'Success stories',
                  onTap: () {
                    if (!mutOn(15047)) { Navigator.pop(context); }
                    if (!mutOn(15048)) { context.push(RoutePaths.moderateStories); }
                  },
                ),
              if ((mutOn(15049) ? (!(on(FeatureFlagKeys.ptTrialEndAlerts))) : (on(FeatureFlagKeys.ptTrialEndAlerts))))
                _MoreMenuItem(
                  icon: Icons.hourglass_bottom,
                  label: (mutOn(15050) ? (!(isArabic)) : (isArabic))
                      ? 'أنهوا التجربة ولم يشتركوا'
                      : 'Finished trials',
                  onTap: () {
                    if (!mutOn(15051)) { Navigator.pop(context); }
                    if (!mutOn(15052)) { context.push(RoutePaths.ptTrials); }
                  },
                ),
              if ((mutOn(15053) ? (!(on(FeatureFlagKeys.ptPackageInterest))) : (on(FeatureFlagKeys.ptPackageInterest))))
                _MoreMenuItem(
                  icon: Icons.thumb_up_alt_outlined,
                  label: (mutOn(15054) ? (!(isArabic)) : (isArabic)) ? 'مهتمون بالباقات' : 'Interested in a package',
                  onTap: () {
                    if (!mutOn(15055)) { Navigator.pop(context); }
                    if (!mutOn(15056)) { context.push(RoutePaths.ptInterests); }
                  },
                ),
              if ((mutOn(15057) ? (on(FeatureFlagKeys.ptTrainingPlan) || on(FeatureFlagKeys.memFirstMonthChallenge)) : (on(FeatureFlagKeys.ptTrainingPlan) && on(FeatureFlagKeys.memFirstMonthChallenge))))
                _MoreMenuItem(
                  icon: Icons.emoji_events_outlined,
                  label: (mutOn(15058) ? (!(isArabic)) : (isArabic)) ? 'مكافآت الشهر الأول' : 'First-month rewards',
                  onTap: () {
                    if (!mutOn(15059)) { Navigator.pop(context); }
                    if (!mutOn(15060)) { context.push(RoutePaths.ptChallenge); }
                  },
                ),
              if ((mutOn(15061) ? (!(on(FeatureFlagKeys.ptDualSessionLogging))) : (on(FeatureFlagKeys.ptDualSessionLogging))))
                _MoreMenuItem(
                  icon: Icons.fact_check_outlined,
                  label: (mutOn(15062) ? (!(isArabic)) : (isArabic)) ? 'حصص للمراجعة' : 'Sessions to review',
                  onTap: () {
                    if (!mutOn(15063)) { Navigator.pop(context); }
                    if (!mutOn(15064)) { context.push(RoutePaths.ptReview); }
                  },
                ),
              if ((mutOn(15065) ? (isOwnerOrManager || on(FeatureFlagKeys.ptOwnerDashboard)) : (isOwnerOrManager && on(FeatureFlagKeys.ptOwnerDashboard))))
                _MoreMenuItem(
                  icon: Icons.insights_outlined,
                  label: (mutOn(15066) ? (!(isArabic)) : (isArabic)) ? 'لوحة التدريب الشخصي' : 'PT dashboard',
                  onTap: () {
                    if (!mutOn(15067)) { Navigator.pop(context); }
                    if (!mutOn(15068)) { context.push(RoutePaths.ptDashboard); }
                  },
                ),
              if ((mutOn(15069) ? (!(StaffPermissions.hasPermission(
                  role, StaffPermission.viewStaff))) : (StaffPermissions.hasPermission(
                  role, StaffPermission.viewStaff))))
                _MoreMenuItem(
                  icon: Icons.admin_panel_settings_outlined,
                  label: (mutOn(15070) ? (!(isArabic)) : (isArabic)) ? 'الموظفين' : 'Staff',
                  onTap: () {
                    if (!mutOn(15071)) { Navigator.pop(context); }
                    if (!mutOn(15072)) { context.push(RoutePaths.staff); }
                  },
                ),
              _MoreMenuItem(
                icon: Icons.settings_outlined,
                label: (mutOn(15073) ? (!(isArabic)) : (isArabic)) ? 'الإعدادات' : 'Settings',
                onTap: () {
                  if (!mutOn(15074)) { Navigator.pop(context); }
                  if (!mutOn(15075)) { context.push(RoutePaths.gymProfile); }
                },
              ),
            ],
          ),
        ),
      ),
    ); }
  }
}

class _MoreMenuItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _MoreMenuItem({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon),
      title: Text(label),
      onTap: onTap,
    );
  }
}
