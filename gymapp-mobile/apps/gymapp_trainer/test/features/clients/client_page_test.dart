import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/providers.dart';
import 'package:gymapp_trainer/features/clients/presentation/screens/client_detail_screen.dart';
import 'package:gymapp_trainer/features/clients/presentation/screens/client_notes_screen.dart';

import '../../integration/helpers/coach_page.dart';
import '../../integration/helpers/sample_payloads.dart';
import '../../integration/helpers/signed_in_coach.dart';
import '../../integration/helpers/test_api_client.dart';
import '../../phone/phone_harness.dart';

/// The client's page as the coach opens it, with the features the gym has.
class _GymFlags extends PtFlags {
  final Map<String, bool> changed;
  _GymFlags(this.changed);

  @override
  FeatureFlags get current => FeatureFlags(
      values: {...super.current.values, ...changed}, preset: 'test', origin: FeatureFlagsOrigin.server);
}

late TestApiClient t;

Future<void> _open(WidgetTester tester, {Map<String, bool> flags = const {}, Widget? page}) async {
  final overrides = [
    featureFlagServiceProvider.overrideWithValue(_GymFlags(flags)),
    testModeProvider.overrideWith((ref) => false),
  ];
  final container = (await tester.runAsync(() => signedInCoach(t, overrides: overrides)))!;
  addTearDown(container.dispose);
  await pumpCoachPage(tester, container, page ?? const ClientDetailScreen(clientId: kClientId), locale: 'ar');
}

Map<String, dynamic> _session(String id, String at, String status) => {...Samples.session(id: id, status: status), 'scheduledAt': at};

/// The client's measurements: one of [day], or none yet.
void _serverHasCheckIn(DateTime? day) =>
    t.adapter.onGet(ApiEndpoints.clientProgressJourney(kClient), respond: (_) => t.adapter.ok({
          'userId': kClientId,
          'entries': [
            if (day != null) {...Samples.bodyMetric(), 'date': apiDate(day), 'source': 'TrainerMeasured'},
          ],
          'goal': null,
        }));

void main() {
  setUp(() {
    t = buildTestApiClient();
    t.adapter.onGet(ApiEndpoints.gymMemberById(kGym, kClientMember), respond: (_) => t.adapter.ok(Samples.clientUser()));
    t.adapter.onGet(ApiEndpoints.sessionPackages, respond: (_) => t.adapter.ok([Samples.sessionPackage()]));
    t.adapter.onGet(ApiEndpoints.myClientPackages, respond: (_) => t.adapter.ok([Samples.sessionPackage()]));
  });
  _sessionsTests();
  _whatTheGymHasTests();
  _measurementTests();
}

void _sessionsTests() {
  testWidgets('the sessions tab tells what happened to each session, the next ones first', (tester) async {
    t.adapter.onGet(ApiEndpoints.sessions, respond: (_) => t.adapter.ok([
          _session('done', '2026-01-10T18:00:00', 'Completed'),
          _session('late', '2026-01-12T18:00:00', 'LateCancelled'),
          _session('missed', '2026-01-14T18:00:00', 'NoShow'),
          _session('next', '2099-01-10T18:00:00', 'Confirmed'),
        ]));
    await _open(tester);

    await tapAndSettle(tester, find.text('الحصص'));

    double at(String text) => tester.getTopLeft(find.text(text)).dy;
    final order = ['القادمة', 'مجدولة', 'السابقة', 'لم يحضر', 'إلغاء متأخر', 'مكتملة'];
    expect([...order]..sort((a, b) => at(a).compareTo(at(b))), order);
  });

  testWidgets('what the client said after a session stands on that session, with their note word for word', (tester) async {
    t.adapter.onGet(ApiEndpoints.sessions, respond: (_) => t.adapter.ok([
          {..._session('done', '2026-01-10T18:00:00', 'Completed'), 'memberExertion': 7, 'memberNote': 'ركبتي وجعتني'},
          _session('silent', '2026-01-08T18:00:00', 'Completed'),
        ]));
    await _open(tester);
    await tapAndSettle(tester, find.text('الحصص'));

    expect(find.text('الحصة بالنسبة للعميل: صعبة'), findsOneWidget);
    expect(find.text('«ركبتي وجعتني»'), findsOneWidget);
  });

  testWidgets('sessions that cannot load are never shown as "no sessions yet"', (tester) async {
    var online = false;
    t.adapter.onGet(ApiEndpoints.sessions,
        respond: (_) => online ? t.adapter.ok([_session('done', '2026-01-10T18:00:00', 'Completed')]) : t.adapter.error(500));
    await _open(tester);
    await tapAndSettle(tester, find.text('الحصص'));

    expect(find.text('لا توجد حصص بعد'), findsNothing);
    expect(find.byType(AppErrorWidget), findsOneWidget);

    online = true;
    await tapAndSettle(tester, find.descendant(of: find.byType(AppErrorWidget), matching: find.bySubtype<ButtonStyleButton>()));
    expect(find.text('مكتملة'), findsOneWidget);
  });

  testWidgets('a client with no sessions is told so', (tester) async {
    t.adapter.onGet(ApiEndpoints.sessions, respond: (_) => t.adapter.ok(const <Object>[]));
    await _open(tester);
    await tapAndSettle(tester, find.text('الحصص'));

    expect(find.text('لا توجد حصص بعد'), findsOneWidget);
  });

  testWidgets('notes that cannot load are never shown as "no notes"', (tester) async {
    t.adapter.onGet(ApiEndpoints.gymMemberNotes(kGym, kClientMember), respond: (_) => t.adapter.error(500));
    await _open(tester, flags: {FeatureFlagKeys.gymMemberRecords: true}, page: const ClientNotesScreen(clientId: kClientId));

    expect(find.text('لا توجد ملاحظات'), findsNothing);
    expect(find.byType(AppErrorWidget), findsOneWidget);
  });
}

void _whatTheGymHasTests() {
  for (final (tab, flag) in [
    ('الخطة', FeatureFlagKeys.ptTrainingPlan),
    ('الخطة', FeatureFlagKeys.ptPlanAssignment),
    ('التغذية', FeatureFlagKeys.nutrition),
    ('التقدم', FeatureFlagKeys.ptProgressMeasurements),
    ('تقدم التمارين', FeatureFlagKeys.ptExerciseProgress),
    ('الحصص', FeatureFlagKeys.ptDualSessionLogging),
  ]) {
    testWidgets('a gym without $flag has no «$tab» tab', (tester) async {
      const all = {
        FeatureFlagKeys.ptTrainingPlan: true,
        FeatureFlagKeys.ptPlanAssignment: true,
        FeatureFlagKeys.nutrition: true,
        FeatureFlagKeys.ptExerciseProgress: true,
      };
      Finder tabs() => find.widgetWithText(Tab, tab);
      await _open(tester, flags: all);
      expect(tabs(), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await _open(tester, flags: {...all, flag: false});
      expect(tabs(), findsNothing);
    });
  }

  testWidgets('a gym that does not log sessions in the app has no "log session" on the page', (tester) async {
    await _open(tester, flags: {FeatureFlagKeys.ptDualSessionLogging: false});

    expect(find.text('سجّل حصة'), findsNothing);
    expect(find.text('القياسات'), findsOneWidget);
  });
}

void _measurementTests() {
  testWidgets('before the first check-in the coach can measure the client', (tester) async {
    _serverHasCheckIn(null);
    await _open(tester);

    expect(find.text('القياسات'), findsOneWidget);
    expect(find.text('سجّل حصة'), findsOneWidget);
  });

  testWidgets('after the first check-in the member measures, and the coach is told so', (tester) async {
    _serverHasCheckIn(DateTime.now().subtract(const Duration(days: 3)));
    await _open(tester);

    expect(find.text('القياسات'), findsNothing);
    await tapAndSettle(tester, find.text('التقدم'));
    expect(find.byKey(const ValueKey('member-logs-next')), findsOneWidget);
  });
}
