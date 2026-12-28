import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/router.dart';
import 'package:gymapp_trainer/features/auth/presentation/screens/login_screen.dart';
import 'package:gymapp_trainer/features/auth/presentation/screens/pending_approval_screen.dart';
import 'package:gymapp_trainer/features/auth/presentation/screens/register_screen.dart';
import 'package:gymapp_trainer/features/clients/presentation/screens/assign_workout_screen.dart';
import 'package:gymapp_trainer/features/clients/presentation/screens/client_detail_screen.dart';
import 'package:gymapp_trainer/features/clients/presentation/screens/client_notes_screen.dart';
import 'package:gymapp_trainer/features/clients/presentation/screens/client_roster_screen.dart';
import 'package:gymapp_trainer/features/clients/presentation/screens/onboarding_form_screen.dart';
import 'package:gymapp_trainer/features/clients/presentation/screens/record_measurements_screen.dart';
import 'package:gymapp_trainer/features/communication/presentation/screens/broadcast_screen.dart';
import 'package:gymapp_trainer/features/communication/presentation/screens/chat_list_screen.dart';
import 'package:gymapp_trainer/features/communication/presentation/screens/chat_screen.dart' as chat;
import 'package:gymapp_trainer/features/communication/presentation/screens/notifications_screen.dart';
import 'package:gymapp_trainer/features/gamification/presentation/screens/my_ratings_dashboard_screen.dart';
import 'package:gymapp_trainer/features/home/presentation/screens/trainer_home_screen.dart';
import 'package:gymapp_trainer/features/plans/presentation/client_plans_screen.dart';
import 'package:gymapp_trainer/features/plans/presentation/plan_templates_screen.dart';
import 'package:gymapp_trainer/features/revenue/presentation/screens/client_packages_screen.dart';
import 'package:gymapp_trainer/features/revenue/presentation/screens/earnings_dashboard_screen.dart';
import 'package:gymapp_trainer/features/scheduling/presentation/screens/availability_screen.dart';
import 'package:gymapp_trainer/features/scheduling/presentation/screens/booking_requests_screen.dart';
import 'package:gymapp_trainer/features/scheduling/presentation/screens/calendar_screen.dart';
import 'package:gymapp_trainer/features/scheduling/presentation/screens/leave_management_screen.dart';
import 'package:gymapp_trainer/features/scheduling/presentation/screens/recurring_session_screen.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/exercises/session_exercises_screen.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/report_exercises/report_exercises_screen.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/voice_note/session_voice_note_screen.dart';
import 'package:gymapp_trainer/features/sessions/presentation/screens/live_session_screen.dart';
import 'package:gymapp_trainer/features/sessions/presentation/screens/post_session_log_screen.dart';
import 'package:gymapp_trainer/features/settings/presentation/screens/profile_screen.dart';
import 'package:gymapp_trainer/features/settings/presentation/screens/settings_screen.dart';
import 'package:gymapp_trainer/features/workouts/presentation/screens/exercise_manager_screen.dart';
import 'package:gymapp_trainer/features/workouts/presentation/screens/program_builder_screen.dart';
import 'package:gymapp_trainer/features/workouts/presentation/screens/template_library_screen.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:gymapp_trainer/features/workouts/presentation/screens/workout_builder_screen.dart';

import '../integration/helpers/coach_app.dart';
import '../integration/helpers/coach_page.dart';
import '../integration/helpers/sample_payloads.dart';
import '../integration/helpers/test_api_client.dart';

/// The whole coach app: which screen the coach lands on, what the tabs and the menu open, and what
/// a gym without a feature never shows.
late TestApiClient t;

/// Everything a gym can have switched on in the coach app.
const _everything = {
  FeatureFlagKeys.trainingWorkouts,
  FeatureFlagKeys.trainingPrograms,
  FeatureFlagKeys.schedulingBooking,
  FeatureFlagKeys.communicationChat,
  FeatureFlagKeys.communicationAnnouncements,
  FeatureFlagKeys.gymMemberRecords,
  FeatureFlagKeys.gymFinance,
  FeatureFlagKeys.nutrition,
  FeatureFlagKeys.ptCoachRatings,
  FeatureFlagKeys.ptVoiceSessionLog,
};

void main() {
  setUp(() async {
    t = buildTestApiClient();
    await openPhoneStores();
  });
  group('who is at the door', _doorTests);
  group('tabs and menu', _menuTests);
  group('every address opens its own screen', _addressTests);
  group('a notification', _notificationTests);
  _gymChangesTests();
}

void _signedOutTests() {
  testWidgets('nobody signed in: the login, with registering one tap away and back', (tester) async {
    await t.storage.clearAll();
    final app = await openCoachApp(tester, t);
    expect(find.byType(LoginScreen), findsOneWidget);

    await tapAndSettle(tester, find.text('Register'));
    expect(find.byType(RegisterScreen), findsOneWidget);
    await tester.ensureVisible(find.text('Sign In'));
    await tapAndSettle(tester, find.text('Sign In'));

    expect(find.byType(RegisterScreen), findsNothing);
    expect(app.at, AppRoutes.login);
  });

  // The coach app had no word about a lost password: the desk makes a new one from the coach's page.
  testWidgets('a coach who forgot the password is told to ask reception for a new one', (tester) async {
    await t.storage.clearAll();
    await openCoachApp(tester, t);
    await tester.ensureVisible(find.text('Forgot your password?'));
    await tapAndSettle(tester, find.text('Forgot your password?'));
    expect(find.text('Ask reception at your gym for a new password: they make one from your page.'), findsOneWidget);
    await tapAndSettle(tester, find.text('OK'));
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
  });
}

void _signingInTests() {
  testWidgets('a coach who signs in lands on Home and cannot go back to the login', (tester) async {
    await t.storage.clearAll();
    t.adapter.onPost(ApiEndpoints.login, respond: (_) => t.adapter.ok(Samples.authResponse()));
    final app = await openCoachApp(tester, t);

    await fillFields(tester, {'Email': ' coach@test.local ', 'Password': 'p@ss1234'});
    await tapAndSettle(tester, find.text('Sign In'));

    expect(app.sent('POST', ApiEndpoints.login).single, containsPair('email', 'coach@test.local'));
    expect(find.byType(TrainerHomeScreen), findsOneWidget);
    await app.go(AppRoutes.login);
    expect(app.at, AppRoutes.home);
  });

  // The answer to a sign-in carries no phone, so the profile opened with an empty number.
  testWidgets('a coach who has just signed in finds their phone number in the profile', (tester) async {
    await t.storage.clearAll();
    final auth = Samples.authResponse();
    (auth['user'] as Map<String, dynamic>).remove('phone');
    t.adapter.onPost(ApiEndpoints.login, respond: (_) => t.adapter.ok(auth));
    t.adapter.onGet(ApiEndpoints.profile, respond: (_) => t.adapter.ok(Samples.trainerUser()));
    final app = await openCoachApp(tester, t);
    await fillFields(tester, {'Email': 'coach@test.local', 'Password': 'p@ss1234'});
    await tapAndSettle(tester, find.text('Sign In'));

    await app.go(AppRoutes.profile);

    expect(find.widgetWithText(TextField, '+201000000001'), findsOneWidget);
  });

  testWidgets('a coach no gym has taken in yet waits, whatever they try to open', (tester) async {
    t.adapter.onGet(ApiEndpoints.profile,
        respond: (_) => t.adapter.ok({...Samples.trainerUser(), 'gymId': null, 'gymMemberships': <Object>[]}));
    final app = await openCoachApp(tester, t);
    expect(find.byType(PendingApprovalScreen), findsOneWidget);

    await app.go(AppRoutes.clients);
    expect(find.byType(ClientRosterScreen), findsNothing);
    expect(app.at, AppRoutes.pendingApproval);
  });

  testWidgets('signing out from Settings ends on the login', (tester) async {
    final app = await openCoachApp(tester, t);
    await app.go(AppRoutes.settings);

    await tapAndSettle(tester, find.text('Sign Out'));
    await tapAndSettle(tester, find.text('Yes'));

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(app.at, AppRoutes.login);
  });
}

void _doorTests() {
  _signedOutTests();
  _signingInTests();
}

void _menuTests() {
  Iterable<String> tabs(WidgetTester tester) =>
      [for (final tab in tester.widgetList<NavigationDestination>(find.byType(NavigationDestination))) tab.label];

  Iterable<String> menu(WidgetTester tester) =>
      [for (final item in tester.widgetList<ListTile>(find.byType(ListTile))) (item.title! as Text).data!];

  testWidgets('a personal training gym: three tabs, and only its own screens in the menu', (tester) async {
    await openCoachApp(tester, t);
    expect(tabs(tester), ['Home', 'Clients', 'More']);

    await tapAndSettle(tester, find.text('More'));

    expect(menu(tester),
        ['Packages', "My clients' plans", 'Plan templates', 'Notifications', 'Profile', 'Settings']);
  });

  testWidgets('a gym with everything: every tab opens its screen and lights up', (tester) async {
    await openCoachApp(tester, t, features: _everything);
    const screens = {
      'Clients': ClientRosterScreen,
      'Workouts': TemplateLibraryScreen,
      'Schedule': CalendarScreen,
      'More': MoreMenuScreen,
      'Home': TrainerHomeScreen,
    };
    expect(tabs(tester), ['Home', 'Clients', 'Workouts', 'Schedule', 'More']);

    for (final (i, MapEntry(key: tab, value: screen)) in screens.entries.indexed) {
      await tapAndSettle(tester, find.descendant(of: find.byType(NavigationBar), matching: find.text(tab)));
      expect(find.byType(screen), findsOneWidget, reason: tab);
      expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex, (i + 1) % 5, reason: tab);
    }
  });

  testWidgets('every line of the menu opens the screen it names', (tester) async {
    final app = await openCoachApp(tester, t, features: _everything);
    await tapAndSettle(tester, find.text('More'));
    const opens = {
      'Packages': ClientPackagesScreen,
      "My clients' plans": ClientPlansScreen,
      'Plan templates': PlanTemplatesScreen,
      'Earnings': EarningsDashboardScreen,
      'Chat': ChatListScreen,
      'My Ratings': MyRatingsDashboardScreen,
      'Broadcast': BroadcastScreen,
      'Notifications': NotificationsScreen,
      'Profile': ProfileScreen,
      'Settings': SettingsScreen,
    };
    expect(menu(tester).toSet(), {...opens.keys, 'Diet plans'});

    for (final MapEntry(key: line, value: screen) in opens.entries) {
      await tapAndSettle(tester, find.widgetWithText(ListTile, line));
      expect(find.byType(screen), findsOneWidget, reason: line);
      await app.back();
    }
  });
}

void _addressTests() {
  const screens = <String, Type>{
    '/clients/client-1': ClientDetailScreen,
    '/clients/client-1/measurements': RecordMeasurementsScreen,
    '/clients/client-1/onboarding': OnboardingFormScreen,
    '/clients/client-1/notes': ClientNotesScreen,
    '/clients/client-1/assign-workout': AssignWorkoutScreen,
    AppRoutes.workoutBuilder: WorkoutBuilderScreen,
    '/workouts/builder/workout-1': WorkoutBuilderScreen,
    AppRoutes.programBuilder: ProgramBuilderScreen,
    '/workouts/program-builder/prog-1': ProgramBuilderScreen,
    AppRoutes.exerciseManager: ExerciseManagerScreen,
    AppRoutes.availability: AvailabilityScreen,
    AppRoutes.bookingRequests: BookingRequestsScreen,
    AppRoutes.recurringSession: RecurringSessionScreen,
    AppRoutes.leaveManagement: LeaveManagementScreen,
    '/sessions/session-1/live': LiveSessionScreen,
    '/sessions/session-1/log': PostSessionLogScreen,
    '/pt-sessions/session-1/exercises?clientId=client-1': SessionExercisesScreen,
    '/pt-sessions/session-1/voice-note': SessionVoiceNoteScreen,
    '/pt-sessions/session-1/report-exercises': ReportExercisesScreen,
    '/more/chat/conv-1': chat.ChatScreen,
  };

  for (final MapEntry(key: address, value: screen) in screens.entries) {
    testWidgets('$address opens $screen', (tester) async {
      final app = await openCoachApp(tester, t, features: _everything);
      await app.go(address);
      expect(find.byType(screen), findsOneWidget);
    });
  }

  testWidgets('the plan builder opened with nothing to build goes to the templates', (tester) async {
    final app = await openCoachApp(tester, t);
    await app.go(AppRoutes.planBuilder);
    expect(find.byType(PlanTemplatesScreen), findsOneWidget);
  });

  for (final off in [AppRoutes.workouts, AppRoutes.schedule, AppRoutes.chatList, '/clients/client-1/notes']) {
    testWidgets('$off stays closed in a gym that does not have it', (tester) async {
      final app = await openCoachApp(tester, t);
      await app.go(off);
      expect(app.at, AppRoutes.home);
    });
  }
}

void _notificationTests() {
  testWidgets('tapped outside the app opens the client it is about', (tester) async {
    final app = await openCoachApp(tester, t);

    app.push.tapped({'type': 'package_low', 'memberId': kClientId});
    await app.settle();

    expect(app.at, '/clients/client-1');
    // The features are read again a moment later: the page must stay.
    await app.readFeaturesAgain();
    expect(find.byType(ClientDetailScreen), findsOneWidget);
  });

  testWidgets('that only arrives while the app is open moves the coach nowhere', (tester) async {
    final app = await openCoachApp(tester, t);

    app.push.arrive({'type': 'package_low', 'memberId': kClientId});
    await app.settle();

    expect(app.at, AppRoutes.home);
  });

  testWidgets('about nothing the app can show leaves the coach where they are', (tester) async {
    final app = await openCoachApp(tester, t);

    app.push.tapped({'type': 'something_new'});
    await app.settle();

    expect(app.at, AppRoutes.home);
  });
}

void _gymChangesTests() {
  testWidgets('a feature the gym loses while its screen is open closes the screen', (tester) async {
    var has = true;
    t.adapter.onGet(ApiEndpoints.featureFlagsMe,
        respond: (_) => t.adapter.ok({
              'flags': {FeatureFlagKeys.communicationChat: has, FeatureFlagKeys.ptPackages: true},
            }));
    final app = await openCoachApp(tester, t);
    await tapAndSettle(tester, find.text('More'));
    expect(find.text('Chat'), findsOneWidget);

    has = false;
    await app.readFeaturesAgain();

    expect(find.text('Chat'), findsNothing);
    expect(find.text('Packages'), findsOneWidget);
  });

  testWidgets('a gym that is stopped covers the app until it is back', (tester) async {
    final app = await openCoachApp(tester, t);

    app.push.gymSuspended(true);
    await app.settle();
    expect(find.byType(GymSuspensionOverlay), findsOneWidget);
    expect(find.byType(TrainerHomeScreen), findsNothing);

    app.push.gymSuspended(false);
    await app.settle();
    expect(find.byType(TrainerHomeScreen), findsOneWidget);
  });

  testWidgets('the app speaks the language kept on the phone, Arabic from right to left', (tester) async {
    await Hive.box<dynamic>(StorageKeys.settingsBox).put(StorageKeys.locale, 'ar');
    await openCoachApp(tester, t);

    expect(find.text('الرئيسية'), findsOneWidget);
    expect(Directionality.of(tester.element(find.byType(TrainerHomeScreen))), TextDirection.rtl);
  });
}
