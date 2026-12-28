import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/providers.dart';
import 'package:gymapp_trainee/features/settings/presentation/screens/settings_screen.dart';

import '../../integration/helpers/let_network_answer.dart';
import '../../integration/helpers/mock_http_adapter.dart';
import '../../integration/helpers/test_api_client.dart';
import '../../phone/phone_harness.dart';

/// The signed-in member, noting when the app signs them out.
class _Member extends SignedInMember {
  bool signedOut = false;

  @override
  Future<void> logout() async => signedOut = true;
}

/// The settings screen in Arabic over a mocked server.
class _Settings {
  final api = buildTestApiClient();
  final member = _Member();

  MockHttpAdapter get server => api.adapter;

  List<RecordedRequest> sent(String method) => server.recorded.where((r) => r.method == method).toList();

  /// What the gym has switched on.
  final Set<String> features;

  _Settings({this.features = const {}});

  Future<void> open(WidgetTester tester) => PhoneScene(const SettingsScreen(), overrides: [
        isFeatureEnabledProvider.overrideWith((_, key) => features.contains(key)),
        authProvider.overrideWith(() => member),
        apiClientProvider.overrideWithValue(api.apiClient),
        themeModeProvider.overrideWith((ref) => ThemeMode.light),
      ]).show(tester, Phone.iphone);

  Future<void> tapRow(WidgetTester tester, String title) async {
    await tester.scrollUntilVisible(find.text(title), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text(title));
    await letNetworkAnswer(tester);
  }
}

/// Taps [answer] in the question that is open.
Future<void> _answer(WidgetTester tester, String answer) async {
  await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text(answer)));
  await letNetworkAnswer(tester);
}

SwitchListTile _switch(WidgetTester tester, String title) =>
    tester.widget<SwitchListTile>(find.widgetWithText(SwitchListTile, title));

void main() {
  group('signing out', _signOutTests);
  group('changing the password', _passwordTests);
  group('deleting the account', _deleteTests);
  group('notification choices', _notificationTests);
  group('privacy choices', _consentTests);
}

void _signOutTests() {
  for (final (answer, signedOut) in const [('خروج', true), ('إلغاء', false)]) {
    testWidgets('answering «$answer» ${signedOut ? 'signs the member out' : 'keeps them signed in'}', (tester) async {
      final settings = _Settings();
      await settings.open(tester);

      await settings.tapRow(tester, 'تسجيل الخروج');
      await _answer(tester, answer);

      expect(settings.member.signedOut, signedOut);
    });
  }
}

void _passwordTests() {
  testWidgets('is in the settings, and the server gets what the member typed', (tester) async {
    final settings = _Settings();
    settings.server.onPost(ApiEndpoints.changePassword, respond: (_) => settings.server.ok(null));
    await settings.open(tester);

    await settings.tapRow(tester, 'تغيير كلمة المرور');
    await tester.enterText(find.byType(TextFormField).first, 'first-pass1');
    await tester.enterText(find.byType(TextFormField).last, 'mine-now-9');
    await _answer(tester, 'حفظ');

    final sent = settings.sent('POST').single.bodyAsMap;
    expect((sent?['currentPassword'], sent?['newPassword']), ('first-pass1', 'mine-now-9'));
    expect(find.textContaining('كلمة المرور اتغيّرت'), findsOneWidget);
  });
}

void _deleteTests() {
  testWidgets('is asked about first, and backing out deletes nothing', (tester) async {
    final settings = _Settings();
    await settings.open(tester);

    await settings.tapRow(tester, 'حذف الحساب');
    expect(find.textContaining('مش هيرجع تاني، والحصص الجاية هتتلغي'), findsOneWidget);
    await _answer(tester, 'إلغاء');

    expect(settings.sent('DELETE'), isEmpty);
    expect(settings.member.signedOut, isFalse);
  });

  testWidgets('says how many sessions go with the account, before anything is deleted', (tester) async {
    final settings = _Settings();
    settings.server.onGet(ApiEndpoints.myPackages,
        respond: (_) => settings.server.ok([
              {'id': 'p-1', 'totalSessions': 8, 'remainingSessions': 2, 'status': 'Active'},
              {'id': 'p-2', 'totalSessions': 4, 'remainingSessions': 1, 'status': 'Active'},
            ]));
    await settings.open(tester);

    await settings.tapRow(tester, 'حذف الحساب');

    expect(find.textContaining('باقي 3 حصص في باقتك وهتضيع مع الحساب'), findsOneWidget);
    expect(find.textContaining('مكالمة للاستقبال الأول'), findsOneWidget);
    expect(settings.sent('DELETE'), isEmpty);
  });

  testWidgets('a yes deletes it on the server, then signs the member out', (tester) async {
    final settings = _Settings();
    settings.server.onDelete(ApiEndpoints.deleteAccount, respond: (_) => settings.server.noContent());
    await settings.open(tester);

    await settings.tapRow(tester, 'حذف الحساب');
    await _answer(tester, 'حذف نهائياً');

    expect(settings.sent('DELETE').single.path, ApiEndpoints.deleteAccount);
    expect(settings.member.signedOut, isTrue);
  });

  testWidgets('when the server could not delete it, the member is told and stays signed in', (tester) async {
    final settings = _Settings();
    settings.server.onDelete(ApiEndpoints.deleteAccount, respond: (_) => settings.server.error(500));
    await settings.open(tester);

    await settings.tapRow(tester, 'حذف الحساب');
    await _answer(tester, 'حذف نهائياً');

    expect(settings.member.signedOut, isFalse);
    expect(find.byType(SnackBar), findsOneWidget);
  });
}

void _notificationTests() {
  _Settings withSaved({required bool saves}) {
    final settings = _Settings();
    settings.server
      ..onGet(ApiEndpoints.notificationPreferences,
          respond: (_) => settings.server.ok({
                'preferences': [
                  {'notificationType': 'SessionReminder', 'pushEnabled': true},
                  {'notificationType': 'PackageLow', 'pushEnabled': false},
                ],
                'quietHoursStart': '22:00:00',
                'quietHoursEnd': '07:00:00',
              }))
      ..onPut(ApiEndpoints.notificationPreferences,
          respond: (_) => saves ? settings.server.noContent() : settings.server.error(500));
    return settings;
  }

  testWidgets('open as they were saved, and turning one off saves that and nothing else', (tester) async {
    final settings = withSaved(saves: true);
    await settings.open(tester);
    await settings.tapRow(tester, 'تفضيلات الإشعارات');
    expect((_switch(tester, 'حصصك').value, _switch(tester, 'باقتك').value), (true, false));

    await tester.tap(find.text('حصصك'));
    await letNetworkAnswer(tester);

    final body = settings.sent('PUT').single.bodyAsMap!;
    final saved = {for (final p in body['preferences'] as List) p['notificationType']: p['pushEnabled']};
    expect((body['gymId'], body['quietHoursStart'], body['quietHoursEnd']), ('g1', '22:00:00', '07:00:00'));
    expect(saved, {'SessionReminder': false, 'SessionRecap': false});
    expect(_switch(tester, 'حصصك').value, isFalse);
  });

  testWidgets('a choice the server did not save goes back to what is saved', (tester) async {
    final settings = withSaved(saves: false);
    await settings.open(tester);
    await settings.tapRow(tester, 'تفضيلات الإشعارات');

    await tester.tap(find.text('حصصك'));
    await letNetworkAnswer(tester);

    expect(_switch(tester, 'حصصك').value, isTrue, reason: 'the notices still come');
  });
}

void _consentTests() {
  _Settings withSaved({required bool saves}) {
    final settings = _Settings();
    settings.server
      ..onGet(ApiEndpoints.consent,
          respond: (_) => settings.server.ok([
                {
                  'id': 'c-1',
                  'userId': 'm1',
                  'consentType': 'Analytics',
                  'isGranted': true,
                  'consentedAt': '2026-12-01T10:00:00Z',
                  'consentText': 'v1',
                },
              ]))
      ..onPost(ApiEndpoints.consent, respond: (_) => saves ? settings.server.noContent() : settings.server.error(500));
    return settings;
  }

  testWidgets('open as they were saved, and a change is sent with the words the member read', (tester) async {
    final settings = withSaved(saves: true);
    await settings.open(tester);
    await settings.tapRow(tester, 'إعدادات الموافقة');
    expect(_switch(tester, 'تحليلات الاستخدام').value, isTrue);
    expect(_switch(tester, 'الرسائل التسويقية').value, isFalse);

    await tester.tap(find.text('تحليلات الاستخدام'));
    await letNetworkAnswer(tester);

    final body = settings.sent('POST').single.bodyAsMap!;
    expect((body['consentType'], body['isGranted']), ('Analytics', false));
    expect(body['consentText'], 'بيانات استخدام مجهولة تساعدنا في تحسين التطبيق.');
  });

  testWidgets('a choice the server did not save goes back to what is saved', (tester) async {
    final settings = withSaved(saves: false);
    await settings.open(tester);
    await settings.tapRow(tester, 'إعدادات الموافقة');

    await tester.tap(find.text('تحليلات الاستخدام'));
    await letNetworkAnswer(tester);

    expect(_switch(tester, 'تحليلات الاستخدام').value, isTrue);
    expect(find.text('حصلت مشكلة. جرّب تاني بعد شوية.'), findsOneWidget);
  });

  for (final (features, told) in const [(<String>{}, false), ({FeatureFlagKeys.gamificationMemberLeaderboard}, true)]) {
    testWidgets('who sees my data ${told ? 'names the leaderboard where the gym has one' : 'says nothing of a leaderboard the gym does not have'}',
        (tester) async {
      final settings = _Settings(features: features);
      settings.server.onGet(ApiEndpoints.consent, respond: (_) => settings.server.ok(const []));
      await settings.open(tester);
      await settings.tapRow(tester, 'إعدادات الموافقة');

      expect(find.textContaining('مدربك بيشوف حصصك وقياساتك'), findsOneWidget);
      expect(find.textContaining('«المتصدرين»'), told ? findsOneWidget : findsNothing);
    });
  }
}
