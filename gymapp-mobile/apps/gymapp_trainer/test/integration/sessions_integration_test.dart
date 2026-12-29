import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/providers.dart';
import 'package:gymapp_trainer/features/sessions/presentation/screens/live_session_screen.dart';
import 'package:gymapp_trainer/features/sessions/presentation/screens/post_session_log_screen.dart';

import 'helpers/coach_page.dart';
import 'helpers/sample_payloads.dart';
import 'helpers/signed_in_coach.dart';
import 'helpers/test_api_client.dart';

/// A booked session from its start to its closed log, in a gym that takes bookings. (These tests
/// used to send the requests themselves, so the screens could break without a failure.)
late TestApiClient t;

/// What the server has saved for the session. Like the real one, each save replaces the whole list.
late List<Map<String, dynamic>> _saved;
late String _status;

const _session = SessionId('session-1');
const _path = '/api/v1/scheduling/sessions/session-1';

/// `SessionExerciseLogDto` made from what the app sent.
Map<String, dynamic> _log(Map<String, dynamic> sent) => {
      'id': 'log-${sent['orderIndex']}',
      'sessionId': 'session-1',
      'exerciseId': null,
      'exerciseName': sent['exerciseName'],
      'exerciseNameAr': null,
      'orderIndex': sent['orderIndex'],
      'sets': sent['sets'] ?? (sent['setEntries'] as List).length,
      'reps': sent['reps'] ?? '10',
      'weight': sent['weight'],
      'notes': sent['notes'],
      'createdAt': '2026-12-20T10:00:00',
      'updatedAt': null,
      'target': null,
      'measure': sent['measure'] ?? 'reps',
      'setEntries': [
        for (final s in sent['setEntries'] as List? ?? const [])
          {'reps': (s as Map)['reps'], 'seconds': s['seconds'], 'weight': s['weight'], 'note': s['note']},
      ],
    };

/// Opens the app on the live session; its log and Home are where the app goes next.
Future<void> _open(WidgetTester tester, {String at = '/sessions/session-1/live', String locale = 'en'}) async {
  final container = (await tester.runAsync(
    () => signedInCoach(t, overrides: [testModeProvider.overrideWith((ref) => false)]),
  ))!;
  addTearDown(container.dispose);
  tester.view.physicalSize = const Size(1200, 2800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp.router(
      routerConfig: GoRouter(initialLocation: at, routes: [
        GoRoute(path: '/sessions/:id/live', builder: (_, s) => LiveSessionScreen(sessionId: s.pathParameters['id']!)),
        GoRoute(
          path: '/sessions/:id/log',
          builder: (_, s) => PostSessionLogScreen(sessionId: s.pathParameters['id']!, initialNotes: s.extra as String?),
        ),
        GoRoute(path: '/home', builder: (_, __) => const Text('home')),
      ]),
      locale: Locale(locale),
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
    ),
  ));
  await tester.pumpAndSettle();
}

typedef _WrittenSet = ({String exercise, String reps, String weight});

Future<void> _addSet(WidgetTester tester, _WrittenSet set) async {
  await tapAndSettle(tester, find.text('Add Set'));
  await fillFields(tester, {'Exercise': set.exercise, 'Reps': set.reps, 'Weight (kg)': set.weight});
  await tapAndSettle(tester, find.text('Log'));
}

Future<void> _complete(WidgetTester tester) async {
  await tapAndSettle(tester, find.text('Complete Session'));
  await tapAndSettle(tester, find.text('Yes, complete'));
}

/// The exercises the server has at the end, each with its sets: "Squat 10x60.0 8x70.0".
List<String> _kept() => [
      for (final log in _saved)
        [log['exerciseName'], for (final s in log['setEntries'] as List) '${(s as Map)['reps']}x${s['weight']}'].join(' '),
    ];

void main() {
  setUp(() {
    t = buildTestApiClient();
    _saved = [];
    _status = 'Confirmed';
    void moves(String step, {required String from, required String to}) => t.adapter.onPost('$_path/$step', respond: (_) {
          if (_status != from) return t.adapter.error(400, code: 'Scheduling.InvalidStatusTransition');
          _status = to;
          return t.adapter.noContent();
        });
    moves('start', from: 'Confirmed', to: 'InProgress');
    moves('complete', from: 'InProgress', to: 'Completed');
    t.adapter
      ..onGet(ApiEndpoints.sessionById(_session), respond: (_) => t.adapter.ok(Samples.session(status: _status)))
      ..onGet(ApiEndpoints.sessionExerciseLogs(_session), respond: (_) => t.adapter.ok(_saved))
      ..onPost(ApiEndpoints.sessionTrainerLog(_session), respond: (_) => t.adapter.noContent())
      ..onGet(ApiEndpoints.gymMembers(kGym), respond: (_) => t.adapter.ok({'items': [Samples.clientUser()]}));
  });
  group('the session', _liveTests);
  group('its log', _logTests);
  group('nothing the coach wrote is lost without a word', _keptTests);
  group('leaving and coming back', _leavingTests);
}

void _serverSavesExercises() => t.adapter.onPost(ApiEndpoints.sessionExerciseLogs(_session), respond: (r) {
      _saved = [for (final i in r.bodyAsMap!['items'] as List) _log(Map<String, dynamic>.from(i as Map))];
      return t.adapter.created(_saved);
    });

void _liveTests() {
  testWidgets('it is started, completed, and only then its sets are saved, one exercise with all its sets', (tester) async {
    _serverSavesExercises();
    await _open(tester);
    expect(find.text('Mona Ali'), findsOneWidget);
    await _addSet(tester, (exercise: 'Squat', reps: '10', weight: '60'));
    await _addSet(tester, (exercise: 'Squat', reps: '8', weight: '70'));
    await _addSet(tester, (exercise: 'Push up', reps: '15', weight: ''));

    await _complete(tester);

    expect([for (final r in t.adapter.recorded) if (r.method == 'POST' && r.path.startsWith(_path)) r.path.substring(_path.length)],
        ['/start', '/complete', '/exercise-logs']);
    expect(_kept(), ['Squat 10x60.0 8x70.0', 'Push up 15xnull']);
    expect(find.text('Session completed!'), findsOneWidget);
  });

  testWidgets('a session that is already running opens again instead of refusing', (tester) async {
    _status = 'InProgress';
    await _open(tester);

    expect(find.text('Live Session'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a session that is over is not run again: the coach is told, and no timer starts', (tester) async {
    _status = 'Completed';
    await _open(tester);

    expect(find.text('This session cannot be started in its current status.'), findsOneWidget);
    expect(find.text('Live Session'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a session that is not completed keeps the coach on it, with the sets still there', (tester) async {
    await _open(tester);
    await _addSet(tester, (exercise: 'Squat', reps: '10', weight: '60'));

    await tapAndSettle(tester, find.text('Complete Session'));
    await tapAndSettle(tester, find.text('Cancel'));

    expect(_status, 'InProgress');
    expect(find.text('Squat'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('sets that could not be saved are said, so the coach writes them again', (tester) async {
    t.adapter.onPost(ApiEndpoints.sessionExerciseLogs(_session), respond: (_) => t.adapter.error(503));
    await _open(tester);
    await _addSet(tester, (exercise: 'Squat', reps: '10', weight: '60'));

    await _complete(tester);

    expect(find.text('Session completed!'), findsOneWidget);
    expect(find.text('The session is done, but its exercises were not saved. Add them here.'), findsOneWidget);
  });
}

void _logTests() {
  Future<void> addExercise(WidgetTester tester, String name) async {
    await tapAndSettle(tester, find.text('Exercise'));
    await fillFields(tester, {'Exercise name': name, 'Sets': '2', 'Reps': '12', 'Weight (kg)': '20'});
  }

  testWidgets('an exercise added on the log is saved after the ones done live, which stay as they were', (tester) async {
    _serverSavesExercises();
    await _open(tester);
    await _addSet(tester, (exercise: 'Squat', reps: '10', weight: '60'));
    await _addSet(tester, (exercise: 'Squat', reps: '8', weight: '70'));
    await _complete(tester);
    expect(find.text('Saved from the session: Squat'), findsOneWidget);

    await addExercise(tester, 'Row');
    await tapAndSettle(tester, find.text('Close Session'));

    expect([for (final log in _saved) (log['exerciseName'], log['orderIndex'])], [('Squat', 0), ('Row', 1)]);
    expect(_kept().first, 'Squat 10x60.0 8x70.0');
    expect((_saved.last['sets'], _saved.last['reps'], _saved.last['weight']), (2, '12', 20.0));
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets("the coach's notes go with the log, and no empty list of exercises", (tester) async {
    await _open(tester, at: '/sessions/session-1/log');

    await fillFields(tester, {'Notes': ' Pull day next '});
    await tapAndSettle(tester, find.text('Close Session'));

    expect(t.sent('POST', '$_path/trainer-log').single.bodyAsMap, {
      'trainerId': kTrainerId,
      'exercisesPerformed': 'Pull day next',
      'clientEffortRating': 5,
      'nextSessionFocus': 'Pull day next',
      'attendanceConfirmed': true,
    });
    expect(t.sent('POST', '$_path/exercise-logs'), isEmpty, reason: 'an empty list would wipe what is saved');
  });

  testWidgets('trying again after the exercises failed does not send the notes twice', (tester) async {
    var online = false;
    t.adapter.onPost(ApiEndpoints.sessionExerciseLogs(_session),
        respond: (_) => online ? t.adapter.created(<Object>[]) : t.adapter.error(503));
    await _open(tester, at: '/sessions/session-1/log');
    await addExercise(tester, 'Row');

    await tapAndSettle(tester, find.text('Close Session'));
    expect(find.text('home'), findsNothing);
    online = true;
    await tapAndSettle(tester, find.text('Close Session'));

    expect(t.sent('POST', '$_path/trainer-log'), hasLength(1), reason: 'the server refuses a second one');
    expect(t.sent('POST', '$_path/exercise-logs'), hasLength(2));
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('when what was saved live cannot be read, nothing is saved over it', (tester) async {
    _serverSavesExercises();
    await _open(tester);
    await _addSet(tester, (exercise: 'Squat', reps: '10', weight: '60'));
    await _complete(tester);
    final squat = _saved;
    await addExercise(tester, 'Row');
    _saved = [{'broken': true}];

    await tapAndSettle(tester, find.text('Close Session'));

    expect(t.sent('POST', '$_path/exercise-logs'), hasLength(1), reason: 'only the live save of $squat');
    expect(find.text('home'), findsNothing);
  });
}

void _keptTests() {
  Finder dialogField(String label) => find.byWidgetPredicate((w) => w is AppTextField && w.label == label);

  testWidgets('a set with no exercise or no reps is refused there, not listed and then left out', (tester) async {
    _serverSavesExercises();
    await _open(tester);
    await tapAndSettle(tester, find.text('Add Set'));
    await tapAndSettle(tester, find.text('Log'));
    expect(find.text('Write the exercise and how many reps.'), findsOneWidget);

    await tester.enterText(dialogField('Exercise'), 'Squat');
    await tester.enterText(dialogField('Reps'), '0');
    await tapAndSettle(tester, find.text('Log'));
    expect(find.text('Write the exercise and how many reps.'), findsOneWidget);

    await tester.enterText(dialogField('Reps'), '1');
    await tapAndSettle(tester, find.text('Log'));
    expect(find.text('1 reps'), findsOneWidget);
    await _complete(tester);
    expect(_kept(), ['Squat 1xnull']);
  });
}

void _leavingTests() {
  testWidgets('leaving a running session with sets written asks first', (tester) async {
    await _open(tester, at: '/home');
    GoRouter.of(tester.element(find.text('home'))).push('/sessions/session-1/live');
    await tester.pumpAndSettle();
    await _addSet(tester, (exercise: 'Squat', reps: '10', weight: '60'));

    await tapAndSettle(tester, find.byType(BackButton));
    await tapAndSettle(tester, find.text('Stay'));
    expect(find.text('Squat'), findsOneWidget);

    await tapAndSettle(tester, find.byType(BackButton));
    await tapAndSettle(tester, find.text('Leave'));
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('with nothing written, back goes straight back', (tester) async {
    await _open(tester, at: '/home');
    GoRouter.of(tester.element(find.text('home'))).push('/sessions/session-1/live');
    await tester.pumpAndSettle();
    await tapAndSettle(tester, find.byType(BackButton));
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('a session that could not start yet starts on Retry', (tester) async {
    _status = 'Pending';
    await _open(tester);
    expect(find.text('Session not started'), findsOneWidget);

    _status = 'Confirmed';
    await tapAndSettle(tester, find.text('Retry'));

    expect(_status, 'InProgress');
    expect(find.text('Live Session'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('numbers written on the log with no exercise name are asked about, not dropped', (tester) async {
    _serverSavesExercises();
    await _open(tester, at: '/sessions/session-1/log');
    await tapAndSettle(tester, find.text('Exercise'));
    await fillFields(tester, {'Weight (kg)': '20'});

    await tapAndSettle(tester, find.text('Close Session'));
    expect(find.text('One exercise has no name. Write it, or remove the exercise.'), findsOneWidget);
    expect(t.sent('POST', '$_path/trainer-log'), isEmpty);

    await tapAndSettle(tester, find.byTooltip('Remove'));
    await tapAndSettle(tester, find.text('Close Session'));
    expect(find.text('home'), findsOneWidget);
    expect(_saved, isEmpty);
  });

  testWidgets('in Arabic, the whole way is in Arabic', (tester) async {
    _serverSavesExercises();
    await _open(tester, locale: 'ar');
    expect(find.text('جلسة نشطة'), findsOneWidget);
    await tapAndSettle(tester, find.text('إضافة'));
    await fillFields(tester, {'التمرين': 'سكوات', 'تكرار': '١٠', 'وزن (كج)': '٦٢٫٥'});
    await tapAndSettle(tester, find.text('تسجيل'));
    expect(find.text('10 عدات • 62.5 كج'), findsOneWidget);

    await tapAndSettle(tester, find.text('اتمام الجلسة'));
    await tapAndSettle(tester, find.text('نعم، انهي'));

    expect(find.text('تمت الجلسة بنجاح!'), findsOneWidget);
    expect(find.text('اتسجل في الحصة: سكوات'), findsOneWidget);
    final english = find.byWidgetPredicate((w) => w is Text && RegExp('[a-zA-Z]{3,}').hasMatch(w.data ?? ''));
    expect(tester.widgetList<Text>(english).map((w) => w.data), ['Mona Ali']);
  });
}
