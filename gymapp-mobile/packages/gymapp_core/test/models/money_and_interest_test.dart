import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

void main() {
  test('a payment shows its amount whether the server sends a number or an amount with its currency', () {
    final plain = PaymentModel.fromJson({'id': 'p', 'amount': 500, 'currency': 'EGP'});
    final enveloped = PaymentModel.fromJson({
      'id': 'p',
      'amount': {'amount': 750.5, 'currency': 'SAR'},
    });

    expect((plain.amount, plain.currency, plain.amountMoney), (500, 'EGP', null));
    expect((enveloped.amount, enveloped.currency), (750.5, 'SAR'));
    expect((enveloped.amountMoney?.amount, enveloped.amountMoney?.currency), (750.5, 'SAR'));
  });

  test('a payment is dated the day it was paid, and the day it was recorded only when that is unknown', () {
    final paid = DateTime(2026, 3, 1);
    final recorded = DateTime(2026, 12, 1);

    expect(PaymentModel(id: 'p', paidAt: paid, createdAt: recorded).day, paid);
    expect(PaymentModel(id: 'p', createdAt: recorded).day, recorded);
  });

  test('"request sent" stays only while the desk has not answered, with the package the member picked', () {
    final waiting = MyPackageInterest.fromJson({
      'pending': true,
      'createdAt': '2026-12-20T10:00:00Z',
      'requestedSessions': 12,
      'requestedPackageName': '12 sessions',
    });

    expect((waiting.pending, waiting.requestedSessions, waiting.requestedPackageName), (true, 12, '12 sessions'));
    expect(waiting.createdAt!.toUtc(), DateTime.utc(2026, 12, 20, 10));
    expect(MyPackageInterest.fromJson({'pending': false}).pending, isFalse);
    expect(MyPackageInterest.none.pending, isFalse);
  });

  test('a lead on the desk is open until it is sold or dismissed', () {
    PackageInterestLead lead(String? state) => PackageInterestLead.fromJson({'id': 'l', 'state': state});

    expect([for (final s in ['pending', null, 'converted', 'dismissed']) lead(s).isPending], [true, true, false, false]);
  });

  test('the coach\'s plan after the trial says how many sessions, and whether the trial is over', () {
    final recap = TrialRecapModel.fromJson({
      'packageId': 'k',
      'trainerName': 'Coach',
      'note': 'Twice a week',
      'recommendedSessions': 12,
      'sentAt': '2026-12-20T10:00:00Z',
      'trialFinished': true,
    });

    expect((recap.recommendedSessions, recap.note, recap.trainerName), (12, 'Twice a week', 'Coach'));
    expect(recap.trialFinished, isTrue);
    expect(TrialRecapModel.fromJson({}).trialFinished, isFalse);
  });
}
