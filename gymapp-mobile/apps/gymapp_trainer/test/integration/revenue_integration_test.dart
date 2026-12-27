import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/features/revenue/presentation/providers/revenue_providers.dart';

import 'helpers/sample_payloads.dart';
import 'helpers/signed_in_coach.dart';
import 'helpers/test_api_client.dart';

/// The coach's earnings and client packages, loaded the way the app loads them. (These tests used
/// to send the requests themselves, one of them with a parameter the app never sends.)
void main() {
  late TestApiClient t;
  setUp(() => t = buildTestApiClient());

  Future<T> load<T>(AutoDisposeFutureProvider<T> provider) async {
    final container = await signedInCoach(t);
    addTearDown(container.dispose);
    container.listen(provider, (_, __) {});
    return container.read(provider.future);
  }

  group('earnings', () {
    test('are asked for this coach, in this gym, from the 1st of the month to today', () async {
      t.adapter.onGet(ApiEndpoints.trainerEarnings(kTrainer), respond: (_) => t.adapter.ok(Samples.trainerEarnings()));

      final earnings = await load(trainerEarningsProvider);

      final asked = t.requestWhere(method: 'GET', path: '/api/v1/billing/trainers/$kTrainerId/earnings');
      final now = DateTime.now();
      expect((asked.q('gymId'), asked.q('from'), asked.q('to')), (kGymId, apiDate(DateTime(now.year, now.month)), apiDate(now)));
      expect((earnings.totalSessions, earnings.totalEarningsEgp, earnings.currency), (24, 4800.0, 'EGP'));
      expect((earnings.records.single.memberId, earnings.records.single.rateApplied), ('client-1', 200.0));
    });

    test('that cannot be loaded are an error, never a month with 0 EGP', () async {
      t.adapter.onGet(ApiEndpoints.trainerEarnings(kTrainer), respond: (_) => t.adapter.error(500));

      await expectLater(load(trainerEarningsProvider), throwsA(isA<ApiException>()));
    });
  });

  group("the clients' packages", () {
    for (final (shape, wrap) in <(String, Object Function(List<Object>))>[
      ('a list', (items) => items),
      ('a page', (items) => {'items': items}),
    ]) {
      test('are read when the server sends them as $shape', () async {
        t.adapter.onGet(ApiEndpoints.myClientPackages, respond: (_) => t.adapter.ok(wrap([Samples.sessionPackage()])));

        final package = (await load(allClientPackagesProvider)).single;

        expect(t.requestWhere(path: '/api/v1/billing/packages/my-clients').q('gymId'), kGymId);
        expect((package.memberId, package.remainingSessions, package.totalSessions), ('client-1', 7, 10));
      });
    }

    test('that cannot be loaded are an error, never "no clients"', () async {
      t.adapter.onGet(ApiEndpoints.myClientPackages, respond: (_) => t.adapter.error(500));

      await expectLater(load(allClientPackagesProvider), throwsA(isA<ApiException>()));
    });
  });
}
