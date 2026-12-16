import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/one_entry_per_client.dart';

SessionPackageModel _pkg(String id, String member,
        {int left = 3, int total = 3, bool trial = false, DateTime? created, String? name}) =>
    SessionPackageModel(
      id: id,
      memberId: member,
      memberName: name,
      remainingSessions: left,
      totalSessions: total,
      isTrial: trial,
      createdAt: created,
    );

void main() {
  test('a client with two packages shows once, sessions added up', () {
    final entries = oneEntryPerClient([
      _pkg('free', 'm1', left: 2, total: 3, created: DateTime(2026, 12, 1)),
      _pkg('paid', 'm1', left: 8, total: 8, created: DateTime(2026, 12, 10), name: 'Osama Rashad'),
      _pkg('other', 'm2', left: 5, total: 10, name: 'Loay Motaz'),
    ]);

    expect(entries.map((e) => e.memberId), ['m2', 'm1']);
    final osama = entries.firstWhere((e) => e.memberId == 'm1');
    expect(osama.id, 'free'); // oldest package is used first
    expect(osama.remainingSessions, 10);
    expect(osama.totalSessions, 11);
    expect(osama.memberName, 'Osama Rashad');
  });

  test('a free trial is used before a paid package; trial badge only when all are trials', () {
    final mixed = oneEntryPerClient([
      _pkg('paid', 'm1', created: DateTime(2026, 11, 1)),
      _pkg('trial', 'm1', trial: true, created: DateTime(2026, 12, 1)),
    ]).single;
    expect(mixed.id, 'trial');
    expect(mixed.isTrial, isFalse);

    final trialsOnly = oneEntryPerClient([_pkg('t', 'm1', trial: true)]).single;
    expect(trialsOnly.isTrial, isTrue);
  });
}
