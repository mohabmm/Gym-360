import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/features/nutrition/presentation/screens/water_tracker_screen.dart';

import '../../helpers/member_screen.dart';

final _today = DateTime.now().toIso8601String().split('T').first;

/// Today's water as the server keeps it (WaterLogResponse), starting from one 250 ml glass.
Future<MemberScreen> _openWater(WidgetTester tester, {bool refuses = false}) async {
  final app = MemberScreen();
  final glasses = [250];
  app.server
    ..onGet(ApiEndpoints.waterLog,
        respond: (_) => app.server.ok({
              'id': 'w1',
              'userId': 'm1',
              'date': _today,
              'totalMl': glasses.fold<int>(0, (sum, ml) => sum + ml),
              'targetMl': 2000,
              'entries': [
                for (final ml in glasses) {'id': '$ml', 'amountMl': ml, 'loggedAt': '${_today}T09:05:00Z'},
              ],
            }))
    ..onPost(ApiEndpoints.waterLog, respond: (request) {
      if (refuses) return app.server.error(500);
      glasses.add(request.bodyAsMap!['amountMl'] as int);
      return app.server.created('w1');
    });
  await app.open(tester, const WaterTrackerScreen());
  return app;
}

void main() {
  testWidgets('a glass is sent for today and the total the server keeps is shown', (tester) async {
    final app = await _openWater(tester);
    expect(find.text('0.25 لتر'), findsOneWidget);
    expect(find.text('من 2 لتر'), findsOneWidget);
    await tapAndSettle(tester, find.text('500 مل'));

    final body = app.sent('POST', ApiEndpoints.waterLog).single as Map<String, dynamic>;
    expect((body['gymId'], body['date'], body['amountMl']), ('g1', _today, 500));
    expect(find.text('0.75 لتر'), findsOneWidget);
    expect(find.text('كوبان اليوم'), findsOneWidget);
  });

  testWidgets('a glass the server did not keep says so and the total does not move', (tester) async {
    await _openWater(tester, refuses: true);
    await tapAndSettle(tester, find.text('500 مل'));

    expect(find.text('تعذر حفظ الإضافة. يرجى المحاولة مرة أخرى.'), findsOneWidget);
    expect(find.text('0.25 لتر'), findsOneWidget);
  });
}
