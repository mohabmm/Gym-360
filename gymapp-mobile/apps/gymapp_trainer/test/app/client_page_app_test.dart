import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/features/clients/presentation/screens/client_notes_screen.dart';

import '../integration/helpers/coach_app.dart';
import '../integration/helpers/coach_page.dart';
import '../integration/helpers/sample_payloads.dart';
import '../integration/helpers/test_api_client.dart';

/// One client's page in the whole coach app: everything a coach can press on it, what reaches the
/// server, and what the coach is told when something does not work.
late TestApiClient t;

const _page = '/clients/client-1';

Future<CoachApp> _open(WidgetTester tester, {Set<String> features = const {}}) async {
  final app = await openCoachApp(tester, t, features: features);
  await app.go(_page);
  return app;
}

Finder _tab(String name) => find.widgetWithText(Tab, name);

/// Opens the tab called [name], which may be past the edge of the tab bar.
Future<void> _openTab(WidgetTester tester, String name) async {
  await tester.ensureVisible(_tab(name));
  await tapAndSettle(tester, _tab(name));
}

Map<String, dynamic> _session(DateTime at, String status) =>
    {...Samples.session(status: status), 'scheduledAt': at.toIso8601String(), 'focus': 'Shoulders'};

void main() {
  setUp(() async {
    t = buildTestApiClient();
    await openPhoneStores();
  });
  group('chat and notes', _chatAndNotesTests);
  group('workouts', _workoutTests);
  group('a session of the client', _sessionTests);
  group('a session the client answered about', _answeredSessionTests);
  group('progress', _progressTests);
  group('the progress page', _progressPageTests);
  group('overview', _overviewTests);
  group('the first check-in', _checkInTests);
  group('the clients list', _rosterTests);
  group('the intake form', _intakeTests);
}

void _chatAndNotesTests() {
  final chat = find.byIcon(Icons.chat_bubble_outline);

  testWidgets('the chat button opens the chat with this client', (tester) async {
    t.adapter.onPost(ApiEndpoints.conversations, respond: (_) => t.adapter.created('conv-1'));
    final app = await _open(tester, features: {FeatureFlagKeys.communicationChat});

    await tapAndSettle(tester, chat);

    expect(app.sent('POST', '/api/v1/communication/conversations'), [
      {'gymId': kGymId, 'participant2': kClientId},
    ]);
    expect(app.at, '/more/chat/conv-1');
  });

  testWidgets('a chat that could not start says so and stays on the client', (tester) async {
    t.adapter.onPost(ApiEndpoints.conversations, respond: (_) => t.adapter.error(500));
    final app = await _open(tester, features: {FeatureFlagKeys.communicationChat});

    await tapAndSettle(tester, chat);

    expect(find.text('Could not start chat. Try again.'), findsOneWidget);
    expect(app.at, _page);
  });

  testWidgets('a note written from the client shows on their page, once, however fast the coach taps', (tester) async {
    final notes = <Map<String, dynamic>>[];
    final path = ApiEndpoints.gymMemberNotes(kGym, kClientMember);
    t.adapter
      ..onGet(path, respond: (_) => t.adapter.ok(notes))
      ..onPost(path, respond: (r) {
        notes.insert(0, {'id': 'n${notes.length}', 'content': r.bodyAsMap!['content'], 'createdAt': '2026-12-20T10:00:00'});
        return t.adapter.created(null);
      });
    final app = await _open(tester, features: {FeatureFlagKeys.gymMemberRecords});
    await _openTab(tester, 'Notes');
    expect(find.text('No notes yet'), findsOneWidget);
    await tapAndSettle(tester, find.text('Add Note'));
    expect(find.byType(ClientNotesScreen), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Bad left knee');
    // Both taps land before the button is redrawn as busy.
    final send = tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.send)).onPressed!;
    send();
    send();
    await app.settle();
    expect(app.sent('POST', path), hasLength(1));
    await app.back();

    expect(find.text('Bad left knee'), findsOneWidget);
    expect(find.text('No notes yet'), findsNothing);
  });

  testWidgets('the top buttons open the notes and the intake form', (tester) async {
    final app = await _open(tester, features: {FeatureFlagKeys.gymMemberRecords});

    await tapAndSettle(tester, find.byIcon(Icons.note_add_outlined));
    expect(app.at, '$_page/notes');
    await app.back();

    await tapAndSettle(tester, find.byType(PopupMenuButton<String>));
    expect(find.text('Assign Workout'), findsNothing, reason: 'this gym has no workouts');
    await tapAndSettle(tester, find.text('Intake Form'));
    expect(app.at, '$_page/onboarding');
  });
}

void _workoutTests() {
  final given = <Map<String, dynamic>>[];

  /// `WorkoutAssignmentDto`: which workout and from when, without the workout's name.
  Map<String, dynamic> assignment(String workoutId, String from, {String status = 'Active'}) => {
        'id': 'a-$workoutId',
        'trainerId': kTrainerId,
        'clientId': kClientId,
        'gymId': kGymId,
        'workoutId': workoutId,
        'programId': null,
        'assignmentType': 'Workout',
        'startDate': from,
        'endDate': null,
        'status': status,
        'notes': null,
        'isRemoteMode': false,
      };

  setUp(() {
    given.clear();
    t.adapter
      ..onGet(ApiEndpoints.workouts,
          respond: (_) => t.adapter.ok([
                Samples.workoutInList(),
                {...Samples.workoutInList(id: 'workout-2'), 'name': 'Leg Day', 'nameAr': null, 'exerciseCount': 1},
              ]))
      ..onPost(ApiEndpoints.assignWorkout, respond: (r) {
        given.add(assignment(r.bodyAsMap!['workoutId'] as String, '2026-12-27'));
        return t.adapter.created('a1');
      });
  });

  void serverGivesAssignments() => t.adapter.onGet(ApiEndpoints.workoutAssignments,
      respond: (r) => t.adapter.ok(r.q('clientId') == kClientId ? given : <Object>[]));

  testWidgets('each workout the client was given shows its name and from when', (tester) async {
    given.addAll([assignment('workout-1', '2026-12-05'), assignment('deleted', '2026-12-07')]);
    serverGivesAssignments();
    await _open(tester, features: {FeatureFlagKeys.trainingWorkouts});
    await _openTab(tester, 'Workouts');

    expect(find.text('Push Day A'), findsOneWidget);
    expect(find.text('05/12/2026'), findsOneWidget);
    expect(find.text('Workout'), findsOneWidget, reason: 'one the coach deleted since');
    expect(find.text('Active'), findsNothing);
    expect(find.byIcon(Icons.chevron_right), findsNothing, reason: 'nothing opens from here');
  });

  testWidgets('a workout given now shows on the client at once, and only once', (tester) async {
    serverGivesAssignments();
    final app = await _open(tester, features: {FeatureFlagKeys.trainingWorkouts});
    await _openTab(tester, 'Workouts');
    expect(find.text('No workouts assigned'), findsOneWidget);
    await tapAndSettle(tester, find.byType(PopupMenuButton<String>));
    await tapAndSettle(tester, find.text('Assign Workout'));
    expect(find.text('1 exercise'), findsOneWidget);

    // Both taps land before the button is redrawn as busy.
    final assign = tester.widget<ElevatedButton>(find.byType(ElevatedButton).last).onPressed!;
    assign();
    assign();
    await app.settle();

    expect(app.sent('POST', ApiEndpoints.assignWorkout), hasLength(1));
    expect(app.at, _page);
    expect(find.text('Leg Day'), findsOneWidget);
  });

  testWidgets('workouts that cannot load are never shown as "none assigned"', (tester) async {
    var broken = true;
    given.add(assignment('workout-1', '2026-12-05'));
    t.adapter.onGet(ApiEndpoints.workoutAssignments, respond: (_) => broken ? t.adapter.error(500) : t.adapter.ok(given));
    await _open(tester, features: {FeatureFlagKeys.trainingWorkouts});
    await _openTab(tester, 'Workouts');
    expect(find.text('No workouts assigned'), findsNothing);

    broken = false;
    await tapAndSettle(tester, find.text('Retry'));
    expect(find.text('Push Day A'), findsOneWidget);
  });

  testWidgets('the list to assign from can be tried again when it did not load', (tester) async {
    var broken = true;
    final fresh = buildTestApiClient();
    t = fresh;
    t.adapter.onGet(ApiEndpoints.workouts,
        respond: (_) => broken ? t.adapter.error(500) : t.adapter.ok([Samples.workoutInList()]));
    final app = await _open(tester, features: {FeatureFlagKeys.trainingWorkouts});
    await app.go('$_page/assign-workout');

    broken = false;
    await tapAndSettle(tester, find.text('Retry'));

    expect(find.text('Push Day A'), findsOneWidget);
    expect(find.text('2 exercises'), findsOneWidget);
  });
}

void _sessionTests() {
  Future<CoachApp> openSession(WidgetTester tester, DateTime at, String status, {Set<String> features = const {}}) async {
    t.adapter.onGet(ApiEndpoints.sessions,
        respond: (r) => t.adapter.ok({
              'items': [if (r.q('memberId') == kClientId) _session(at, status)],
              'totalCount': 1,
            }));
    final app = await _open(tester, features: features);
    await _openTab(tester, 'Sessions');
    await tapAndSettle(tester, find.byType(ListTile).last);
    return app;
  }

  final now = DateTime.now();

  testWidgets('one done earlier can still get its voice report', (tester) async {
    final app = await openSession(tester, DateTime(2026, 12, 3, 18, 30), 'Completed',
        features: {FeatureFlagKeys.ptVoiceSessionLog});
    expect(find.text('Thursday, Dec 03 2026'), findsOneWidget);
    expect(find.text('6:30 PM • 60 min • Personal Training'), findsOneWidget);
    expect(find.text('Status: Completed'), findsOneWidget);
    expect(find.text('Shoulders'), findsOneWidget);
    expect(find.text('Start session'), findsNothing);

    await tapAndSettle(tester, find.byKey(const ValueKey('session-voice-note')));

    expect(app.at, '/pt-sessions/session-1/voice-note');
  });

  testWidgets('one done in a gym without voice reports offers none', (tester) async {
    await openSession(tester, DateTime(2026, 12, 3, 18, 30), 'Completed');
    expect(find.text('Status: Completed'), findsOneWidget);
    expect(find.byKey(const ValueKey('session-voice-note')), findsNothing);
  });

  testWidgets('one about to begin can be started from ten minutes before', (tester) async {
    final app = await openSession(tester, now.add(const Duration(minutes: 9)), 'Confirmed',
        features: {FeatureFlagKeys.schedulingBooking});

    await tapAndSettle(tester, find.text('Start session'));

    expect(app.at, '/sessions/session-1/live');
  });

  testWidgets('one later today says it is too early to start', (tester) async {
    await openSession(tester, now.add(const Duration(minutes: 30)), 'Confirmed');
    expect(find.text('Session cannot start before its scheduled time'), findsOneWidget);
    expect(find.text('Start session'), findsNothing);
  });

  testWidgets('a request not answered yet does not look like a booked session', (tester) async {
    await openSession(tester, now.add(const Duration(days: 1)), 'Pending');
    expect(find.text('Status: Waiting for an answer'), findsOneWidget);
    expect(find.text('Start session'), findsNothing);
  });

  testWidgets('one that was missed offers nothing to start', (tester) async {
    await openSession(tester, now.subtract(const Duration(hours: 2)), 'NoShow');
    expect(find.text('Status: No Show'), findsOneWidget);
    expect(find.text('Start session'), findsNothing);
    expect(find.text('Session cannot start before its scheduled time'), findsNothing);
  });
}

void _answeredSessionTests() {
  // The desk took it off the coach's count and the client's package; the list still said "Completed".
  for (final (answer, label) in [('Reversed', 'Taken back'), ('Disputed', 'Under review')]) {
    testWidgets('one the client said never happened reads "$label"', (tester) async {
      t.adapter.onGet(ApiEndpoints.sessions,
          respond: (_) => t.adapter.ok({
                'items': [
                  {..._session(DateTime(2026, 12, 3, 18, 30), 'Completed'), 'memberConfirmation': answer},
                ],
              }));
      await _open(tester);
      await _openTab(tester, 'Sessions');

      expect(find.text(label), findsOneWidget);
      expect(find.text('Completed'), findsNothing);
    });
  }

  _noteTests();

  testWidgets('one the desk took back says who, when and why', (tester) async {
    t.adapter.onGet(ApiEndpoints.sessions,
        respond: (_) => t.adapter.ok({
              'items': [
                {
                  ..._session(DateTime(2026, 12, 3, 18, 30), 'Completed'),
                  'memberConfirmation': 'Reversed',
                  'takenBack': {'at': '2020-12-29T12:00:00Z', 'byCoach': false, 'afterObjection': false, 'reason': 'Wrong day'},
                },
              ],
            }));
    await _open(tester);
    await _openTab(tester, 'Sessions');

    expect(find.text('Taken back · the front desk · 29 Dec 2020'), findsOneWidget);
    expect(find.text('Reason: Wrong day'), findsOneWidget);
  });
}

/// The member wrote "my knee hurt" after a session: the coach must meet it, not search for it.
void _noteTests() {
  void sessions() => t.adapter.onGet(ApiEndpoints.sessions,
      respond: (_) => t.adapter.ok({
            'items': [
              for (final day in [3, 5])
                {..._session(DateTime(2026, 12, day, 18, 30), 'Completed'), 'id': 's-$day', 'memberNote': 'note of day $day'},
            ],
          }));

  testWidgets('the notice opens that session on the sessions tab, once', (tester) async {
    sessions();
    final app = await openCoachApp(tester, t);
    app.push.tapped({'type': 'session_note', 'memberId': kClientId, 'sessionId': 's-3'});
    await tester.pumpAndSettle();

    final sheet = find.byType(BottomSheet);
    expect(find.descendant(of: sheet, matching: find.textContaining('note of day 3')), findsOneWidget);
    await app.back();
    expect(find.textContaining('note of day 5'), findsOneWidget, reason: 'the sessions tab is under it');

    await _openTab(tester, 'Overview');
    await _openTab(tester, 'Sessions');
    expect(sheet, findsNothing);
  });

  testWidgets('the sessions tab is on screen without pulling the tabs, 390 wide', (tester) async {
    sessions();
    await _open(tester, features: {
      FeatureFlagKeys.ptTrainingPlan,
      FeatureFlagKeys.ptPlanAssignment,
      FeatureFlagKeys.nutrition,
      FeatureFlagKeys.ptProgressMeasurements,
      FeatureFlagKeys.ptExerciseProgress,
    });
    tester.view.physicalSize = Size(390 * tester.view.devicePixelRatio, 844 * tester.view.devicePixelRatio);
    await tester.pumpAndSettle();
    expect(tester.getRect(_tab('Sessions')).right, lessThan(390));
  });
}

void _progressTests() {
  /// One check-in at 80 kg and the goal the server keeps.
  Map<String, dynamic>? goal;
  final journey = ApiEndpoints.clientProgressJourney(kClient);
  final goalPath = ApiEndpoints.clientProgressGoal(kClient);

  setUp(() {
    goal = null;
    t.adapter.onGet(journey,
        respond: (_) => t.adapter.ok({
              'userId': kClientId,
              'entries': [
                {...Samples.bodyMetric(), 'date': '2026-11-01', 'weight': 80.0},
              ],
              'goal': goal,
            }));
  });

  Future<CoachApp> setGoal(WidgetTester tester, String target) async {
    final app = await _open(tester);
    await _openTab(tester, 'Progress');
    await tapAndSettle(tester, find.byKey(const Key('journey-edit-goal')));
    await tapAndSettle(tester, find.byIcon(Icons.fitness_center));
    await tester.enterText(find.byType(TextField), target);
    await tapAndSettle(tester, find.byKey(const Key('goal_picker_save')));
    return app;
  }

  testWidgets('a goal set by the coach is saved for this client and shows at once, typed in any digits', (tester) async {
    t.adapter.onPut(goalPath, respond: (r) {
      goal = r.bodyAsMap;
      return t.adapter.ok(null);
    });

    final app = await setGoal(tester, '٨٢٫٥');

    expect(app.sent('PUT', goalPath), [
      {'goal': 'BuildMuscle', 'targetWeight': 82.5},
    ]);
    expect(t.sent('PUT', goalPath).single.q('gymId'), kGymId);
    expect(find.textContaining('82.5'), findsOneWidget);
  });

  testWidgets('a goal that was not saved says so', (tester) async {
    t.adapter.onPut(goalPath, respond: (_) => t.adapter.error(500));
    await setGoal(tester, '');
    expect(find.text("Couldn't save the goal. Try again."), findsOneWidget);
  });

  testWidgets('a goal for a client whose package is finished says there is no package', (tester) async {
    t.adapter.onPut(goalPath, respond: (_) => t.adapter.error(403));
    await setGoal(tester, '');
    expect(find.text('This client has no package with you'), findsOneWidget);
  });
}

void _progressPageTests() {
  final journey = ApiEndpoints.clientProgressJourney(kClient);

  testWidgets('progress that cannot load can be tried again', (tester) async {
    t = buildTestApiClient();
    var broken = true;
    t.adapter.onGet(journey,
        respond: (_) => broken ? t.adapter.error(500) : t.adapter.ok({'userId': kClientId, 'entries': <Object>[], 'goal': null}));
    await _open(tester);
    await _openTab(tester, 'Progress');
    expect(find.text("Couldn't load this client's progress"), findsOneWidget);

    broken = false;
    await tapAndSettle(tester, find.text('Retry'));
    expect(find.text("Couldn't load this client's progress"), findsNothing);
  });

  testWidgets('the measurements button opens the check-in of this client', (tester) async {
    t = buildTestApiClient();
    t.adapter.onGet(journey, respond: (_) => t.adapter.ok({'userId': kClientId, 'entries': <Object>[], 'goal': null}));
    final app = await _open(tester);
    await tapAndSettle(tester, find.text('Measurements'));
    expect(app.at, '$_page/measurements');
  });
}

void _overviewTests() {
  final intake = ApiEndpoints.gymMemberOnboarding(kGym, kClientMember);
  const records = {FeatureFlagKeys.gymMemberRecords};
  final form = {
    'id': 'intake-1',
    'memberId': kClientId,
    'fitnessLevel': 'beginner',
    'injuries': 'Bad left knee',
    'medicalHistory': 'Asthma',
    'medications': '',
    'fitnessGoals': 'Lose 5 kg before summer',
  };

  testWidgets('what the client told the gym about their body is on their page', (tester) async {
    t.adapter.onGet(intake, respond: (_) => t.adapter.ok(form));
    await _open(tester, features: records);
    for (final told in ['Beginner', 'Bad left knee', 'Asthma', 'Lose 5 kg before summer']) {
      expect(find.text(told), findsOneWidget);
    }
    expect(find.text('Medications'), findsNothing, reason: 'nothing was written there');
  });

  testWidgets('injuries that cannot load are never shown as none', (tester) async {
    var broken = true;
    t.adapter.onGet(intake, respond: (_) => broken ? t.adapter.error(500) : t.adapter.ok(form));
    await _open(tester, features: records);
    expect(find.text("Couldn't load the client's injuries and health notes. Try again."), findsOneWidget);

    broken = false;
    await tapAndSettle(tester, find.text('Retry'));
    expect(find.text('Bad left knee'), findsOneWidget);
  });

  testWidgets('a gym that keeps no member records is not asked for them', (tester) async {
    await _open(tester);
    expect(t.sent('GET', intake), isEmpty);
    expect(find.text('Retry'), findsNothing);
  });

  testWidgets('a package that cannot load is never shown as no package', (tester) async {
    var broken = true;
    t.adapter.onGet(ApiEndpoints.myClientPackages,
        respond: (_) => broken ? t.adapter.error(500) : t.adapter.ok([Samples.sessionPackage()]));
    await _open(tester);
    expect(find.text("Couldn't load the package. Try again."), findsOneWidget);

    broken = false;
    await tapAndSettle(tester, find.text('Retry'));
    expect(find.byKey(const ValueKey('active-package-card')), findsOneWidget);
    expect(find.text("Couldn't load the package. Try again."), findsNothing);
  });

  testWidgets('a client who cannot load can be tried again', (tester) async {
    var broken = true;
    t.adapter.onGet(ApiEndpoints.gymMemberById(kGym, kClientMember),
        respond: (_) => broken ? t.adapter.error(500) : t.adapter.ok(Samples.clientUser()));
    await _open(tester);

    broken = false;
    await tapAndSettle(tester, find.text('Retry'));
    expect(find.widgetWithText(AppBar, 'Mona Ali'), findsOneWidget);
  });
}

void _checkInTests() {
  final goalPath = ApiEndpoints.clientProgressGoal(kClient);

  setUp(() => t.adapter
    ..onGet(ApiEndpoints.clientProgressJourney(kClient),
        respond: (_) => t.adapter.ok({'userId': kClientId, 'entries': <Object>[], 'goal': null}))
    ..onPost(ApiEndpoints.bodyMetricsForClient, respond: (_) => t.adapter.created('entry-1')));

  /// Weighs the client and picks "Lose fat" down to [target] in one go.
  Future<CoachApp> checkIn(WidgetTester tester, {required String target}) async {
    final app = await openCoachApp(tester, t, phone: const Size(430, 4000));
    await app.go('$_page/measurements');
    await tester.enterText(find.byKey(const ValueKey('metric-weight')), '85');
    await tapAndSettle(tester, find.widgetWithText(ChoiceChip, 'Lose fat'));
    await tester.enterText(find.widgetWithText(TextField, 'Target weight (kg)'), target);
    await tester.pump();
    await tapAndSettle(tester, find.byKey(const ValueKey('save-measurements')));
    return app;
  }

  testWidgets('the goal picked with the measurements is saved with them', (tester) async {
    t.adapter.onPut(goalPath, respond: (_) => t.adapter.ok(null));
    final app = await checkIn(tester, target: '٧٢');
    expect(app.sent('POST', ApiEndpoints.bodyMetricsForClient), hasLength(1));
    expect(app.sent('PUT', goalPath), [
      {'goal': 'LoseFat', 'targetWeight': 72.0},
    ]);
    expect(app.at, '/home', reason: 'back where the coach came from');
  });

  testWidgets('a goal that was not saved with them is said, not hidden', (tester) async {
    t.adapter.onPut(goalPath, respond: (_) => t.adapter.error(500));
    await checkIn(tester, target: '72');
    expect(find.text('Measurements saved, but not the goal. Set it again from Progress.'), findsOneWidget);
  });

  testWidgets('a target weight that cannot be right is said before anything is saved', (tester) async {
    final app = await checkIn(tester, target: '7');
    expect(find.text('Enter the target weight, 30 to 250 kg'), findsOneWidget);
    expect(app.sent('POST', ApiEndpoints.bodyMetricsForClient), isEmpty);
  });
}

void _rosterTests() {
  testWidgets('a client is found by any spelling, and opens', (tester) async {
    t.adapter.onGet(ApiEndpoints.gymMembers(kGym),
        respond: (_) => t.adapter.ok({
              'items': [
                Samples.clientUser(),
                {...Samples.clientUser(id: 'client-2'), 'firstName': 'أسامة', 'lastName': 'علي'},
              ],
              'totalCount': 2,
            }));
    final app = await openCoachApp(tester, t);
    await app.go('/clients');

    await tester.enterText(find.byType(TextField), 'اسامه');
    await tester.pumpAndSettle();
    expect(find.text('أسامة علي'), findsOneWidget);
    expect(find.text('Mona Ali'), findsNothing);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('Try a different search'), findsOneWidget);
    await tapAndSettle(tester, find.byIcon(Icons.clear));
    await tapAndSettle(tester, find.text('Mona Ali'));
    expect(app.at, _page);
  });

  testWidgets('clients that cannot load are never shown as "no clients"', (tester) async {
    var broken = true;
    t.adapter.onGet(ApiEndpoints.gymMembers(kGym),
        respond: (_) => broken ? t.adapter.error(500) : t.adapter.ok({'items': <Object>[], 'totalCount': 0}));
    final app = await openCoachApp(tester, t);
    await app.go('/clients');
    expect(find.text('No clients found'), findsNothing);

    broken = false;
    await tapAndSettle(tester, find.text('Retry'));
    expect(find.text('Your clients will appear here'), findsOneWidget);
  });
}

void _intakeTests() {
  final path = ApiEndpoints.gymMemberOnboarding(kGym, kClientMember);

  testWidgets('saving says so and goes back; what the server refused stays on the screen', (tester) async {
    var refused = true;
    Map<String, dynamic>? saved;
    t.adapter
      ..onGet(path, respond: (_) => t.adapter.ok(saved))
      ..onPost(path, respond: (r) {
        if (refused) return t.adapter.error(500);
        saved = {...r.bodyAsMap!, 'memberId': kClientId};
        return t.adapter.ok(null);
      });
    final app = await _open(tester, features: {FeatureFlagKeys.gymMemberRecords});
    await app.go('$_page/onboarding');
    await tapAndSettle(tester, find.byType(DropdownButtonFormField<String>));
    await tapAndSettle(tester, find.text('Advanced').last);
    await fillFields(tester, {'Injuries': 'Left knee'});

    await tapAndSettle(tester, find.text('Save Form'));
    expect(find.text('Intake form saved'), findsNothing);
    expect(find.text('Left knee'), findsOneWidget);

    refused = false;
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tapAndSettle(tester, find.text('Save Form'));
    expect(find.text('Intake form saved'), findsOneWidget);
    expect(app.at, _page);
    final sent = app.sent('POST', path).last!;
    expect((sent['fitnessLevel'], sent['injuries']), ('advanced', 'Left knee'));
    expect(find.text('Left knee'), findsOneWidget, reason: "on the client's page at once");
  });
}
