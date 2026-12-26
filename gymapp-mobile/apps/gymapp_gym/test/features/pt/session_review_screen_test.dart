import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_gym/core/providers.dart';
import 'package:gymapp_gym/features/members/presentation/providers/members_provider.dart';
import 'package:gymapp_gym/features/pt/presentation/providers/pt_providers.dart';
import 'package:gymapp_gym/features/pt/presentation/screens/session_review_screen.dart';
import 'package:gymapp_gym/features/trainers/presentation/providers/trainers_provider.dart';

import '../../helpers/desk_fixtures.dart';
import '../../helpers/phone.dart';
import '../../integration/helpers/test_api_client.dart';

const _happenedRoute = '/api/v1/scheduling/sessions/session-1/dispute/reject';

/// The review list on a small phone with large text, in Arabic, against a fake server.
class _ReviewDesk {
  final TestApiClient server = buildTestApiClient();
  int listLoads = 0;

  Future<void> open(WidgetTester tester) => pumpOnPhone(tester, const SessionReviewScreen(), overrides: [
        apiClientProvider.overrideWithValue(server.apiClient),
        disputedSessionsProvider.overrideWith((ref) async {
          listLoads++;
          return [disputedSession()];
        }),
        memberDetailProvider.overrideWith((ref, id) async => shortMember),
        trainersProvider.overrideWith((ref) async => const [longCoach]),
      ]);

  /// Taps [action] on the card and confirms the short question.
  Future<void> decide(WidgetTester tester, String action) async {
    await tester.tap(find.text(action));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تأكيد'));
    await tester.pumpAndSettle();
  }
}

/// The desk could only reverse a disputed session; when the session really happened it had
/// no answer to give and the session stayed on the review list.
void main() {
  testWidgets('"Session happened" asks first, calls the dispute/reject route and reloads the list', (tester) async {
    final desk = _ReviewDesk();
    desk.server.adapter.onPost(_happenedRoute, respond: (_) => desk.server.adapter.rawResponse(204, null));
    await desk.open(tester);

    await tester.tap(find.text('الحصة حصلت'));
    await tester.pumpAndSettle();
    expect(find.text('الحصة حصلت فعلاً؟'), findsOneWidget);
    expect(desk.server.adapter.recorded, isEmpty, reason: 'nothing is sent before the desk confirms');

    await tester.tap(find.text('تأكيد'));
    await tester.pumpAndSettle();

    expect(desk.server.onlyRequest.method, 'POST');
    expect(desk.server.onlyRequest.path, _happenedRoute);
    expect(find.text('تمام، الحصة فضلت محسوبة'), findsOneWidget);
    expect(desk.listLoads, 2, reason: 'the review list is read again after the decision');
  });

  final failures = <String, (int, String)>{
    'an older server without the route (404) gets "not available yet"': (404, 'الاختيار ده لسه مش متاح. جرّب تاني بعد شوية.'),
    'a server problem (500) gets a plain line, never the raw error': (500, 'حصلت مشكلة في السيرفر. جرّب تاني بعد شوية.'),
  };
  for (final failure in failures.entries) {
    testWidgets('"Session happened": ${failure.key}', (tester) async {
      final (status, shown) = failure.value;
      final desk = _ReviewDesk();
      desk.server.adapter.onPost(_happenedRoute, respond: (_) => desk.server.adapter.error(status, message: 'NullReferenceException at Handler'));
      await desk.open(tester);

      await desk.decide(tester, 'الحصة حصلت');

      expect(find.text(shown), findsOneWidget);
      expect(find.textContaining('NullReferenceException'), findsNothing);
      expect(desk.listLoads, 1);
    });
  }

  testWidgets('"Reverse" still calls the reverse route', (tester) async {
    final desk = _ReviewDesk();
    const reverseRoute = '/api/v1/scheduling/sessions/session-1/reverse';
    desk.server.adapter.onPost(reverseRoute, respond: (_) => desk.server.adapter.noContent());
    await desk.open(tester);

    await desk.decide(tester, 'إلغاء الاحتساب');

    expect(desk.server.onlyRequest.path, reverseRoute);
    expect(find.text('تمت إعادة الحصة للباقة'), findsOneWidget);
  });
}
