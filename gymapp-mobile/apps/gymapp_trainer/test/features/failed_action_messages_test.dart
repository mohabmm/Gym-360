import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/providers.dart';
import 'package:gymapp_trainer/features/auth/presentation/screens/login_screen.dart';
import 'package:gymapp_trainer/features/auth/presentation/screens/register_screen.dart';
import 'package:gymapp_trainer/features/clients/presentation/providers/client_providers.dart';
import 'package:gymapp_trainer/features/clients/presentation/screens/client_notes_screen.dart';
import 'package:gymapp_trainer/features/nutrition/diet/diet_builder_screen.dart';
import 'package:gymapp_trainer/features/scheduling/presentation/providers/scheduling_providers.dart';
import 'package:gymapp_trainer/features/scheduling/presentation/screens/booking_requests_screen.dart';
import 'package:gymapp_trainer/features/sessions/presentation/screens/live_session_screen.dart';
import 'package:gymapp_trainer/features/sessions/presentation/screens/post_session_log_screen.dart';
import 'package:gymapp_trainer/features/settings/presentation/screens/profile_screen.dart';
import 'package:gymapp_trainer/features/settings/presentation/screens/settings_screen.dart';

import '../integration/helpers/coach_lists_server.dart';
import '../integration/helpers/coach_page.dart';
import '../integration/helpers/signed_in_coach.dart';
import '../integration/helpers/test_api_client.dart';
import '../phone/phone_harness.dart';

const _session = SessionId('session-1');
const _failedAr = 'حصلت مشكلة. جرّب تاني.';

/// What only a developer should read: exception names and the server's English sentences.
final _rawText = find.textContaining(RegExp('Exception|MockHttpAdapter|already registered'));

/// Where the coach is, what they do there, and what they are told when the server refuses.
typedef _Refused = ({Widget page, Future<void> Function(WidgetTester) act, String told});

/// Before anybody is signed in.
final _atTheDoor = <String, _Refused>{
  'signing in': (
    page: const LoginScreen(),
    act: (tester) async {
      await fillFields(tester, {'البريد الإلكتروني': 'coach@test.local', 'كلمة المرور': 'p@ss1234'});
      await tapAndSettle(tester, find.byType(AppButton).first);
    },
    told: 'ما قدرناش نسجّل دخولك. جرّب تاني.',
  ),
  'registering with an email already used': (
    page: const RegisterScreen(),
    act: (tester) async {
      await fillFields(tester, {
        'الاسم الأول': 'Omar',
        'الاسم الأخير': 'Hassan',
        'البريد الإلكتروني': 'coach@test.local',
        'كلمة المرور': 'P@ssw0rd1234',
        'تأكيد كلمة المرور': 'P@ssw0rd1234',
      });
      await tapAndSettle(tester, find.byType(CheckboxListTile).first);
      await tapAndSettle(tester, find.byType(AppButton).first);
    },
    told: 'الإيميل ده متسجّل قبل كده. سجّل دخولك أو استخدم إيميل تاني.',
  ),
};

final _signedIn = <String, _Refused>{
  'accepting a booking request': (
    page: const BookingRequestsScreen(),
    act: (tester) => tapAndSettle(tester, find.text('قبول')),
    told: _failedAr,
  ),
  'completing a live session': (
    page: const LiveSessionScreen(sessionId: 'session-1'),
    act: (tester) async {
      await tapAndSettle(tester, find.byType(AppButton).last);
      await tapAndSettle(tester, find.text('نعم، انهي'));
    },
    told: _failedAr,
  ),
  'closing the session log': (
    page: const PostSessionLogScreen(sessionId: 'session-1'),
    act: (tester) => tapAndSettle(tester, find.text('إغلاق الجلسة')),
    told: _failedAr,
  ),
  'saving a note': (
    page: const ClientNotesScreen(clientId: kClientId),
    act: (tester) async {
      await tester.enterText(find.byType(TextField).first, 'ركبته بتوجعه');
      await tapAndSettle(tester, find.byIcon(Icons.send));
    },
    told: _failedAr,
  ),
  'saving the profile': (
    page: const ProfileScreen(),
    act: (tester) => tapAndSettle(tester, find.text('حفظ')),
    told: _failedAr,
  ),
  "calculating a client's calories": (
    page: const DietBuilderScreen(clientId: kClientId, prefill: DietPrefill(sex: DietSex.male, age: 28, weightKg: 72)),
    act: (tester) async {
      await tester.enterText(find.byKey(const Key('diet-height')), '165');
      await tapAndSettle(tester, find.byKey(const Key('diet-calculate')));
    },
    told: _failedAr,
  ),
  'asking for a copy of the data': (
    page: const SettingsScreen(),
    act: (tester) => tapAndSettle(tester, find.text('تنزيل بياناتي')),
    told: _failedAr,
  ),
};

/// Nobody signed in, and a server that takes no new sign-in.
Future<ProviderContainer> _nobody() async {
  final t = buildTestApiClient(session: TestSession.anonymous);
  await t.storage.clearAll();
  t.adapter
    ..onPost(ApiEndpoints.login, respond: (_) => t.adapter.error(500, message: 'NullReferenceException at LoginHandler'))
    ..onPost(ApiEndpoints.register,
        respond: (_) => t.adapter.error(409, code: 'User.EmailAlreadyExists', message: 'This email is already registered.'));
  return ProviderContainer(overrides: [
    secureStorageProvider.overrideWithValue(t.storage),
    apiClientProvider.overrideWithValue(t.apiClient),
    fcmServiceProvider.overrideWith((ref) => FCMService(ref: ref, storage: t.storage)),
  ]);
}

/// A signed-in coach whose server starts a live session and refuses everything else in English.
Future<ProviderContainer> _coach() {
  final t = buildTestApiClient();
  t.adapter.onPost(ApiEndpoints.sessionStart(_session), respond: (_) => t.adapter.noContent());
  return signedInCoach(t, overrides: [
    featureFlagServiceProvider.overrideWithValue(PtFlags()),
    testModeProvider.overrideWith((ref) => false),
    themeModeProvider.overrideWith((ref) => ThemeMode.light),
    clientNameByIdProvider.overrideWithValue(const {}),
    pendingBookingRequestsProvider.overrideWith((ref) async => [monasSession()]),
    clientDetailProvider(kClientId).overrideWith((ref) async => const ClientDetailData(user: monaUser)),
  ]);
}

void _tellsInPlainArabic(Map<String, _Refused> actions, Future<ProviderContainer> Function() phone) {
  for (final MapEntry(key: name, value: refused) in actions.entries) {
    testWidgets('$name refused: plain Arabic, never the raw text', (tester) async {
      final container = (await tester.runAsync(phone))!;
      addTearDown(container.dispose);
      await pumpCoachPage(tester, container, refused.page, locale: 'ar');

      await refused.act(tester);

      expect(find.text(refused.told), findsOneWidget);
      expect(_rawText, findsNothing);
      // Stops the live session's one-second timer.
      await tester.pumpWidget(const SizedBox());
    });
  }
}

/// A failed action showed the coach `e.toString()` ("ApiException(500): …") or the server's
/// English sentence on an Arabic screen.
void main() {
  _tellsInPlainArabic(_atTheDoor, _nobody);
  _tellsInPlainArabic(_signedIn, _coach);

  // Every page that had the same bug failed in one of these few forms, so none of them may be
  // written anywhere again.
  final rawForms = {
    'in a snack bar': RegExp(r'SnackBar\(\s*content:\s*Text\(\s*(e|error)(\.toString\(\)|\.message| is ApiException)'),
    'picked from the exception': RegExp(r'is ApiException\s*\?\s*\w+\.message\s*:\s*\w+\.toString\(\)'),
    'kept to be shown later': RegExp(r'(_errorMessage|_loadError|msg|detail)\s*=\s*(e|error)\.(toString\(\)|message)'),
    'given to a page that could not load': RegExp(r'message:\s*(e|err|error|_\w*[eE]rror)!?\.(toString\(\)|message\b)'),
    'returned or picked as the text to show': RegExp(r'(return|:)\s*(e|err|error)\.message\s*[;),]'),
  };
  final code = {
    for (final file in Directory('lib').listSync(recursive: true).whereType<File>())
      if (file.path.endsWith('.dart')) file.path: file.readAsStringSync(),
  };
  for (final MapEntry(key: form, value: raw) in rawForms.entries) {
    test('no page shows a failure as the raw exception, $form', () {
      expect(code, isNotEmpty);
      expect([for (final page in code.entries) if (raw.hasMatch(page.value)) page.key], isEmpty,
          reason: 'use failureOf(context, e) or loadFailureText(e) instead');
    });
  }
}
