import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/features/clients/presentation/providers/client_providers.dart';
import 'package:gymapp_trainer/features/scheduling/presentation/providers/scheduling_providers.dart';
import 'package:gymapp_trainer/features/scheduling/presentation/screens/recurring_session_screen.dart';

import '../../integration/helpers/signed_in_coach.dart';
import '../../integration/helpers/test_api_client.dart';

/// Booking weekly sessions: two quick taps booked them twice, and the schedule and Home kept
/// the old list until they were pulled down.
void main() {
  late TestApiClient t;
  late ProviderContainer container;
  var scheduleLoads = 0;

  const mona = ClientSummary(
      user: UserModel(id: kClientId, email: 'mona@example.com', firstName: 'Mona', lastName: 'Ali', role: 'Member'));

  Future<void> openWithClientPicked(WidgetTester tester, {String locale = 'en'}) async {
    t = buildTestApiClient();
    t.adapter.onPost(ApiEndpoints.recurringSessions, respond: (_) => t.adapter.ok(null));
    scheduleLoads = 0;
    container = (await tester.runAsync(() => signedInCoach(t, overrides: [
          clientRosterProvider.overrideWith((ref) async => const [mona]),
          upcomingSessionsProvider.overrideWith((ref) async {
            scheduleLoads++;
            return const <SessionModel>[];
          }),
        ])))!;
    addTearDown(container.dispose);
    // The schedule behind this screen keeps its list loaded.
    container.listen(upcomingSessionsProvider, (_, __) {});
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: Locale(locale),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const RecurringSessionScreen())),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mona Ali').last);
    await tester.pumpAndSettle();
  }

  Iterable<Object> bookings() => t.adapter.recorded.where((r) => r.path == ApiEndpoints.recurringSessions);

  testWidgets('two quick taps book the sessions once', (tester) async {
    await openWithClientPicked(tester);

    // Both taps land before the button is redrawn as busy.
    final book = tester.widget<AppButton>(find.byType(AppButton)).onPressed!;
    book();
    book();
    await tester.pumpAndSettle();

    expect(bookings(), hasLength(1));
  });

  testWidgets('booking reloads the schedule and says how many sessions were booked', (tester) async {
    await openWithClientPicked(tester, locale: 'ar');
    expect(scheduleLoads, 1);

    await tester.ensureVisible(find.byType(AppButton));
    await tester.tap(find.byType(AppButton));
    await tester.pumpAndSettle();

    expect(bookings(), hasLength(1));
    expect(scheduleLoads, 2, reason: 'the schedule and Home show the new sessions without a pull down');
    expect(find.text('تم حجز 4 حصص'), findsOneWidget);
    expect(find.text('open'), findsOneWidget, reason: 'back on the schedule');
  });
}
