import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/router.dart';

import '../integration/helpers/coach_app.dart';
import '../integration/helpers/coach_page.dart';
import '../integration/helpers/sample_payloads.dart';
import '../integration/helpers/test_api_client.dart';

/// The wrong client, the wrong day, the same session twice: the coach is asked before a second one
/// at the same hour, and can undo what he recorded today.
late TestApiClient t;

final _recorded = find.text('Session recorded ✅');
final _undo = find.byKey(const ValueKey('undo-session'));

void main() {
  setUp(() async {
    t = buildTestApiClient();
    t.adapter
      ..onGet(ApiEndpoints.traineePlans(kClientId), respond: (_) => t.adapter.ok({'active': null, 'history': <Object>[]}))
      ..onPost(ApiEndpoints.sessionUndo('sess-1'), respond: (_) => t.adapter.noContent());
    await openPhoneStores();
  });
  group('right after recording', _afterRecordingTests);
  group('from the session itself', _laterTests);
  group('a second one at the same hour', _overlapTests);
}

void _answersRecorded() => t.adapter.onPost(ApiEndpoints.sessionQuickLog,
    respond: (_) => t.adapter.ok({
          'sessionId': 'sess-1',
          'remainingSessions': 7,
          'alreadyLogged': false,
          'date': '2026-12-20',
          'startTime': '18:30:00',
        }));

Future<void> _record(WidgetTester tester) async {
  await tapAndSettle(tester, find.byKey(const ValueKey('log-session')).first);
  await tapAndSettle(tester, find.byKey(const ValueKey('record-session')));
}

void _afterRecordingTests() {
  testWidgets('it is undone after one question, and the sheet closes', (tester) async {
    _answersRecorded();
    final app = await openCoachApp(tester, t);
    await _record(tester);

    await tapAndSettle(tester, _undo);
    expect(app.sent('POST', ApiEndpoints.sessionUndo('sess-1')), isEmpty, reason: 'asked first');
    await tapAndSettle(tester, find.byKey(const ValueKey('undo-session-yes')));

    expect(app.sent('POST', ApiEndpoints.sessionUndo('sess-1')), hasLength(1));
    expect(_recorded, findsNothing);
    expect(find.text('Session undone. It is back in the package.'), findsOneWidget);
    expect(app.at, AppRoutes.home);
  });
}

void _laterTests() {
  Future<CoachApp> openSession(WidgetTester tester, {required bool canUndo, String trainer = kTrainerId}) async {
    t.adapter.onGet(ApiEndpoints.sessions,
        respond: (r) => t.adapter.ok({
              'items': [
                if (r.q('memberId') == kClientId)
                  {...Samples.session(id: 'sess-1', status: 'Completed'), 'trainerId': trainer, 'canUndo': canUndo},
              ],
              'totalCount': 1,
            }));
    final app = await openCoachApp(tester, t);
    await app.go('/clients/client-1');
    await tester.ensureVisible(find.widgetWithText(Tab, 'Sessions'));
    await tapAndSettle(tester, find.widgetWithText(Tab, 'Sessions'));
    await tapAndSettle(tester, find.byType(ListTile).last);
    return app;
  }

  testWidgets('one recorded today can be undone there too', (tester) async {
    final app = await openSession(tester, canUndo: true);
    await tapAndSettle(tester, _undo);
    await tapAndSettle(tester, find.byKey(const ValueKey('undo-session-yes')));

    expect(app.sent('POST', ApiEndpoints.sessionUndo('sess-1')), hasLength(1));
    expect(app.at, '/clients/client-1');
  });

  _countTests(openSession);

  testWidgets("an older one, or another coach's, offers no undo", (tester) async {
    await openSession(tester, canUndo: false);
    expect(find.text('Status: Completed'), findsOneWidget);
    expect(_undo, findsNothing);
  });

  // Only the newest session could get its exercises: a coach who writes his day in the evening lost the rest.
  testWidgets('any past session can get its exercises', (tester) async {
    final app = await openSession(tester, canUndo: false);
    await tapAndSettle(tester, find.byKey(const ValueKey('session-exercises')));

    expect(app.at, '/pt-sessions/sess-1/exercises');
  });

  testWidgets("another coach's session cannot be written on", (tester) async {
    await openSession(tester, canUndo: true, trainer: 'trainer-9');
    expect(find.byKey(const ValueKey('session-exercises')), findsNothing);
    expect(_undo, findsNothing);
  });
}

/// The package counts the session back a few seconds after the server took it back.
void _countTests(Future<CoachApp> Function(WidgetTester tester, {required bool canUndo}) openSession) {
  /// What the server says he has left, one answer after the other; the last one stays.
  void left(List<int> answers) => t.adapter.onGet(ApiEndpoints.myClientPackages, respond: (_) {
        final sessions = answers.length > 1 ? answers.removeAt(0) : answers.single;
        return t.adapter.ok([
          {
            ...Samples.sessionPackage(),
            'totalSessions': 8,
            'remainingSessions': sessions,
            'status': sessions == 0 ? 'Exhausted' : 'Active',
          },
        ]);
      });

  Future<void> undo(WidgetTester tester) async {
    await tapAndSettle(tester, _undo);
    await tapAndSettle(tester, find.byKey(const ValueKey('undo-session-yes')));
    await tester.ensureVisible(find.widgetWithText(Tab, 'Overview'));
    await tapAndSettle(tester, find.widgetWithText(Tab, 'Overview'));
  }

  testWidgets('his page and the next record window count it back at once', (tester) async {
    left([6]);
    await openSession(tester, canUndo: true);
    await undo(tester);
    expect(find.textContaining('7 of 8'), findsOneWidget);

    await tapAndSettle(tester, find.byKey(const ValueKey('log-session')).first);
    expect(find.descendant(of: find.byType(BottomSheet), matching: find.textContaining('7')), findsWidgets);
  });

  testWidgets('the last session of a package, undone: the package runs again within seconds', (tester) async {
    left([0, 0, 1]);
    await openSession(tester, canUndo: true);
    await undo(tester);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.textContaining('1 of 8'), findsOneWidget);
  });
}

void _overlapTests() {
  /// The server records only once the coach said yes.
  void askFirst() => t.adapter.onPost(ApiEndpoints.sessionQuickLog,
      respond: (r) => r.bodyAsMap!['askIfOverlaps'] == true
          ? t.adapter.error(409,
              code: 'Scheduling.QuickLog.Overlaps.Conflict', extras: {'date': '2026-12-20', 'startTime': '20:00:00'})
          : t.adapter.ok({'sessionId': 'sess-2', 'remainingSessions': 6, 'alreadyLogged': false}));

  testWidgets('he is told the hour of the first and records another only on a yes', (tester) async {
    askFirst();
    final app = await openCoachApp(tester, t);
    await _record(tester);
    expect(find.text('A session at 8:00 PM is already recorded'), findsOneWidget);
    expect(_recorded, findsNothing);

    await tapAndSettle(tester, find.byKey(const ValueKey('record-another')));

    expect(_recorded, findsOneWidget);
    expect(app.sent('POST', ApiEndpoints.sessionQuickLog), hasLength(2));
  });

  testWidgets('a no records nothing and leaves the time to be changed', (tester) async {
    askFirst();
    final app = await openCoachApp(tester, t);
    await _record(tester);
    await tapAndSettle(tester, find.text('No'));

    expect(app.sent('POST', ApiEndpoints.sessionQuickLog), hasLength(1));
    expect(_recorded, findsNothing);
    expect(find.byKey(const ValueKey('record-session')), findsOneWidget);
  });
}
