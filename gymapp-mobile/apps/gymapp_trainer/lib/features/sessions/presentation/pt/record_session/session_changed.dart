import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/coach_lists.dart';
import '../../../../clients/presentation/providers/client_providers.dart';
import '../../../../plans/data/plan_api.dart';
import '../../../../plans/data/session_plan_days.dart';
import '../exercises/exercise_progress_providers.dart';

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
