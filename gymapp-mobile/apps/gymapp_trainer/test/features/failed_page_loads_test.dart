import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart' hide ChatScreen;
import 'package:gymapp_trainer/core/providers.dart';
import 'package:gymapp_trainer/features/clients/presentation/screens/client_notes_screen.dart';
import 'package:gymapp_trainer/features/communication/presentation/providers/communication_providers.dart';
import 'package:gymapp_trainer/features/communication/presentation/screens/chat_screen.dart';
import 'package:gymapp_trainer/features/gamification/presentation/screens/my_ratings_dashboard_screen.dart';
import 'package:gymapp_trainer/features/nutrition/presentation/screens/client_nutrition_view_screen.dart';
import 'package:gymapp_trainer/features/revenue/presentation/screens/client_packages_screen.dart';
import 'package:gymapp_trainer/features/revenue/presentation/screens/earnings_dashboard_screen.dart';
import 'package:gymapp_trainer/features/scheduling/presentation/screens/availability_screen.dart';
import 'package:gymapp_trainer/features/scheduling/presentation/screens/booking_requests_screen.dart';
import 'package:gymapp_trainer/features/scheduling/presentation/screens/calendar_screen.dart';
import 'package:gymapp_trainer/features/scheduling/presentation/screens/leave_management_screen.dart';
import 'package:gymapp_trainer/features/sessions/presentation/screens/live_session_screen.dart';
import 'package:gymapp_trainer/features/workouts/presentation/screens/exercise_manager_screen.dart';
import 'package:gymapp_trainer/features/workouts/presentation/screens/program_builder_screen.dart';
import 'package:gymapp_trainer/features/workouts/presentation/screens/template_library_screen.dart';
import 'package:gymapp_trainer/features/workouts/presentation/screens/workout_builder_screen.dart';

import '../integration/helpers/coach_page.dart';
import '../integration/helpers/signed_in_coach.dart';
import '../integration/helpers/test_api_client.dart';
import '../phone/phone_harness.dart';

const _loadFailedAr = 'ماقدرناش نحمّل البيانات. جرّب تاني.';

/// Exception names and the English sentence the test server refuses everything with.
final _rawText = find.textContaining(RegExp('Exception|MockHttpAdapter'));

/// The page, and what to tap to reach the list that cannot load (nothing when it opens on it).
final _pages = <String, (Widget, String?)>{
  'the calendar': (const CalendarScreen(), null),
  'booking requests': (const BookingRequestsScreen(), null),
  'working hours': (const AvailabilityScreen(), null),
  'time off': (const LeaveManagementScreen(), null),
  'client packages': (const ClientPackagesScreen(), null),
  'earnings': (const EarningsDashboardScreen(), null),
  'my ratings': (const MyRatingsDashboardScreen(), null),
  'client notes': (const ClientNotesScreen(clientId: kClientId), null),
  'client nutrition': (const ClientNutritionViewScreen(clientId: kClientId), null),
  'a chat': (const ChatScreen(conversationId: 'chat-1'), null),
  'my workouts': (const TemplateLibraryScreen(), null),
  'workout templates': (const TemplateLibraryScreen(), 'القوالب'),
  'programs': (const TemplateLibraryScreen(), 'البرامج'),
  'all exercises': (const ExerciseManagerScreen(), null),
  'my own exercises': (const ExerciseManagerScreen(), 'تماريني المخصصة'),
  'a saved workout': (const WorkoutBuilderScreen(workoutId: 'workout-1'), null),
  'the exercises to pick for a workout': (const WorkoutBuilderScreen(), 'أضف تمرين'),
  "a new program's workouts": (const ProgramBuilderScreen(), null),
};

/// Opens [page] in Arabic for a signed-in coach whose server refuses everything in English.
Future<void> _open(WidgetTester tester, Widget page) async {
  final container = (await tester.runAsync(() => signedInCoach(buildTestApiClient(), overrides: [
        featureFlagServiceProvider.overrideWithValue(PtFlags()),
        testModeProvider.overrideWith((ref) => false),
        chatRealtimeProvider.overrideWithValue(null),
      ])))!;
  addTearDown(container.dispose);
  await pumpCoachPage(tester, container, page, locale: 'ar');
}

/// These pages gave `e.toString()` to the full-screen error, so the coach read the server's own
/// text ("NullReferenceException at …", or an English sentence on an Arabic screen).
void main() {
  for (final MapEntry(key: name, value: (page, tap)) in _pages.entries) {
    testWidgets('$name cannot load: plain Arabic, never the raw text', (tester) async {
      await _open(tester, page);
      if (tap != null) await tapAndSettle(tester, find.text(tap));

      expect(find.text(_loadFailedAr), findsOneWidget);
      expect(_rawText, findsNothing);
    });
  }

  testWidgets('a session that cannot start says so in plain Arabic, never the raw text', (tester) async {
    await _open(tester, const LiveSessionScreen(sessionId: 'session-1'));

    expect(find.text('ما قدرناش نبدأ الجلسة. جرّب تاني.'), findsOneWidget);
    expect(_rawText, findsNothing);
    // Stops the page's one-second timer.
    await tester.pumpWidget(const SizedBox());
  });
}
