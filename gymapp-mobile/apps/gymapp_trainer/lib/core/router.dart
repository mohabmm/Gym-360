import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart'
    show FeatureFlagKeys, FeatureFlags, TelemetryNavigatorObserver, featureFlagsProvider;

import 'feature_flags.dart';

import 'providers.dart';
import '../features/auth/presentation/screens/login_screen.dart';
import '../features/auth/presentation/screens/register_screen.dart';
import '../features/auth/presentation/screens/pending_approval_screen.dart';
import '../features/home/presentation/screens/trainer_home_screen.dart';
import '../features/clients/presentation/screens/client_roster_screen.dart';
import '../features/clients/presentation/screens/client_detail_screen.dart';
import '../features/clients/presentation/screens/onboarding_form_screen.dart';
import '../features/clients/presentation/screens/client_notes_screen.dart';
import '../features/clients/presentation/screens/record_measurements_screen.dart';
import '../features/clients/presentation/screens/assign_workout_screen.dart';
import '../features/workouts/presentation/screens/workout_builder_screen.dart';
import '../features/workouts/presentation/screens/template_library_screen.dart';
import '../features/workouts/presentation/screens/program_builder_screen.dart';
import '../features/plans/presentation/plan_builder_screen.dart';
import '../features/plans/presentation/plan_templates_screen.dart';
import '../features/plans/presentation/client_plans_screen.dart';
import '../features/workouts/presentation/screens/exercise_manager_screen.dart';
import '../features/scheduling/presentation/screens/availability_screen.dart';
import '../features/scheduling/presentation/screens/booking_requests_screen.dart';
import '../features/scheduling/presentation/screens/calendar_screen.dart';
import '../features/scheduling/presentation/screens/recurring_session_screen.dart';
import '../features/scheduling/presentation/screens/leave_management_screen.dart';
import '../features/sessions/presentation/screens/live_session_screen.dart';
import '../features/sessions/presentation/pt/exercises/session_exercises_screen.dart';
import '../features/sessions/presentation/pt/report_exercises/report_exercises_screen.dart';
import '../features/sessions/presentation/pt/voice_note/session_voice_note_screen.dart';
import '../features/sessions/presentation/screens/post_session_log_screen.dart';
import '../features/communication/presentation/screens/chat_list_screen.dart';
import '../features/communication/presentation/screens/chat_screen.dart';
import '../features/communication/presentation/screens/notifications_screen.dart';
import '../features/communication/presentation/screens/broadcast_screen.dart';
import '../features/nutrition/templates/diet_templates_screen.dart';
import '../features/revenue/presentation/screens/client_packages_screen.dart';
import '../features/revenue/presentation/screens/earnings_dashboard_screen.dart';
import '../features/gamification/presentation/screens/my_ratings_dashboard_screen.dart';
import '../features/settings/presentation/screens/settings_screen.dart';
import '../features/settings/presentation/screens/profile_screen.dart';
import 'shell_screen.dart';

/// Route names for type-safe navigation.
class AppRoutes {
  AppRoutes._();

  static const String login = '/login';
  static const String register = '/register';
  static const String pendingApproval = '/pending-approval';
  static const String home = '/home';
  static const String clients = '/clients';
  static const String clientDetail = '/clients/:clientId';
  static const String clientOnboarding = '/clients/:clientId/onboarding';
  static const String clientNotes = '/clients/:clientId/notes';
  static const String clientMeasurements = '/clients/:clientId/measurements';
  static const String assignWorkout = '/clients/:clientId/assign-workout';
  static const String workouts = '/workouts';
  static const String workoutBuilder = '/workouts/builder';
  /// The builder with "save as template" already on.
  static const String templateBuilder = '/workouts/builder?template=true';
  static const String workoutBuilderEdit = '/workouts/builder/:workoutId';
  static const String programBuilder = '/workouts/program-builder';
  static const String programDetail = '/workouts/program-builder/:programId';
  static const String exerciseManager = '/workouts/exercises';
  static const String schedule = '/schedule';
  static const String availability = '/schedule/availability';
  static const String bookingRequests = '/schedule/booking-requests';
  static const String recurringSession = '/schedule/recurring';
  static const String leaveManagement = '/schedule/leave';
  static const String liveSession = '/sessions/:sessionId/live';
  static const String postSessionLog = '/sessions/:sessionId/log';

  /// pt.exercise_progress — outside /sessions, which belongs to scheduling.booking.
  static const String sessionExercises = '/pt-sessions/:sessionId/exercises';
  /// [planDay]: the plan day the session was counted as, so the exercises open on it.
  static String sessionExercisesFor(String sessionId, String clientId, {String? planDay}) =>
      Uri(path: '/pt-sessions/$sessionId/exercises', queryParameters: {
        'clientId': clientId,
        if (planDay != null && planDay.isNotEmpty) 'planDay': planDay,
      }).toString();
  /// pt.voice_session_log — the coach's voice report on one session.
  static const String sessionVoiceNote = '/pt-sessions/:sessionId/voice-note';
  static String sessionVoiceNoteFor(String sessionId) => '/pt-sessions/$sessionId/voice-note';

  /// The voice report turned into exercises, for the coach to review and confirm.
  static const String reportExercises = '/pt-sessions/:sessionId/report-exercises';
  static String reportExercisesFor(String sessionId) => '/pt-sessions/$sessionId/report-exercises';
  static const String more = '/more';
  static const String chatList = '/more/chat';
  static const String chat = '/more/chat/:conversationId';
  static const String notifications = '/more/notifications';
  static const String broadcast = '/more/broadcast';
  static const String dietTemplates = '/more/nutrition/diet-templates';
  static const String clientPackages = '/more/packages';
  static const String planTemplates = '/plans';
  static const String planBuilder = '/plans/builder';
  static const String clientPlans = '/plans/clients';
  static const String earningsDashboard = '/more/earnings';
  static const String myRatings = '/more/ratings';
  static const String settings = '/more/settings';
  static const String profile = '/more/profile';
}

final _rootNavigatorKey = GlobalKey<NavigatorState>();
/// The pages above the bar at the bottom.
final shellNavigatorKey = GlobalKey<NavigatorState>();

/// Tracks whether the router has already performed a first-redirect check.
/// On cold start we force the user to a safe root (Home or the auth gate),
/// so a previously-crashed detail route (e.g. a 405-ing /clients/:id page)
/// can't be re-entered just because the OS tried to restore the last URL.
bool _coldStartRedirected = false;

/// A tab's own page. Its key makes it another page than the next tab's: without one Flutter took
/// them for the same page with new contents, and a sheet open over one tab stayed over the next.
NoTransitionPage<void> _tabPage(GoRouterState state, Widget screen) => NoTransitionPage(key: state.pageKey, child: screen);

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: AppRoutes.home,
    debugLogDiagnostics: true,
    observers: [TelemetryNavigatorObserver(ref.read(telemetryServiceProvider))],
    redirect: (context, state) {
      final authState = ref.read(authProvider);
      final isAuth = authState.status == AuthStatus.authenticated;
      final isPending = authState.status == AuthStatus.pending;
      final isInitial = authState.status == AuthStatus.initial;
      final isLoginRoute = state.matchedLocation == AppRoutes.login;
      final isRegisterRoute = state.matchedLocation == AppRoutes.register;
      final isPendingRoute =
          state.matchedLocation == AppRoutes.pendingApproval;

      // Startup: token is being validated via /profile. Don't kick the user
      // to /login before the check resolves — if it succeeds they stay on
      // /home, if it fails the next redirect pass will send them to /login.
      if (isInitial) {
        return null;
      }

      if (isPending && !isPendingRoute) {
        return AppRoutes.pendingApproval;
      }

      if (!isAuth && !isPending && !isLoginRoute && !isRegisterRoute) {
        return AppRoutes.login;
      }

      if (isAuth && (isLoginRoute || isRegisterRoute || isPendingRoute)) {
        return AppRoutes.home;
      }

      // Once auth is resolved, force the very first post-auth navigation to
      // the Home tab. Otherwise a restored deep-link (e.g. a detail route
      // that previously 405'd) would re-crash the app on relaunch.
      if (isAuth && !_coldStartRedirected) {
        _coldStartRedirected = true;
        if (state.matchedLocation != AppRoutes.home) {
          return AppRoutes.home;
        }
      }

      // Disabled features: redirect to home (covers deep links too).
      return trainerFeatureRedirect(state.uri.toString(), ref.read(featureFlagsProvider));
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
        path: AppRoutes.pendingApproval,
        builder: (context, state) => const PendingApprovalScreen(),
      ),

      // Main shell with bottom navigation
      ShellRoute(
        navigatorKey: shellNavigatorKey,
        builder: (context, state, child) => ShellScreen(child: child),
        routes: [
          // Home tab
          GoRoute(
            path: AppRoutes.home,
            pageBuilder: (context, state) => _tabPage(state, const TrainerHomeScreen()),
          ),

          // Clients tab
          GoRoute(
            path: AppRoutes.clients,
            pageBuilder: (context, state) => _tabPage(state, const ClientRosterScreen()),
          ),

          // Workouts tab
          GoRoute(
            path: AppRoutes.workouts,
            pageBuilder: (context, state) => _tabPage(state, const TemplateLibraryScreen()),
          ),

          // Schedule tab
          GoRoute(
            path: AppRoutes.schedule,
            pageBuilder: (context, state) => _tabPage(state, const CalendarScreen()),
          ),

          // More tab
          GoRoute(
            path: AppRoutes.more,
            pageBuilder: (context, state) => _tabPage(state, const MoreMenuScreen()),
          ),
        ],
      ),

      // Detail routes (outside shell, full screen)
      GoRoute(
        path: AppRoutes.clientDetail,
        builder: (context, state) {
          final clientId = state.pathParameters['clientId']!;
          return ClientDetailScreen(clientId: clientId, openSession: state.uri.queryParameters['session']);
        },
      ),
      GoRoute(
        path: AppRoutes.clientMeasurements,
        builder: (context, state) =>
            RecordMeasurementsScreen(clientId: state.pathParameters['clientId']!),
      ),
      GoRoute(
        path: AppRoutes.clientOnboarding,
        builder: (context, state) {
          final clientId = state.pathParameters['clientId']!;
          return OnboardingFormScreen(clientId: clientId);
        },
      ),
      GoRoute(
        path: AppRoutes.clientNotes,
        builder: (context, state) {
          final clientId = state.pathParameters['clientId']!;
          return ClientNotesScreen(clientId: clientId);
        },
      ),
      GoRoute(
        path: AppRoutes.assignWorkout,
        builder: (context, state) {
          final clientId = state.pathParameters['clientId']!;
          return AssignWorkoutScreen(clientId: clientId);
        },
      ),
      GoRoute(
        path: AppRoutes.workoutBuilder,
        builder: (context, state) => WorkoutBuilderScreen(asTemplate: state.uri.queryParameters['template'] == 'true'),
      ),
      GoRoute(
        path: AppRoutes.workoutBuilderEdit,
        builder: (context, state) {
          final workoutId = state.pathParameters['workoutId'];
          return WorkoutBuilderScreen(workoutId: workoutId);
        },
      ),
      GoRoute(
        path: AppRoutes.programBuilder,
        builder: (context, state) => const ProgramBuilderScreen(),
      ),
      GoRoute(
        path: AppRoutes.programDetail,
        builder: (context, state) => ProgramBuilderScreen(
          programId: state.pathParameters['programId'],
        ),
      ),
      GoRoute(
        path: AppRoutes.exerciseManager,
        builder: (context, state) => const ExerciseManagerScreen(),
      ),
      GoRoute(
        path: AppRoutes.availability,
        builder: (context, state) => const AvailabilityScreen(),
      ),
      GoRoute(
        path: AppRoutes.bookingRequests,
        builder: (context, state) => const BookingRequestsScreen(),
      ),
      GoRoute(
        path: AppRoutes.recurringSession,
        builder: (context, state) => const RecurringSessionScreen(),
      ),
      GoRoute(
        path: AppRoutes.leaveManagement,
        builder: (context, state) => const LeaveManagementScreen(),
      ),
      GoRoute(
        path: AppRoutes.liveSession,
        builder: (context, state) {
          final sessionId = state.pathParameters['sessionId']!;
          return LiveSessionScreen(sessionId: sessionId);
        },
      ),
      GoRoute(
        path: AppRoutes.sessionExercises,
        builder: (context, state) => SessionExercisesScreen(
          sessionId: state.pathParameters['sessionId']!,
          clientId: state.uri.queryParameters['clientId'] ?? '',
          planDayKey: state.uri.queryParameters['planDay'],
        ),
      ),
      GoRoute(
        path: AppRoutes.sessionVoiceNote,
        builder: (context, state) => SessionVoiceNoteScreen(sessionId: state.pathParameters['sessionId']!),
      ),
      GoRoute(
        path: AppRoutes.reportExercises,
        builder: (context, state) => ReportExercisesScreen(sessionId: state.pathParameters['sessionId']!),
      ),
      GoRoute(
        path: AppRoutes.postSessionLog,
        builder: (context, state) {
          final sessionId = state.pathParameters['sessionId']!;
          final initialNotes = state.extra is String ? state.extra as String : null;
          return PostSessionLogScreen(
            sessionId: sessionId,
            initialNotes: initialNotes,
          );
        },
      ),
      GoRoute(
        path: AppRoutes.chatList,
        builder: (context, state) => const ChatListScreen(),
      ),
      GoRoute(
        path: AppRoutes.chat,
        builder: (context, state) {
          final conversationId = state.pathParameters['conversationId']!;
          return ChatScreen(conversationId: conversationId);
        },
      ),
      GoRoute(
        path: AppRoutes.notifications,
        builder: (context, state) => const NotificationsScreen(),
      ),
      GoRoute(
        path: AppRoutes.broadcast,
        builder: (context, state) => const BroadcastScreen(),
      ),
      GoRoute(
        path: AppRoutes.dietTemplates,
        builder: (context, state) => const DietTemplatesScreen(),
      ),
      GoRoute(
        path: AppRoutes.clientPackages,
        builder: (context, state) => const ClientPackagesScreen(),
      ),
      GoRoute(
        path: AppRoutes.planTemplates,
        builder: (context, state) => const PlanTemplatesScreen(),
      ),
      GoRoute(
        path: AppRoutes.clientPlans,
        builder: (context, state) => const ClientPlansScreen(),
      ),
      GoRoute(
        path: AppRoutes.planBuilder,
        redirect: (context, state) => state.extra is PlanBuilderArgs ? null : AppRoutes.planTemplates,
        builder: (context, state) => PlanBuilderScreen(args: state.extra! as PlanBuilderArgs),
      ),
      GoRoute(
        path: AppRoutes.earningsDashboard,
        builder: (context, state) => const EarningsDashboardScreen(),
      ),
      GoRoute(
        path: AppRoutes.myRatings,
        builder: (context, state) => const MyRatingsDashboardScreen(),
      ),
      GoRoute(
        path: AppRoutes.settings,
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: AppRoutes.profile,
        builder: (context, state) => const ProfileScreen(),
      ),
    ],
  );

  // Call router.refresh() directly when somebody signs in or out — more reliable
  // than refreshListenable which can miss state transitions in some Riverpod
  // versions.
  ref.listen<AuthStatus>(authProvider.select((auth) => auth.status), (_, __) => router.refresh());
  // An open screen whose feature was switched off closes. Nothing else moves: a refresh would read
  // every open page from its address again, and a page opened with something in hand (the plan a
  // coach is writing) has more than its address.
  ref.listen<FeatureFlags>(featureFlagsProvider, (_, flags) {
    final open = _openPages(router.routerDelegate.currentConfiguration);
    if (open.any((page) => trainerFeatureRedirect(page, flags) != null)) router.go(AppRoutes.home);
  });

  return router;
});

/// The address of every page that is open now, the ones under the top page included.
Iterable<String> _openPages(RouteMatchList open) sync* {
  yield open.uri.toString();
  yield* _pushedPages(open.matches);
}

Iterable<String> _pushedPages(List<RouteMatchBase> matches) sync* {
  for (final match in matches) {
    if (match is ImperativeRouteMatch) yield match.matches.uri.toString();
    if (match is ShellRouteMatch) yield* _pushedPages(match.matches);
  }
}

/// More-menu entries: icon, title, subtitle, route, owning flag.
List<(IconData, String, String, String, String?)> _moreItems(bool ar) => [
      (Icons.inventory_2_outlined, ar ? 'الباقات' : 'Packages', ar ? 'عرض باقات العملاء' : 'View client packages',
          AppRoutes.clientPackages, FeatureFlagKeys.ptPackages),
      (Icons.groups_outlined, ar ? 'خطط عملائي' : "My clients' plans", ar ? 'مين محتاج متابعة' : 'Who needs a nudge',
          AppRoutes.clientPlans, FeatureFlagKeys.ptPlanAssignment),
      (Icons.event_note_outlined, ar ? 'قوالب الخطط' : 'Plan templates', ar ? 'قوالب الجيم وقوالبك' : 'Gym templates and yours',
          AppRoutes.planTemplates, FeatureFlagKeys.ptTrainingPlan),
      (Icons.monetization_on_outlined, ar ? 'الأرباح' : 'Earnings', ar ? 'عرض الأرباح والحصص' : 'View earnings & sessions',
          AppRoutes.earningsDashboard, FeatureFlagKeys.gymFinance),
      (Icons.chat_outlined, ar ? 'المحادثات' : 'Chat', ar ? 'محادثات العملاء' : 'Client conversations',
          AppRoutes.chatList, FeatureFlagKeys.communicationChat),
      (Icons.star_outline, ar ? 'تقييمي' : 'My Ratings', ar ? 'التقييمات والشارات' : 'Ratings & badges',
          AppRoutes.myRatings, FeatureFlagKeys.ptCoachRatings),
      (Icons.restaurant_outlined, ar ? 'خطط الأكل' : 'Diet plans', ar ? 'قوالبك، وابعتها لعملائك' : 'Your templates, ready to give',
          AppRoutes.dietTemplates, FeatureFlagKeys.nutrition),
      (Icons.campaign_outlined, ar ? 'رسالة جماعية' : 'Broadcast', ar ? 'إرسال رسالة لجميع العملاء' : 'Message all clients',
          AppRoutes.broadcast, FeatureFlagKeys.communicationAnnouncements),
      (Icons.notifications_outlined, ar ? 'الإشعارات' : 'Notifications', ar ? 'تنبيهات العملاء والباقات' : 'Client and package alerts',
          AppRoutes.notifications, null),
    ];

/// The "More" tab menu screen.
class MoreMenuScreen extends ConsumerWidget {
  const MoreMenuScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic =
        Localizations.localeOf(context).languageCode == 'ar';
    final flags = ref.watch(featureFlagsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(isArabic ? 'المزيد' : 'More'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
        children: [
          // Only features that are on for this gym are listed.
          for (final item in _moreItems(isArabic).where((i) => i.$5 == null || flags.isEnabled(i.$5!)))
            _MoreMenuItem(
              icon: item.$1,
              title: item.$2,
              subtitle: item.$3,
              onTap: () => context.push(item.$4),
            ),
          const Divider(height: 32),
          _MoreMenuItem(
            icon: Icons.person_outline,
            title: isArabic ? 'الملف الشخصي' : 'Profile',
            subtitle: isArabic ? 'تعديل بياناتك' : 'Edit your info',
            onTap: () => context.push(AppRoutes.profile),
          ),
          _MoreMenuItem(
            icon: Icons.settings_outlined,
            title: isArabic ? 'الإعدادات' : 'Settings',
            subtitle: isArabic ? 'اللغة والمظهر وكلمة السر' : 'Language, look and password',
            onTap: () => context.push(AppRoutes.settings),
          ),
        ],
      ),
    );
  }
}

class _MoreMenuItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _MoreMenuItem({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: theme.colorScheme.primary.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, color: theme.colorScheme.primary),
      ),
      title: Text(title, style: theme.textTheme.titleSmall),
      subtitle: Text(subtitle, style: theme.textTheme.bodySmall),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
    );
  }
}
