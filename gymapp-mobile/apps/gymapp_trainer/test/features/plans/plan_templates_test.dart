import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/features/plans/presentation/plan_templates_screen.dart';

import '../../integration/helpers/coach_page.dart';
import '../../integration/helpers/recorded_request.dart';
import '../../integration/helpers/test_api_client.dart';
import 'plan_page_harness.dart';

/// The coach's template library: the gym's templates can only be copied, their own are edited.
late TestApiClient t;

Map<String, dynamic> _summary(String id, String name, {required bool own}) => {
      'id': id,
      'scope': own ? 'Coach' : 'Gym',
      'name': name,
      'goal': 'GeneralFitness',
      'durationWeeks': 1,
      'daysPerWeek': 2,
      'isSample': false,
      'canEdit': own,
    };

final _mine = {'summary': _summary('mine', 'My split', own: true), 'document': planBodyJson()};
const _programSummary = {'key': 'ppl', 'name': 'Push pull legs', 'category': 'Classic', 'level': 'Beginner', 'goal': 'MuscleGain', 'durationWeeks': 1, 'daysPerWeek': 2};

Future<void> _open(WidgetTester tester) => pumpPlanPage(tester, t, const PlanTemplatesScreen());

Iterable<RecordedRequest> _sent(String method) => t.adapter.recorded.where((r) => r.method == method);

void main() {
  setUp(() {
    t = buildTestApiClient();
    t.adapter.onGet(ApiEndpoints.planTemplates,
        respond: (_) => t.adapter.ok([_summary('gym', 'Gym beginners', own: false), _summary('mine', 'My split', own: true)]));
    t.adapter.onGet(ApiEndpoints.planPrograms, respond: (_) => t.adapter.ok([_programSummary]));
  });

  testWidgets("a gym template is never edited: the coach is offered a copy of their own", (tester) async {
    t.adapter.onPost(ApiEndpoints.duplicatePlanTemplate('gym'), respond: (_) => t.adapter.ok(_mine));
    await _open(tester);

    await tapAndSettle(tester, find.text('Gym beginners'));
    await tapAndSettle(tester, find.text('Cancel'));
    expect(_sent('POST'), isEmpty);

    await tapAndSettle(tester, find.text('Gym beginners'));
    await tapAndSettle(tester, find.text('Make my copy'));
    final copy = _sent('POST').single;
    expect(copy.path, ApiEndpoints.duplicatePlanTemplate('gym'));
    expect(copy.bodyAsMap, {'asGymTemplate': false, 'name': 'Gym beginners (my copy)'});
  });

  testWidgets("the coach's own template opens to edit and is saved over itself", (tester) async {
    t.adapter.onGet(ApiEndpoints.planTemplateById('mine'), respond: (_) => t.adapter.ok(_mine));
    t.adapter.onPut(ApiEndpoints.planTemplateById('mine'), respond: (_) => t.adapter.ok(_mine));
    await _open(tester);

    await tapAndSettle(tester, find.text('My split'));
    await tapAndSettle(tester, find.text('Save template'));

    expect([for (final d in sentDays(t, 'PUT')) d.key], ['push', 'legs']);
    expect(_sent('POST'), isEmpty);
  });

  testWidgets('a ready program is saved as a new template, never for a client', (tester) async {
    t.adapter.onGet(ApiEndpoints.planProgramByKey('ppl'),
        respond: (_) => t.adapter.ok({'summary': _programSummary, 'document': planBodyJson()}));
    t.adapter.onPost(ApiEndpoints.planTemplates, respond: (_) => t.adapter.ok(_mine));
    await _open(tester);

    await tapAndSettle(tester, find.text('Push pull legs'));
    await tapAndSettle(tester, find.text('Save template'));

    expect(_sent('POST').single.path, ApiEndpoints.planTemplates);
    expect(sentDays(t, 'POST'), hasLength(2));
  });

  for (final (what, name, path) in [
    ('a template', 'My split', ApiEndpoints.planTemplateById('mine')),
    ('a ready program', 'Push pull legs', ApiEndpoints.planProgramByKey('ppl')),
  ]) {
    testWidgets('$what that cannot be opened says so instead of doing nothing', (tester) async {
      t.adapter.onGet(path, respond: (_) => t.adapter.error(500));
      await _open(tester);

      await tapAndSettle(tester, find.text(name));

      expect(find.text('Could not open the plan. Try again.'), findsOneWidget);
    });
  }

  testWidgets('a copy that could not be made says so', (tester) async {
    await _open(tester);

    await tapAndSettle(tester, find.text('Gym beginners'));
    await tapAndSettle(tester, find.text('Make my copy'));

    expect(find.byType(SnackBar), findsOneWidget);
  });
}
