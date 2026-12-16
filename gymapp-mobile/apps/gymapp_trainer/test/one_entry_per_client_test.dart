import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/one_entry_per_client.dart';

void main() {
  test('a client with two packages shows once, sessions added up', () {
    final entries = oneEntryPerClient([
      SessionPackageModel(
          id: 'free', memberId: 'm1', remainingSessions: 2, totalSessions: 3,
          createdAt: DateTime(2026, 12, 1)),
      SessionPackageModel(
          id: 'paid', memberId: 'm1', memberName: 'Osama Rashad', remainingSessions: 8,
          totalSessions: 8, createdAt: DateTime(2026, 12, 10)),
      const SessionPackageModel(
          id: 'other', memberId: 'm2', memberName: 'Loay Motaz', remainingSessions: 5,
          totalSessions: 10),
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
      SessionPackageModel(id: 'paid', memberId: 'm1', createdAt: DateTime(2026, 11, 1)),
      SessionPackageModel(id: 'trial', memberId: 'm1', isTrial: true, createdAt: DateTime(2026, 12, 1)),
    ]).single;
    expect(mixed.id, 'trial');
    expect(mixed.isTrial, isFalse);

    final trialsOnly =
        oneEntryPerClient([const SessionPackageModel(id: 't', memberId: 'm1', isTrial: true)]).single;
    expect(trialsOnly.isTrial, isTrue);
  });
}
