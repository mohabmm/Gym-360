import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart'
    show FeatureFlagKeys, TelemetryNavigatorObserver, featureFlagsProvider;

import 'feature_flags.dart';

import 'providers.dart';
import '../features/auth/presentation/screens/login_screen.dart';
import '../features/auth/presentation/screens/register_screen.dart';
import '../features/auth/presentation/screens/consent_screen.dart';
import '../features/auth/presentation/screens/profile_setup_screen.dart';
import '../features/auth/presentation/screens/link_gym_screen.dart';
import '../features/home/presentation/screens/home_screen.dart';
import '../features/workouts/presentation/screens/exercise_library_screen.dart';
import '../features/workouts/presentation/screens/workout_preview_screen.dart';
import '../features/workouts/presentation/screens/workout_history_screen.dart';
import '../features/progress/presentation/screens/progress_dashboard_screen.dart';
import '../features/progress/presentation/screens/exercise_progress_screen.dart';
import '../features/progress/presentation/screens/session_progress_screen.dart';
import '../features/progress/presentation/screens/log_weight_screen.dart';
import '../features/progress/presentation/screens/log_measurements_screen.dart';
import '../features/progress/presentation/screens/inbody_scan_screen.dart';
import '../features/progress/presentation/screens/progress_photos_screen.dart';
import '../features/progress/presentation/screens/share_my_story_screen.dart';
import '../features/scheduling/presentation/widgets/awaiting_coach_view.dart';
import '../features/scheduling/presentation/screens/upcoming_sessions_screen.dart';
import '../features/scheduling/presentation/screens/pt_sessions_screen.dart';
import '../features/scheduling/presentation/screens/book_session_screen.dart';
import '../features/scheduling/presentation/screens/session_feedback_screen.dart';
import '../features/scheduling/presentation/screens/session_detail_screen.dart';
import '../features/scheduling/presentation/screens/class_schedule_screen.dart';
import '../features/nutrition/presentation/screens/nutrition_log_screen.dart';
import '../features/nutrition/presentation/screens/water_tracker_screen.dart';
import '../features/nutrition/presentation/screens/meal_plan_screen.dart';
import '../features/communication/presentation/screens/chat_screen.dart';
import '../features/communication/presentation/screens/notifications_screen.dart';
import '../features/communication/presentation/screens/announcements_screen.dart';
import '../features/gamification/presentation/screens/leaderboard_screen.dart';
import '../features/gamification/presentation/screens/trainer_public_profile_screen.dart';
import '../features/gamification/presentation/screens/rate_trainer_screen.dart';
import '../features/settings/presentation/screens/settings_screen.dart';
import '../features/checkin/presentation/screens/checkin_screen.dart';
import '../features/membership/presentation/screens/membership_screen.dart';
import '../features/more/presentation/more_screen.dart';
import '../features/plan/presentation/my_plan_screen.dart';
import '../features/plan/presentation/plan_routes.dart';
import '../features/plan/presentation/plan_day_screen.dart';
import 'shell_screen.dart';
import '../features/progress/presentation/screens/trial_complete_screen.dart';

// Route paths
class AppRoutes {
  AppRoutes._();

  static const String login = '/login';
  static const String register = '/register';
  static const String consent = '/consent';
  static const String profileSetup = '/profile-setup';
  static const String linkGym = '/link-gym';

  static const String home = '/';
  static const String workouts = '/workouts';
  static const String exerciseLibrary = '/workouts/exercises';
  static const String workoutPreview = '/workouts/view';
  static const String workoutHistory = '/workouts/history';

  static const String progress = '/progress';
  static const String logWeight = '/progress/weight';
  static const String logMeasurements = '/progress/measurements';
  static const String progressPhotos = '/progress/photos';
  static const String inBodyScan = '/progress/inbody';
  static const String trialComplete = '/progress/trial-complete';
  static const String shareMyStory = '/progress/share-story';

  static const String schedule = '/schedule';
  static const String bookSession = '/schedule/book';
  static const String sessionFeedback = '/schedule/feedback/:sessionId';
  static const String sessionDetail = '/schedule/sessions/:sessionId';
  static const String classSchedule = '/schedule/classes';

  static const String more = '/more';
  static const String nutrition = '/more/nutrition';
  static const String waterTracker = '/more/nutrition/water';
  static const String mealPlan = '/more/nutrition/meal-plan';
  static const String chat = '/more/chat';
  static const String notifications = '/more/notifications';
  static const String announcements = '/more/announcements';
  static const String leaderboard = '/more/leaderboard';
  static const String trainerProfile = '/more/trainer/:trainerId';
  static const String rateTrainer = '/more/rate-trainer/:sessionId';
  static const String settings = '/more/settings';
  static const String checkin = '/more/checkin';
  static const String membership = '/more/membership';
  static const String exerciseProgress = '/more/exercise-progress';
  static const String exerciseProgressSession = '/more/exercise-progress/session/:sessionId';
}

final _rootNavigatorKey = GlobalKey<NavigatorState>();
final _shellNavigatorKey = GlobalKey<NavigatorState>();

/// Bridge so GoRouter re-evaluates its redirect whenever authProvider changes,
/// without recreating the entire GoRouter instance.
class _AuthChangeNotifier extends ChangeNotifier {
  _AuthChangeNotifier(Ref ref) {
    if (!mutOn(4128)) { ref.listen(authProvider, (_, __) => notifyListeners()); }
    // Re-run the redirect when flags change so an open disabled screen closes.
    if (!mutOn(4129)) { ref.listen(featureFlagsProvider, (_, __) => notifyListeners()); }
  }
}

/// Members can't sign up on their own yet: a self-registered account had no
/// way to reach the link-gym screen, so it was stuck. Gyms create member
/// accounts at the front desk. Turn this on once self sign-up links to a gym.
const bool kSelfSignupEnabled = false;

final routerProvider = Provider<GoRouter>((ref) {
  final authNotifier = _AuthChangeNotifier(ref);
  if (!mutOn(4130)) { ref.onDispose(authNotifier.dispose); }

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: AppRoutes.home,
    observers: [TelemetryNavigatorObserver(ref.read(telemetryServiceProvider))],
    refreshListenable: authNotifier,
    redirect: (context, state) {
      final authState = ref.read(authProvider);
      final isLoading = authState.isLoading;
      final auth = authState.valueOrNull;

      final isAuthRoute = (mutOn(4131) ? (state.matchedLocation == AppRoutes.login ||
          state.matchedLocation == AppRoutes.register ||
          state.matchedLocation == AppRoutes.consent ||
          state.matchedLocation == AppRoutes.profileSetup &&
          state.matchedLocation == AppRoutes.linkGym) : ((mutOn(4132) ? (state.matchedLocation == AppRoutes.login ||
          state.matchedLocation == AppRoutes.register ||
          state.matchedLocation == AppRoutes.consent &&
          state.matchedLocation == AppRoutes.profileSetup) : ((mutOn(4133) ? (state.matchedLocation == AppRoutes.login ||
          state.matchedLocation == AppRoutes.register &&
          state.matchedLocation == AppRoutes.consent) : ((mutOn(4134) ? (state.matchedLocation == AppRoutes.login &&
          state.matchedLocation == AppRoutes.register) : ((mutOn(4135) ? (state.matchedLocation != AppRoutes.login) : (state.matchedLocation == AppRoutes.login)) ||
          (mutOn(4136) ? (state.matchedLocation != AppRoutes.register) : (state.matchedLocation == AppRoutes.register)))) ||
          (mutOn(4137) ? (state.matchedLocation != AppRoutes.consent) : (state.matchedLocation == AppRoutes.consent)))) ||
          (mutOn(4138) ? (state.matchedLocation != AppRoutes.profileSetup) : (state.matchedLocation == AppRoutes.profileSetup)))) ||
          (mutOn(4139) ? (state.matchedLocation != AppRoutes.linkGym) : (state.matchedLocation == AppRoutes.linkGym))));

      // While auth is loading (checking token/fetching profile), redirect
      // non-auth routes to login so the user never sees the home screen
      // before authentication is confirmed.
      if ((mutOn(4140) ? (!kSelfSignupEnabled ||
          (state.matchedLocation == AppRoutes.register ||
              state.matchedLocation == AppRoutes.consent)) : ((mutOn(4141) ? (kSelfSignupEnabled) : (!kSelfSignupEnabled)) &&
          ((mutOn(4142) ? (state.matchedLocation == AppRoutes.register &&
              state.matchedLocation == AppRoutes.consent) : ((mutOn(4143) ? (state.matchedLocation != AppRoutes.register) : (state.matchedLocation == AppRoutes.register)) ||
              (mutOn(4144) ? (state.matchedLocation != AppRoutes.consent) : (state.matchedLocation == AppRoutes.consent)))))))) {
        return AppRoutes.login;
      }

      if (isLoading || auth == null || auth.status == AuthStatus.unknown) {
        return (mutOn(4149) ? (!(isAuthRoute)) : (isAuthRoute)) ? null : AppRoutes.login;
      }

      if (auth.status == AuthStatus.unauthenticated && (mutOn(4152) ? (isAuthRoute) : (!isAuthRoute))) {
        return AppRoutes.login;
      }

      if (auth.status == AuthStatus.authenticated && isAuthRoute) {
        return AppRoutes.home;
      }

      // Disabled features: redirect to home (covers deep links too).
      return traineeFeatureRedirect(state.uri.toString(), ref.read(featureFlagsProvider));
    },
    routes: [
      // Auth routes (no shell)
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: AppRoutes.register,
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: AppRoutes.consent,
        builder: (context, state) => const ConsentScreen(),
      ),
      GoRoute(
        path: AppRoutes.profileSetup,
        builder: (context, state) => const ProfileSetupScreen(),
      ),
      GoRoute(
        path: AppRoutes.linkGym,
        builder: (context, state) => const LinkGymScreen(),
      ),

      // Main app routes (with bottom nav shell)
      ShellRoute(
        navigatorKey: _shellNavigatorKey,
        builder: (context, state, child) => ShellScreen(child: child),
        routes: [
          // Tab 1: Home
          GoRoute(
            path: AppRoutes.home,
            pageBuilder: (context, state) => const NoTransitionPage(
              child: HomeScreen(),
            ),
          ),

          // pt.training_plan: my plan; a day of it opens full screen, read-only.
          GoRoute(
            path: PlanRoutes.plan,
            builder: (context, state) => const MyPlanScreen(),
            routes: [
              GoRoute(
                path: 'day/:dayKey',
                parentNavigatorKey: _rootNavigatorKey,
                builder: (context, state) => PlanDayScreen(dayKey: state.pathParameters['dayKey']!),
              ),
            ],
          ),

          // Tab 2: Workouts
          GoRoute(
            path: AppRoutes.workouts,
            pageBuilder: (context, state) => const NoTransitionPage(
              child: ExerciseLibraryScreen(),
            ),
            routes: [
              GoRoute(
                path: 'exercises',
                builder: (context, state) => const ExerciseLibraryScreen(),
              ),
              // A coach's workout, read-only. Members never start or log a
              // workout alone; the coach logs the session.
              GoRoute(
                path: 'view',
                builder: (context, state) => WorkoutPreviewScreen(
                  workoutId: state.uri.queryParameters['workoutId'],
                ),
              ),
              GoRoute(
                path: 'history',
                builder: (context, state) => const WorkoutHistoryScreen(),
              ),
            ],
          ),

          // Tab 3: Progress
          GoRoute(
            path: AppRoutes.progress,
            pageBuilder: (context, state) => const NoTransitionPage(
              child: ProgressDashboardScreen(),
            ),
            routes: [
              GoRoute(
                path: 'weight',
                builder: (context, state) => const LogWeightScreen(),
              ),
              GoRoute(
                path: 'measurements',
                builder: (context, state) => const LogMeasurementsScreen(),
              ),
              GoRoute(
                path: 'inbody',
                builder: (context, state) => const InBodyScanScreen(),
              ),
              GoRoute(
                path: 'photos',
                builder: (context, state) => const ProgressPhotosScreen(),
              ),
              GoRoute(
                path: 'trial-complete',
                builder: (context, state) => const TrialCompleteScreen(),
              ),
              GoRoute(
                path: 'share-story',
                builder: (context, state) => const ShareMyStoryScreen(),
              ),
            ],
          ),

          // Tab 4: Schedule
          GoRoute(
            path: AppRoutes.schedule,
            pageBuilder: (context, state) => const NoTransitionPage(
              child: _ScheduleTab(),
            ),
            routes: [
              GoRoute(
                path: 'book',
                builder: (context, state) => const CoachAssignedGate(child: BookSessionScreen()),
              ),
              GoRoute(
                path: 'feedback/:sessionId',
                builder: (context, state) => SessionFeedbackScreen(
                  sessionId: state.pathParameters['sessionId']!,
                ),
              ),
              GoRoute(
                path: 'sessions/:sessionId',
                builder: (context, state) => SessionDetailScreen(
                  sessionId: state.pathParameters['sessionId']!,
                ),
              ),
              GoRoute(
                path: 'classes',
                builder: (context, state) => const ClassScheduleScreen(),
              ),
            ],
          ),

          // Tab 5: More
          GoRoute(
            path: AppRoutes.more,
            pageBuilder: (context, state) => const NoTransitionPage(
              child: MoreScreen(),
            ),
            routes: [
              GoRoute(
                path: 'nutrition',
                builder: (context, state) => const NutritionLogScreen(),
                routes: [
                  GoRoute(
                    path: 'water',
                    builder: (context, state) => const WaterTrackerScreen(),
                  ),
                  GoRoute(
                    path: 'meal-plan',
                    builder: (context, state) => const MealPlanScreen(),
                  ),
                ],
              ),
              GoRoute(
                path: 'chat',
                builder: (context, state) => const ChatScreen(),
              ),
              GoRoute(
                path: 'notifications',
                builder: (context, state) => const NotificationsScreen(),
              ),
              GoRoute(
                path: 'announcements',
                builder: (context, state) => const AnnouncementsScreen(),
              ),
              GoRoute(
                path: 'leaderboard',
                builder: (context, state) => const LeaderboardScreen(),
              ),
              GoRoute(
                path: 'trainer/:trainerId',
                builder: (context, state) => TrainerPublicProfileScreen(
                  trainerId: state.pathParameters['trainerId']!,
                ),
              ),
              GoRoute(
                path: 'rate-trainer/:sessionId',
                builder: (context, state) => RateTrainerScreen(
                  sessionId: state.pathParameters['sessionId']!,
                ),
              ),
              GoRoute(
                path: 'settings',
                builder: (context, state) => const SettingsScreen(),
              ),
              GoRoute(
                path: 'checkin',
                builder: (context, state) => const CheckInScreen(),
              ),
              GoRoute(
                path: 'membership',
                builder: (context, state) => const MembershipScreen(),
              ),
              GoRoute(
                path: 'exercise-progress',
                builder: (context, state) => const ExerciseProgressScreen(),
                routes: [
                  GoRoute(
                    path: 'session/:sessionId',
                    builder: (context, state) => SessionProgressScreen(sessionId: state.pathParameters['sessionId']!),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
});

/// PT gyms (no self-booking) get the focused PT sessions screen; gyms with
/// booking keep the full schedule.
class _ScheduleTab extends ConsumerWidget {
  const _ScheduleTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final booking = ref.watch(featureFlagsProvider).isEnabled(FeatureFlagKeys.schedulingBooking);
    // No sessions UI until the desk assigns a coach and a number of sessions.
    return CoachAssignedGate(
      child: (mutOn(4155) ? (!(booking)) : (booking)) ? const UpcomingSessionsScreen() : const PtSessionsScreen(),
    );
  }
}
