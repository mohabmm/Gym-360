import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/features/plans/presentation/client_plan_tab.dart';

import '../../integration/helpers/coach_page.dart';
import '../../integration/helpers/test_api_client.dart';
import 'plan_page_harness.dart';

/// The Plan tab on a client's page: this client's own plan and activity, and the plan lengths the
/// gym lets the coach give.
late TestApiClient t;

Map<String, dynamic> _summary(String id, String name, {String limit = 'None', String? endsOn}) => {
      'id': id,
      'traineeId': kClientId,
      'trainerId': kTrainerId,
      'name': name,
      'goal': 'GeneralFitness',
      'durationWeeks': 1,
      'daysPerWeek': 2,
      'workoutCount': 2,
      'startDate': '2026-12-01',
      'status': 'Active',
      'version': 1,
      'updatedAt': '2026-12-01T08:00:00Z',
      'limit': limit,
      'endsOn': endsOn,
    };

void _serverHas({Map<String, dynamic>? active, List<Object> history = const [], List<String> lengths = const []}) => t.adapter
  ..onGet(ApiEndpoints.traineePlans(kClientId), respond: (_) => t.adapter.ok({
        'active': active == null ? null : {'summary': active, 'document': planBodyJson()},
        'history': history,
      }))
  ..onGet(ApiEndpoints.traineePlanAccess(kClientId), respond: (_) => t.adapter.ok({'limit': 'None', 'allowedLengths': lengths}));

Future<void> _open(WidgetTester tester) =>
    pumpPlanPage(tester, t, const Scaffold(body: ClientPlanTab(clientId: kClientId, isArabic: false)));

void main() {
  setUp(() {
    t = buildTestApiClient();
    t.adapter
      ..onGet(ApiEndpoints.planTemplates, respond: (_) => t.adapter.ok(const <Object>[]))
      ..onGet(ApiEndpoints.planPrograms, respond: (_) => t.adapter.ok([
            {'key': 'ppl', 'name': 'Push pull legs', 'category': 'Classic', 'level': 'Beginner', 'goal': 'MuscleGain', 'durationWeeks': 1, 'daysPerWeek': 4},
          ]))
      ..onGet(ApiEndpoints.planProgramByKey('ppl'), respond: (_) => t.adapter.ok({
            'summary': {'key': 'ppl', 'name': 'Push pull legs'},
            'document': {
              'schemaVersion': 1,
              'weeks': [
                {
                  'week': 1,
                  'days': [
                    for (final d in ['A', 'B', 'C', 'D']) {'key': d, 'title': d, 'exercises': [exerciseJson('$d-1', 'Squat')]},
                  ],
                },
              ],
            },
          }))
      ..onPost(ApiEndpoints.trainingPlans,
          respond: (_) => t.adapter.ok({'summary': _summary('plan-2', 'Push pull legs'), 'document': planBodyJson()}));
  });
  _shownTests();
  _lengthTests();
}

void _shownTests() {
  testWidgets("the activity line is this client's, not the first client's in the list", (tester) async {
    _serverHas(active: _summary('plan-1', 'Push & legs'));
    t.adapter.onGet(ApiEndpoints.coachPlanOverview, respond: (_) => t.adapter.ok({
          'clients': [
            {'traineeId': 'omar', 'planId': 'x', 'thisWeek': 3, 'weekTarget': 3, 'doneCount': 9, 'total': 9, 'daysSince': 0, 'lastWorkoutOn': '2026-12-27'},
            {'traineeId': kClientId, 'planId': 'plan-1', 'thisWeek': 1, 'weekTarget': 2, 'doneCount': 1, 'total': 2, 'daysSince': 2, 'lastWorkoutOn': '2026-12-25'},
          ],
        }));
    await _open(tester);

    expect(find.text('This week 1/2 · 1/2 done · Last workout 2 days ago'), findsOneWidget);
    expect(find.text('Bench press، Dips'), findsOneWidget, reason: 'what is in the push day');
  });

  testWidgets('a plan that is still running says its last day; earlier plans are listed under it', (tester) async {
    _serverHas(active: _summary('plan-1', 'Push & legs', limit: 'WeekPlan', endsOn: '2099-12-08'), history: [_summary('old', 'First steps')]);
    await _open(tester);

    final status = find.descendant(of: find.byKey(const ValueKey('limit-status')), matching: find.byType(Text));
    expect(tester.widget<Text>(status).data, contains('last day'));
    expect(find.text('Previous plans'), findsOneWidget);
    expect(find.text('First steps'), findsOneWidget);
  });

  testWidgets("a client's plan saved as a template keeps its name, and a failure is said", (tester) async {
    _serverHas(active: _summary('plan-1', 'Push & legs'));
    await _open(tester);
    expect(find.text('Previous plans'), findsNothing);

    await tapAndSettle(tester, find.text('Save as template'));

    final sent = t.requestWhere(method: 'POST');
    expect((sent.path, sent.bodyAsMap!['name']), (ApiEndpoints.savePlanAsTemplate('plan-1'), 'Push & legs'));
    expect(find.text("Couldn't save. Try again."), findsOneWidget, reason: 'this server has no such page');
  });
}

void _lengthTests() {
  for (final (length, days) in const [('3 days', 3), ('1 week', 4)]) {
    testWidgets('a "$length" plan is sent as that length, with $days days of the program', (tester) async {
      _serverHas(lengths: ['ThreeDays', 'OneWeek']);
      await _open(tester);

      await tapAndSettle(tester, find.text('Give a plan'));
      await tapAndSettle(tester, find.widgetWithText(ChoiceChip, length));
      await tapAndSettle(tester, find.text('Push pull legs'));
      await tapAndSettle(tester, find.textContaining('Give plan ·'));

      expect(t.requestWhere(method: 'POST').bodyAsMap!['length'], length == '3 days' ? 'ThreeDays' : 'OneWeek');
      expect(sentDays(t, 'POST'), hasLength(days));
    });
  }

  testWidgets('a gym with one plan length does not ask which', (tester) async {
    _serverHas(lengths: ['OneWeek']);
    await _open(tester);

    await tapAndSettle(tester, find.text('Give a plan'));

    expect(find.text('Plan length'), findsNothing);
    expect(find.text('Push pull legs'), findsOneWidget);
  });

  testWidgets('plans that cannot load say so with a retry (it used to say the plan could not be saved)', (tester) async {
    final broken = buildTestApiClient();
    broken.adapter
      ..onGet(ApiEndpoints.traineePlans(kClientId), respond: (_) => broken.adapter.ok({'active': null, 'history': <Object>[]}))
      ..onGet(ApiEndpoints.planTemplates, respond: (_) => broken.adapter.error(500));
    t = broken;
    await _open(tester);

    await tapAndSettle(tester, find.text('Give a plan'));

    expect(find.text("Couldn't save. Try again."), findsNothing);
    expect(find.text("Couldn't load the plans"), findsNWidgets(2), reason: 'the ready programs and the templates');
    expect(find.text('Start blank'), findsOneWidget, reason: 'the coach can still write one from scratch');
  });
}
