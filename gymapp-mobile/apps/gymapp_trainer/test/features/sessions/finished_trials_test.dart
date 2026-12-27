import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/features/revenue/presentation/providers/revenue_providers.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/finished_packages.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/trial_recap_widgets.dart';

/// Home's "Finished trials — send the plan": people who tried private training and did not buy yet.
const _trialUsedUp = SessionPackageModel(id: 't1', memberId: 'mona', totalSessions: 2, status: 'Exhausted', isTrial: true);
const _trialRunning = SessionPackageModel(id: 't2', memberId: 'mona', totalSessions: 2, remainingSessions: 1, isTrial: true);
const _bought = SessionPackageModel(id: 'p1', memberId: 'mona', totalSessions: 12, remainingSessions: 9);
const _boughtAndUsedUp = SessionPackageModel(id: 'p1', memberId: 'mona', totalSessions: 12, status: 'Exhausted');
const _omarBought = SessionPackageModel(id: 'p2', memberId: 'omar', totalSessions: 12, remainingSessions: 9);

Future<ProviderContainer> _coachOf(List<SessionPackageModel> packages) async {
  final container = ProviderContainer(overrides: [allClientPackagesProvider.overrideWith((ref) async => packages)]);
  addTearDown(container.dispose);
  container.listen(allClientPackagesProvider, (_, __) {});
  await container.read(allClientPackagesProvider.future);
  return container;
}

Future<List<String>> _toFollowUp(List<SessionPackageModel> packages) async =>
    [for (final p in (await _coachOf(packages)).read(finishedTrialsProvider)) p.id];

void main() {
  test('a client who used up the free trial and did not buy is there', () async {
    expect(await _toFollowUp(const [_trialUsedUp, _omarBought]), ['t1'], reason: "another client's package changes nothing");
  });

  test('a client still on the trial, or who only ever paid, is not', () async {
    expect(await _toFollowUp(const [_trialRunning]), isEmpty);
    expect(await _toFollowUp(const [_boughtAndUsedUp]), isEmpty);
  });

  test('a client who bought a package after the trial is not', () async {
    expect(await _toFollowUp(const [_trialUsedUp, _bought]), isEmpty);
  });

  test('a client who bought and finished that package is asked to renew, not sent a trial plan again', () async {
    final coach = await _coachOf(const [_trialUsedUp, _boughtAndUsedUp]);

    expect(coach.read(finishedPackagesProvider).map((p) => p.id), ['p1']);
    expect(coach.read(finishedTrialsProvider), isEmpty);
  });

  // The desk's own follow-up list keeps this client: sessions the gym gave away are not a purchase.
  test('a client who used up the trial and then sessions the desk gave for free is still to follow up', () async {
    final coach = await _coachOf([_trialUsedUp, _boughtAndUsedUp.copyWith(totalPrice: const MoneyModel(amount: 0))]);

    expect(coach.read(finishedTrialsProvider).map((p) => p.id), ['t1']);
    expect(coach.read(finishedPackagesProvider), isEmpty, reason: 'there is nothing to renew yet');
  });

  test('a package brought in from the gym\'s old records was bought, though it carries no price', () async {
    final imported = _boughtAndUsedUp.copyWith(totalPrice: const MoneyModel(amount: 0), templateId: importedPackageTemplateId);
    final coach = await _coachOf([_trialUsedUp, imported]);

    expect(coach.read(finishedTrialsProvider), isEmpty);
    expect(coach.read(finishedPackagesProvider).map((p) => p.id), ['p1']);
  });
}
