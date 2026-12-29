import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/coach_lists.dart';
import '../../../../clients/presentation/providers/client_providers.dart';
import '../../../../plans/data/plan_api.dart';
import '../../../../plans/data/session_plan_days.dart';
import '../../../../revenue/presentation/providers/revenue_providers.dart';
import '../exercises/exercise_progress_providers.dart';
import 'recorded_balances.dart';

/// A session of this client was recorded, or taken back: everything that counts it is read again.
/// Takes the container and not a `ref`: the page that changed it may be gone by now.
void refreshAfterSession(ProviderContainer container, String clientId) {
  refreshCoachLists(container.invalidate);
  container
    // The client's page: its sessions list and the sessions left on the package.
    ..invalidate(clientDetailProvider(clientId))
    ..invalidate(clientExerciseProgressProvider(clientId))
    ..invalidate(traineePlansProvider(clientId))
    ..invalidate(sessionPlanDaysProvider(clientId));
}

/// A session of this client was undone. His page and the next record window count it back at once;
/// the package itself has it a few seconds later, so the lists are read once more by then.
void refreshAfterUndo(ProviderContainer container, String clientId) {
  final shown = container.read(allClientPackagesProvider).valueOrNull ?? const [];
  container.read(recordedBalancesProvider.notifier).giveBack(clientId, shown);
  refreshAfterSession(container, clientId);
  container.read(_onceCountedProvider).readAgain(() => refreshCoachLists(container.invalidate));
}

final _onceCountedProvider = Provider<_OnceCounted>((ref) {
  final later = _OnceCounted();
  ref.onDispose(later.stop);
  return later;
});

class _OnceCounted {
  static const _after = Duration(seconds: 4);
  Timer? _timer;

  void readAgain(void Function() read) {
    stop();
    _timer = Timer(_after, read);
  }

  void stop() => _timer?.cancel();
}
