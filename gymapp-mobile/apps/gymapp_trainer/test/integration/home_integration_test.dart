import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/features/home/presentation/providers/trainer_dashboard_provider.dart';

import 'helpers/mock_http_adapter.dart';
import 'helpers/sample_payloads.dart';
import 'helpers/signed_in_coach.dart';
import 'helpers/test_api_client.dart';

/// The numbers on the coach's home, loaded the way the app loads them for a signed-in coach.
/// (These tests used to send the requests themselves, so nothing the app asked for was checked.)
late TestApiClient t;

final _now = DateTime.now();

/// One of today's sessions, or a waiting request when asked with a status (as the server filters).
void _serverHasSessions(List<String> todayStatuses, {int waiting = 0}) =>
    t.adapter.onGet(ApiEndpoints.sessions, respond: (r) {
      final statuses = r.q('status') == null ? todayStatuses : List.filled(waiting, 'Pending');
      return t.adapter.ok({
        'items': [for (final (i, s) in statuses.indexed) Samples.session(id: '$s-$i', status: s)],
      });
    });

Future<TrainerDashboardData> _openHome() async {
  final container = await signedInCoach(t);
  addTearDown(container.dispose);
  container.listen(trainerDashboardProvider, (_, __) {});
  return container.read(trainerDashboardProvider.future);
}

RecordedRequest _asked(String path) => t.requestWhere(method: 'GET', path: path);

void main() {
  setUp(() => t = buildTestApiClient());
  _todayTests();
  _countTests();
  _noSignalTests();
}

void _todayTests() {
  test("today's list is this coach's sessions of today only", () async {
    _serverHasSessions(['Confirmed']);

    final home = await _openHome();

    final asked = t.adapter.recorded.firstWhere((r) => r.path == ApiEndpoints.sessions && r.q('status') == null);
    expect((asked.q('trainerId'), asked.q('gymId')), (kTrainerId, kGymId));
    expect((asked.q('from'), asked.q('to')), (apiDate(_now), apiDate(_now)));
    expect(home.todaySessions, hasLength(1));
  });

  test('a session that was cancelled, missed or not accepted yet is not on today', () async {
    _serverHasSessions(
      ['Pending', 'CancelledByTrainer', 'CancelledByMember', 'LateCancelled', 'NoShow', 'Confirmed', 'InProgress', 'Completed'],
      waiting: 2,
    );

    final home = await _openHome();

    expect([for (final s in home.todaySessions!) s.status], ['Confirmed', 'InProgress', 'Completed']);
    expect(home.pendingBookings, 2);
  });
}

void _countTests() {
  test("the client count is this coach's clients, not the whole gym", () async {
    t.adapter.onGet(ApiEndpoints.gymMembers(kGym),
        respond: (r) => t.adapter.ok({'items': [Samples.clientUser()], 'totalCount': r.q('trainerId') == kTrainerId ? 7 : 400}));

    expect((await _openHome()).totalClients, 7);
  });

  test('a session the desk took back is not on today', () async {
    t.adapter.onGet(ApiEndpoints.sessions,
        respond: (_) => t.adapter.ok({
              'items': [
                {...Samples.session(status: 'Completed'), 'memberConfirmation': 'Reversed'},
              ],
            }));

    expect((await _openHome()).todaySessions, isEmpty);
  });

  test('sessions done "this month" are counted from the 1st to today', () async {
    t.adapter.onGet(ApiEndpoints.sessionStats, respond: (_) => t.adapter.ok({'completedCount': 58}));

    expect((await _openHome()).sessionsCompletedThisMonth, 58);
    final asked = _asked(ApiEndpoints.sessionStats);
    expect((asked.q('from'), asked.q('to')), (apiDate(DateTime(_now.year, _now.month)), apiDate(_now)));
    expect(asked.q('trainerId'), kTrainerId);
  });

  test('unread messages are added up over all chats', () async {
    t.adapter.onGet(ApiEndpoints.conversations, respond: (_) => t.adapter.ok([
          {...Samples.conversation(), 'unreadCount': 2},
          {...Samples.conversation(), 'id': 'conv-2', 'unreadCount': 3},
          {...Samples.conversation(), 'id': 'conv-3'}..remove('unreadCount'),
        ]));

    expect((await _openHome()).unreadMessages, 5);
  });

  test('new clients this month come from the packages, and the rating from the public profile', () async {
    t.adapter.onGet(ApiEndpoints.myClientPackages, respond: (_) => t.adapter.ok([
          {...Samples.sessionPackage(), 'memberId': 'new', 'createdAt': _now.toIso8601String()},
          {...Samples.sessionPackage(), 'memberId': 'old', 'createdAt': '2025-01-10T10:00:00'},
        ]));
    t.adapter.onGet(ApiEndpoints.trainerPublicProfile(kTrainer), respond: (_) => t.adapter.ok(Samples.trainerPublicProfile()));

    final home = await _openHome();

    expect(home.newClientsThisMonth, 1);
    expect(home.averageRating, 4.7);
  });

  test('one card that cannot load leaves the others with their numbers', () async {
    t.adapter.onGet(ApiEndpoints.sessions, respond: (_) => t.adapter.error(500, code: 'INTERNAL'));
    t.adapter.onGet(ApiEndpoints.sessionStats, respond: (_) => t.adapter.ok({'completedCount': 58}));

    final home = await _openHome();

    expect((home.todaySessions, home.sessionsCompletedThisMonth), (null, 58));
  });
}

/// Home reloads whenever the coach comes back to the app, often with a weak signal on the gym floor.
void _noSignalTests() {
  test('no signal at all is an error, never a home full of zeros', () async {
    await expectLater(_openHome(), throwsA(isA<ApiException>()));
  });

  test('coming back with no signal keeps the numbers that were there', () async {
    var online = true;
    t.adapter.onGet(ApiEndpoints.sessionStats,
        respond: (_) => online ? t.adapter.ok({'completedCount': 58}) : t.adapter.error(503));
    final container = await signedInCoach(t);
    addTearDown(container.dispose);
    container.listen(trainerDashboardProvider, (_, __) {});
    await container.read(trainerDashboardProvider.future);

    online = false;
    container.invalidate(trainerDashboardProvider);
    await container.read(trainerDashboardProvider.future).then<void>((_) {}, onError: (_) {});

    expect(container.read(trainerDashboardProvider).valueOrNull?.sessionsCompletedThisMonth, 58);
  });
}
