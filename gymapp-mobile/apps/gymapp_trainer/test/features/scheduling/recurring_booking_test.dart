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

const _mona = ClientSummary(
    user: UserModel(id: kClientId, email: 'mona@example.com', firstName: 'Mona', lastName: 'Ali', role: 'Member'));

/// A page with a button that opens the weekly booking screen, as the schedule does.
Widget _scheduleBehindBooking(String locale) => MaterialApp(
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
    );

/// Booking weekly sessions: two quick taps booked them twice, and the schedule and Home kept
/// the old list until they were pulled down.
void main() {
  late TestApiClient t;
  late ProviderContainer container;
  var scheduleLoads = 0;
  var clientPageLoads = 0;

  Future<void> openWithClientPicked(WidgetTester tester, {String locale = 'en', bool bookingFails = false}) async {
    t = buildTestApiClient();
    t.adapter.onPost(ApiEndpoints.recurringSessions, 
        respond: (_) => bookingFails ? t.adapter.error(500, message: 'NullReferenceException at BookingHandler') : t.adapter.ok(null));
    scheduleLoads = 0;
    clientPageLoads = 0;
    container = (await tester.runAsync(() => signedInCoach(t, overrides: [
          clientRosterProvider.overrideWith((ref) async => const [_mona]),
          upcomingSessionsProvider.overrideWith((ref) async {
            scheduleLoads++;
            return const <SessionModel>[];
          }),
          clientDetailProvider(kClientId).overrideWith((ref) async {
            clientPageLoads++;
            return ClientDetailData(user: _mona.user);
          }),
        ])))!;
    addTearDown(container.dispose);
    // The schedule and the client's page behind this screen keep their data loaded.
    container
      ..listen(upcomingSessionsProvider, (_, __) {})
      ..listen(clientDetailProvider(kClientId), (_, __) {});
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: _scheduleBehindBooking(locale),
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
    expect(clientPageLoads, 2, reason: "the new sessions show on the client's page too");
    expect(scheduleLoads, 2, reason: 'the schedule and Home show the new sessions without a pull down');
    expect(find.text('تم حجز 4 حصص'), findsOneWidget);
    expect(find.text('open'), findsOneWidget, reason: 'back on the schedule');
  });

  testWidgets('a booking that fails says so in plain words, not the raw exception', (tester) async {
    await openWithClientPicked(tester, bookingFails: true);

    await tester.ensureVisible(find.byType(AppButton));
    await tester.tap(find.byType(AppButton));
    await tester.pumpAndSettle();

    expect(find.text('Could not book the sessions. Try again.'), findsOneWidget);
    expect(find.textContaining('Exception'), findsNothing);
  });
}
