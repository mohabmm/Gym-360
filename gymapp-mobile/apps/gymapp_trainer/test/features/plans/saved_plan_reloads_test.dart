import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/providers.dart';
import 'package:gymapp_trainer/features/plans/data/coach_overview.dart';
import 'package:gymapp_trainer/features/plans/data/plan_api.dart';
import 'package:gymapp_trainer/features/plans/data/plan_draft.dart';
import 'package:gymapp_trainer/features/plans/data/session_plan_days.dart';

import '../../integration/helpers/sample_payloads.dart';
import '../../integration/helpers/test_api_client.dart';

/// The two ways a coach saves a client's plan.
final _saves = <String, Future<void> Function(PlanApi)>{
  'giving a plan': (api) => api.assign(clientId: kClientId, draft: PlanDraft.blank(), startDate: DateTime(2026, 12)),
  'changing a plan': (api) => api.update(plan: TrainingPlanModel.fromJson(Samples.trainingPlan()).summary, draft: PlanDraft.blank()),
};

/// After a plan was saved, the client's plan tab, the plan days offered when a session is recorded
/// and Home's "no plan yet" and "went quiet" cards still showed the plan from before.
void main() {
  for (final MapEntry(key: name, value: save) in _saves.entries) {
    test('$name reloads that client\'s plan, their session days and Home\'s plan cards', () async {
      final loads = <String>[];
      final t = buildTestApiClient();
      t.adapter
        ..onPost(ApiEndpoints.trainingPlans, respond: (_) => t.adapter.ok(Samples.trainingPlan()))
        ..onPut(ApiEndpoints.trainingPlanById('plan-1'), respond: (_) => t.adapter.ok(Samples.trainingPlan()));
      final container = ProviderContainer(overrides: [
        apiClientProvider.overrideWithValue(t.apiClient),
        traineePlansProvider.overrideWith((ref, client) async {
          loads.add('plan of $client');
          return const TraineePlansModel();
        }),
        sessionPlanDaysProvider.overrideWith((ref, client) async {
          loads.add('days of $client');
          return null;
        }),
        coachPlanOverviewProvider.overrideWith((ref) async {
          loads.add('Home');
          return const CoachPlanOverview();
        }),
      ]);
      addTearDown(container.dispose);
      for (final open in <ProviderListenable<Object?>>[
        traineePlansProvider(kClientId),
        sessionPlanDaysProvider(kClientId),
        coachPlanOverviewProvider,
      ]) {
        container.listen(open, (_, __) {});
      }
      await container.pump();
      loads.clear();

      await save(container.read(planApiProvider));
      await container.pump();

      expect(loads, unorderedEquals(['plan of $kClientId', 'days of $kClientId', 'Home']));
    });
  }
}
