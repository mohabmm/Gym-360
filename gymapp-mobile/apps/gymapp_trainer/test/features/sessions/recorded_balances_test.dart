import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/record_session/recorded_balances.dart';

final _now = DateTime(2026, 12, 22, 11);

SessionPackageModel _package(String id, {int left = 3, String member = 'm1', String status = 'Active'}) =>
    SessionPackageModel(id: id, memberId: member, totalSessions: 3, remainingSessions: left, usedSessions: 3 - left, status: status);

Map<String, RecordedBalance> _recorded(int remaining, {Duration ago = Duration.zero}) =>
    {'m1': RecordedBalance(remaining: remaining, at: _now.subtract(ago))};

List<int> _leftAfter(List<SessionPackageModel> packages, Map<String, RecordedBalance> recorded) =>
    withRecordedSessions(packages, recorded, _now).map((p) => p.remainingSessions).toList();

void main() {
  test('a session recorded a moment ago is counted before the server list catches up', () {
    final shown = withRecordedSessions([_package('p1')], _recorded(2), _now).single;

    expect((shown.remainingSessions, shown.usedSessions), (2, 1));
  });

  test('other clients keep their own count', () {
    expect(_leftAfter([_package('p1'), _package('p2', member: 'm2')], _recorded(2)), [2, 3]);
  });

  test('once the server list shows the session, it is shown as sent', () {
    expect(_leftAfter([_package('p1', left: 1)], _recorded(2)), [1]);
  });

  test('an old recorded count no longer replaces the list', () {
    expect(_leftAfter([_package('p1')], _recorded(2, ago: const Duration(minutes: 3))), [3]);
  });

  test('with two packages to train on, the list is left as the server sent it', () {
    expect(_leftAfter([_package('p1'), _package('p2')], _recorded(2)), [3, 3]);
  });

  test('a finished package beside the running one does not block the count', () {
    expect(_leftAfter([_package('old', left: 0, status: 'Exhausted'), _package('p1')], _recorded(2)), [0, 2]);
  });

  group('a session undone', () {
    Map<String, RecordedBalance> back(int left) =>
        {'m1': RecordedBalance(remaining: left, at: _now, givenBack: true)};

    test('is back at once although the server list still counts it', () {
      final shown = withRecordedSessions([_package('p1', left: 2)], back(3), _now).single;
      expect((shown.remainingSessions, shown.usedSessions), (3, 0));
    });

    test('a list that already has it back is shown as sent', () {
      expect(_leftAfter([_package('p1')], back(3)), [3]);
    });
  });
}
