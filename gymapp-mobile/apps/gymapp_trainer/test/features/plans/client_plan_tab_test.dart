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

/// What the gym's library holds.
late List<Map<String, dynamic>> _programs;
late List<Map<String, dynamic>> _templates;

const _ppl = {'key': 'ppl', 'name': 'Push pull legs', 'category': 'Classic', 'level': 'Beginner', 'goal': 'MuscleGain', 'durationWeeks': 1, 'daysPerWeek': 4};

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

Map<String, dynamic> _program({required int weeks}) => {
      'key': 'month', 'name': 'A month', 'category': 'Classic', 'level': 'Beginner', 'goal': 'MuscleGain', //
      'durationWeeks': weeks, 'daysPerWeek': 1,
    };

Map<String, dynamic> _monthProgram() => {
      'summary': _program(weeks: 4),
      'document': {
        'schemaVersion': 1,
        'weeks': [
          for (var week = 1; week <= 4; week++)
            {
              'week': week,
              'days': [
                {'key': 'w$week', 'title': 'A', 'exercises': [exerciseJson('w$week-1', 'Squat')]},
              ],
            },
        ],
      },
    };

Map<String, dynamic> _template(String id, String name, {bool ofGym = false}) => {
      'id': id, 'name': name, 'goal': 'GeneralFitness', 'durationWeeks': 1, 'daysPerWeek': 3, //
      'scope': ofGym ? 'Gym' : 'Trainer', 'canEdit': !ofGym,
    };

Future<void> _open(WidgetTester tester) =>
    pumpPlanPage(tester, t, const Scaffold(body: ClientPlanTab(clientId: kClientId, isArabic: false)));

void main() {
  setUp(() {
    t = buildTestApiClient();
    _programs = [_ppl];
    _templates = [];
    t.adapter
      ..onGet(ApiEndpoints.planTemplates, respond: (_) => t.adapter.ok(_templates))
      ..onGet(ApiEndpoints.planPrograms, respond: (_) => t.adapter.ok(_programs))
      ..onGet(ApiEndpoints.planProgramByKey('month'), respond: (_) => t.adapter.ok(_monthProgram()))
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

  testWidgets('a plan given to the wrong client can be stopped, after a question', (tester) async {
    Map<String, dynamic>? active = _summary('plan-1', 'Push & legs');
    t.adapter
      ..onGet(ApiEndpoints.traineePlans(kClientId), respond: (_) => t.adapter.ok({
            'active': active == null ? null : {'summary': active, 'document': planBodyJson()},
            'history': [if (active == null) _summary('plan-1', 'Push & legs')],
          }))
      ..onDelete(ApiEndpoints.trainingPlanById('plan-1'), respond: (_) {
        active = null;
        return t.adapter.ok('plan-1');
      });
    _serverHas();
    await _open(tester);

    await tester.ensureVisible(find.byKey(const ValueKey('client-plan-stop')));
    await tester.tap(find.byKey(const ValueKey('client-plan-stop')));
    await tester.pumpAndSettle();
    expect(active, isNotNull, reason: 'it asks first');
    await tester.tap(find.byKey(const ValueKey('stop-plan-yes')));
    await tester.pumpAndSettle();

    expect(find.text('The plan is stopped'), findsOneWidget);
    expect(find.byKey(const ValueKey('client-plan-stop')), findsNothing);
    expect(find.text('Push & legs'), findsOneWidget, reason: 'it moves to the earlier plans');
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
  _fourWeeksTests();
  _templatesTests();

  testWidgets('a gym with one plan length does not ask which', (tester) async {
    _serverHas(lengths: ['OneWeek']);
    await _open(tester);

    await tapAndSettle(tester, find.text('Give a plan'));

    expect(find.text('Plan length'), findsNothing);
    expect(find.text('Push pull legs'), findsOneWidget);
  });
}

void _fourWeeksTests() {
  /// K-1, X-4: «أسبوع» stood chosen at the top, so a program marked «4 أسابيع» ended after 7 days.
  group('a 4-week program, in a gym that gives 4 weeks', () {
    setUp(() {
      _serverHas(lengths: ['OneWeek', 'FourWeeks']);
      _programs = [_program(weeks: 4)];
    });

    testWidgets('is given for 4 weeks without choosing a length', (tester) async {
      await _open(tester);
      await tapAndSettle(tester, find.text('Give a plan'));
      await tapAndSettle(tester, find.text('A month'));
      await tapAndSettle(tester, find.textContaining('Give plan ·'));

      expect(t.requestWhere(method: 'POST').bodyAsMap!['length'], 'FourWeeks');
    });

    testWidgets('is cut to one week only when the coach says so, and its card says it', (tester) async {
      await _open(tester);
      await tapAndSettle(tester, find.text('Give a plan'));
      expect(find.textContaining('Its first week is used'), findsNothing);

      await tapAndSettle(tester, find.widgetWithText(ChoiceChip, '1 week'));
      expect(find.textContaining('Its first week is used'), findsOneWidget);
      await tapAndSettle(tester, find.text('A month'));
      await tapAndSettle(tester, find.textContaining('Give plan ·'));

      expect(t.requestWhere(method: 'POST').bodyAsMap!['length'], 'OneWeek');
    });

    testWidgets('a plan from scratch stays one week', (tester) async {
      await _open(tester);
      await tapAndSettle(tester, find.text('Give a plan'));

      expect(find.textContaining('One-week plan'), findsOneWidget);
    });
  });

  testWidgets('a gym that gives one week only says a 4-week program is cut', (tester) async {
    _serverHas(lengths: ['OneWeek']);
    _programs = [_program(weeks: 4)];
    await _open(tester);
    await tapAndSettle(tester, find.text('Give a plan'));

    expect(find.textContaining('Its first week is used'), findsOneWidget);
  });
}

void _templatesTests() {
  testWidgets("the coach's own templates stand above the ready programs, and can be deleted", (tester) async {
    _templates = [_template('gym-1', 'Gym basics', ofGym: true), _template('mine-1', 'A')];
    _serverHas(lengths: ['OneWeek']);
    t.adapter.onDelete(ApiEndpoints.planTemplateById('mine-1'), respond: (_) {
      _templates.removeLast();
      return t.adapter.ok({'archived': true});
    });
    await _open(tester);
    await tapAndSettle(tester, find.text('Give a plan'));

    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top('A'), lessThan(top('Push pull legs')));
    expect(top('Push pull legs'), lessThan(top('Gym basics')));
    expect(find.byKey(const ValueKey('template-menu-gym-1')), findsNothing, reason: "the manager's to delete");

    await tapAndSettle(tester, find.byKey(const ValueKey('template-menu-mine-1')));
    await tapAndSettle(tester, find.text('Delete'));
    expect(t.sent('DELETE', ApiEndpoints.planTemplateById('mine-1')), isEmpty, reason: 'asked first');
    await tapAndSettle(tester, find.byKey(const ValueKey('delete-template')));

    expect(find.text('A'), findsNothing);
    expect(find.text('Gym basics'), findsOneWidget);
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
