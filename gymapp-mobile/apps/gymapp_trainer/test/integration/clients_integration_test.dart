import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/providers.dart';
import 'package:gymapp_trainer/features/clients/presentation/providers/client_providers.dart';
import 'package:gymapp_trainer/features/clients/presentation/screens/client_notes_screen.dart';
import 'package:gymapp_trainer/features/clients/presentation/screens/onboarding_form_screen.dart';

import '../phone/phone_harness.dart';
import 'helpers/coach_page.dart';
import 'helpers/recorded_request.dart';
import 'helpers/sample_payloads.dart';
import 'helpers/signed_in_coach.dart';
import 'helpers/test_api_client.dart';

/// The coach's clients list, private notes and intake form against the server's answers. (These
/// tests used to send the requests themselves, so the screens could break without a failure.)
late TestApiClient t;

/// A PT gym that also keeps member records (notes, intake form).
class _RecordsFlags extends PtFlags {
  @override
  FeatureFlags get current => FeatureFlags(
        values: {...super.current.values, FeatureFlagKeys.gymMemberRecords: true},
        preset: 'test',
        origin: FeatureFlagsOrigin.server,
      );
}

final _notes = ApiEndpoints.gymMemberNotes(kGym, kClientMember);
final _intake = ApiEndpoints.gymMemberOnboarding(kGym, kClientMember);

Future<void> _open(WidgetTester tester, Widget page) async {
  final overrides = [featureFlagServiceProvider.overrideWithValue(_RecordsFlags())];
  final container = (await tester.runAsync(() => signedInCoach(t, overrides: overrides)))!;
  addTearDown(container.dispose);
  await pumpCoachPage(tester, container, page, locale: 'ar');
}

Iterable<RecordedRequest> _posted(String path) => t.adapter.recorded.where((r) => r.method == 'POST' && r.path == path);

void main() {
  setUp(() {
    t = buildTestApiClient();
    t.adapter.onGet(ApiEndpoints.gymMemberById(kGym, kClientMember), respond: (_) => t.adapter.ok(Samples.clientUser()));
  });
  _rosterTests();
  _notesTests();
  _intakeTests();
}

void _rosterTests() {
  test("the clients list asks for this coach's clients only, and knows them by their member id", () async {
    final member = {...Samples.clientUser(), 'memberId': 'client-9', 'phoneNumber': '+201001234567'}..remove('id');
    t.adapter.onGet(ApiEndpoints.gymMembers(kGym), respond: (_) => t.adapter.ok({'items': [member], 'totalCount': 1}));
    final container = await signedInCoach(t);
    addTearDown(container.dispose);
    container.listen(clientRosterProvider, (_, __) {});

    final clients = await container.read(clientRosterProvider.future);

    final asked = t.requestWhere(method: 'GET', path: '/api/v1/gyms/$kGymId/members');
    expect(asked.q('trainerId'), kTrainerId, reason: 'without it the server answers with the whole gym');
    expect((clients.single.user.id, clients.single.user.phone), ('client-9', '+201001234567'));
    expect(clients.single.goalTags, ['WeightLoss', 'Toning']);
    expect(container.read(clientNameByIdProvider), {'client-9': 'Mona Ali'});
  });
}

void _notesTests() {
  testWidgets('a note the coach writes is sent as typed, and the field is empty for the next one', (tester) async {
    final saved = [Samples.clientNote()];
    t.adapter.onGet(_notes, respond: (_) => t.adapter.ok(saved));
    t.adapter.onPost(_notes, respond: (r) {
      saved.add({...Samples.clientNote(), 'id': 'note-2', 'content': r.bodyAsMap!['content']});
      return t.adapter.noContent();
    });
    await _open(tester, const ClientNotesScreen(clientId: kClientId));
    expect(find.text('Client has right-shoulder tightness'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '  الكتف أحسن النهارده ');
    await tapAndSettle(tester, find.byIcon(Icons.send));

    expect(_posted(_notes).single.bodyAsMap, {'content': 'الكتف أحسن النهارده'});
    expect(find.text('الكتف أحسن النهارده'), findsOneWidget, reason: 'the list is read again');
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, isEmpty);
  });

  testWidgets('a note that could not be saved stays in the field, and an empty one is not sent', (tester) async {
    t.adapter.onPost(_notes, respond: (_) => t.adapter.error(500));
    await _open(tester, const ClientNotesScreen(clientId: kClientId));

    await tapAndSettle(tester, find.byIcon(Icons.send));
    expect(_posted(_notes), isEmpty);

    await tester.enterText(find.byType(TextField), 'الكتف بيوجعها');
    await tapAndSettle(tester, find.byIcon(Icons.send));
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, 'الكتف بيوجعها');
  });
}

void _intakeTests() {
  const stored = {
    'memberId': kClientId,
    'medicalHistory': 'ضغط',
    'fitnessGoals': 'ينزل ٥ كيلو',
    'injuries': 'ركبة قديمة',
    'medications': null,
    'fitnessLevel': 'Intermediate',
  };

  testWidgets('the intake form opens on the saved answers and saving it again keeps them', (tester) async {
    t.adapter.onGet(_intake, respond: (_) => t.adapter.ok(stored));
    t.adapter.onPost(_intake, respond: (_) => t.adapter.noContent());
    await _open(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const OnboardingFormScreen(clientId: kClientId)),
          ),
          child: const Text('open'),
        ),
      ),
    );
    await tapAndSettle(tester, find.text('open'));

    await fillFields(tester, {'الادوية': 'كونكور'});
    await tapAndSettle(tester, find.text('حفظ النموذج'));

    expect(_posted(_intake).single.bodyAsMap, {
      'medicalHistory': 'ضغط',
      'fitnessGoals': 'ينزل ٥ كيلو',
      'injuries': 'ركبة قديمة',
      'medications': 'كونكور',
      'fitnessLevel': 'intermediate',
    });
  });

  testWidgets('an intake form that could not load cannot be saved over the stored answers', (tester) async {
    t.adapter.onGet(_intake, respond: (_) => t.adapter.error(500));
    await _open(tester, const OnboardingFormScreen(clientId: kClientId));

    expect(find.byType(AppErrorWidget), findsOneWidget);
    expect(find.text('حفظ'), findsNothing);
    expect(find.text('حفظ النموذج'), findsNothing);
  });

  testWidgets('a client with no intake form yet gets an empty one', (tester) async {
    t.adapter.onGet(_intake, respond: (_) => t.adapter.ok(null));
    await _open(tester, const OnboardingFormScreen(clientId: kClientId));

    expect(find.text('حفظ'), findsOneWidget);
    expect([for (final f in tester.widgetList<TextField>(find.byType(TextField))) f.controller!.text], everyElement(isEmpty));
  });
}
