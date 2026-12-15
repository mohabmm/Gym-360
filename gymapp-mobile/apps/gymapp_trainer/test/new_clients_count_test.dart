import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/features/home/presentation/providers/trainer_dashboard_provider.dart';

SessionPackageModel _pkg(String id, String member, DateTime? created) =>
    SessionPackageModel(id: id, memberId: member, createdAt: created);

void main() {
  final now = DateTime(2026, 12, 15);

  test('counts members whose first package started this month', () {
    final packages = [
      _pkg('1', 'new-a', DateTime(2026, 12, 2)),
      _pkg('2', 'new-b', DateTime(2026, 12, 10)),
      _pkg('3', 'new-b', DateTime(2026, 12, 12)),
    ];
    expect(countNewClientsThisMonth(packages, now), 2);
  });

  test('a returning member who renews this month is not new', () {
    final packages = [
      _pkg('1', 'old', DateTime(2026, 10, 1)),
      _pkg('2', 'old', DateTime(2026, 12, 5)),
    ];
    expect(countNewClientsThisMonth(packages, now), 0);
  });

  test('ignores packages with no member or no date, and other years', () {
    final packages = [
      _pkg('1', '', DateTime(2026, 12, 5)),
      _pkg('2', 'x', null),
      _pkg('3', 'y', DateTime(2025, 12, 5)),
    ];
    expect(countNewClientsThisMonth(packages, now), 0);
  });
}
