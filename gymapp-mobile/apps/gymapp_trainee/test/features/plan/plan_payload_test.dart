import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_trainee/features/plan/data/plan_providers.dart';

import 'plan_fixtures.dart';

/// "No plan yet" was read as a plan: the member saw a load error with a retry that could never
/// work, and the empty answer was saved on the phone as if it were a plan.
void main() {
  final noPlan = <String, dynamic>{
    'nothing at all': null,
    'the whole answer around an empty plan, as an older build saved it': {'data': null, 'errors': null, 'meta': null},
    'a plan field with nothing in it': {'plan': null},
  };
  for (final MapEntry(key: what, value: answer) in noPlan.entries) {
    test('$what is "no plan yet"', () => expect(planPayload(answer), isNull));
  }

  test('a real plan is still a plan', () {
    expect(planPayload(myPlanJson())?['plan'], isNotNull);
  });
}
