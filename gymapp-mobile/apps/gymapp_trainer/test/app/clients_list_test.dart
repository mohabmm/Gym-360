import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/router.dart';

import '../integration/helpers/coach_app.dart';
import '../integration/helpers/coach_page.dart';
import '../integration/helpers/sample_payloads.dart';
import '../integration/helpers/test_api_client.dart';

/// A client whose sessions are used up left the coach's list, and searching the name said "no
/// clients": just when the coach has to talk about renewing.
late TestApiClient t;

Map<String, Object?> _package(String id, String memberId, String name, {int left = 0, bool isTrial = false}) => {
      ...Samples.sessionPackage(),
      'id': id,
      'memberId': memberId,
      'memberName': name,
      'isTrial': isTrial,
      'remainingSessions': left,
      'status': left == 0 ? 'Exhausted' : 'Active',
    };

void main() {
  setUp(() async {
    t = buildTestApiClient();
    t.adapter.onGet(ApiEndpoints.myClientPackages, respond: (_) => t.adapter.ok([
          _package('p1', kClientId, 'Mona Ali', left: 4),
          _package('p2', 'client-2', 'هشام سعيد'),
          _package('p3', 'client-2', 'هشام سعيد', isTrial: true),
          _package('p4', 'client-3', 'سارة فؤاد', isTrial: true),
        ]));
    await openPhoneStores();
  });

  testWidgets('clients with a finished package stay in the list, under their own title', (tester) async {
    final app = await openCoachApp(tester, t);
    await app.go(AppRoutes.clients);

    double top(Finder what) => tester.getTopLeft(what).dy;
    final title = find.byKey(const ValueKey('finished-clients'));
    expect(top(find.text('Mona Ali')), lessThan(top(title)));
    expect(find.text('هشام سعيد'), findsOneWidget, reason: 'once, however many packages he finished');
    expect(top(find.text('سارة فؤاد')), greaterThan(top(title)), reason: 'a finished trial too');
  });

  testWidgets('searching the name finds them and opens their page', (tester) async {
    final app = await openCoachApp(tester, t);
    await app.go(AppRoutes.clients);
    await tester.enterText(find.byType(TextField).last, 'هشام');
    await tester.pumpAndSettle();

    expect(find.text('Mona Ali'), findsNothing);
    expect(find.text('No clients found'), findsNothing);
    await tapAndSettle(tester, find.text('هشام سعيد'));
    expect(app.at, '/clients/client-2');
  });
}
