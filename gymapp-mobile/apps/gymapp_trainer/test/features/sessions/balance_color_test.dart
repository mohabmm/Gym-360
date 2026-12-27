import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/client_tile.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/one_entry_per_client.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/record_session/record_session_strings.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/record_session/recorded_balances.dart';

/// Sessions left, as the coach sees them: the colour that says "talk about renewing", and the count.
SessionPackageModel _left(int left, {int of = 12, String id = 'p', String? name, DateTime? bought, bool isTrial = false}) =>
    SessionPackageModel(
        id: id, memberId: 'm', memberName: name, totalSessions: of, remainingSessions: left, createdAt: bought, isTrial: isTrial);

void main() {
  test('red on the last session, amber at 3 and 2, no colour before that', () {
    final colors = {for (final left in [0, 1, 2, 3, 4, 12]) left: packageBalanceColor(_left(left))};

    expect(colors, {0: AppColors.error, 1: AppColors.error, 2: AppColors.warning, 3: AppColors.warning, 4: null, 12: null});
  });

  test('a new package of 3 or 1 is not "running low" on its first day', () {
    expect(packageBalanceColor(_left(3, of: 3)), isNull);
    expect(packageBalanceColor(_left(1, of: 1)), isNull);
  });

  test('before recording, the coach reads the count one lower after it', () {
    expect(const RecordSessionStrings(true).leftAfter(3, 12), 'متبقي 3 من 12 ← 2 بعد هذه الحصة');
  });

  test('a client with two packages is one client with all their sessions, used from the free one first', () {
    final free = _left(1, of: 2, id: 'free', isTrial: true, bought: DateTime(2026, 12, 20));
    final paid = _left(12, id: 'paid', name: 'Mona Ali', bought: DateTime(2026, 12, 1));

    final client = oneEntryPerClient([paid, free]).single;

    expect((client.id, client.memberName), ('free', 'Mona Ali'));
    expect((client.remainingSessions, client.totalSessions, client.isTrial), (13, 14, false));
  });

  test('of two paid packages the older is used first', () {
    final older = _left(2, id: 'older', bought: DateTime(2026, 11, 1));
    final newer = _left(12, id: 'newer', bought: DateTime(2026, 12, 1));

    expect(oneEntryPerClient([newer, older]).single.id, 'older');
  });

  test('the last session just recorded shows 0 left at once, not 1', () {
    final now = DateTime(2026, 12, 27, 18);

    final shown = withRecordedSessions([_left(1)], {'m': RecordedBalance(remaining: 0, at: now)}, now);

    expect(shown.single.remainingSessions, 0);
  });
}
