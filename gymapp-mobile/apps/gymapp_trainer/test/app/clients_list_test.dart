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

/// A client's package; with no session left it is finished.
Map<String, Object?> _package(String id, Map<String, Object> about) => {
      ...Samples.sessionPackage(),
      'id': id,
      'isTrial': false,
      'remainingSessions': 0,
      'status': about.containsKey('remainingSessions') ? 'Active' : 'Exhausted',
      ...about,
    };

const _hisham = {'memberId': 'client-2', 'memberName': 'هشام سعيد'};
const _sara = {'memberId': 'client-3', 'memberName': 'سارة فؤاد'};

void main() {
  setUp(() async {
    t = buildTestApiClient();
    t.adapter.onGet(ApiEndpoints.myClientPackages, respond: (_) => t.adapter.ok([
          _package('p1', {'memberId': kClientId, 'memberName': 'Mona Ali', 'remainingSessions': 4}),
          _package('p2', _hisham),
          _package('p3', {..._hisham, 'isTrial': true}),
          _package('p4', {..._sara, 'isTrial': true}),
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
