import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/providers.dart';
import 'package:gymapp_trainer/features/revenue/presentation/providers/revenue_providers.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/record_session/recorded_balances.dart';

import 'helpers/test_api_client.dart';

/// The server saves a recorded session at once but updates the package a few seconds later.
/// The coach's lists reload right after recording, inside that gap.
void main() {
  test('the list reloaded right after recording already shows one session fewer', () async {
    final t = buildTestApiClient();
    // The server's list has not caught up yet: it still says 8 of 12.
    t.adapter.onGet(ApiEndpoints.myClientPackages,
        respond: (_) => t.adapter.ok([
              {'id': 'pkg-1', 'memberId': kClientId, 'totalSessions': 12, 'remainingSessions': 8, 'status': 'Active'},
            ]));
    final container = ProviderContainer(overrides: [
      apiClientProvider.overrideWithValue(t.apiClient),
      secureStorageProvider.overrideWithValue(t.storage),
      clockProvider.overrideWithValue(() => DateTime(2026, 12, 22, 11)),
    ]);
    addTearDown(container.dispose);
    await container.read(activeGymIdProvider.notifier).setInitialGym(kGymId);
    final keepAlive = container.listen(allClientPackagesProvider, (_, __) {});
    addTearDown(keepAlive.close);
    expect((await container.read(allClientPackagesProvider.future)).single.remainingSessions, 8);

    // What the record-session button does with the server's answer ("7 left").
    container.read(recordedBalancesProvider.notifier).remember(kClientId, 7);

    expect((await container.read(allClientPackagesProvider.future)).single.remainingSessions, 7);
  });
}
