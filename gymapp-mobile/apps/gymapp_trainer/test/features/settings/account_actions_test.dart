import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/providers.dart';
import 'package:gymapp_trainer/features/settings/presentation/screens/profile_screen.dart';
import 'package:gymapp_trainer/features/settings/presentation/screens/settings_screen.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../integration/helpers/coach_page.dart';
import '../../integration/helpers/sample_payloads.dart';
import '../../integration/helpers/signed_in_coach.dart';
import '../../integration/helpers/test_api_client.dart';
import '../../phone/phone_harness.dart';

/// The coach's own account: changing their name, signing out, deleting the account. Nothing that
/// can't be undone happens on the first tap.
late TestApiClient t;
late ProviderContainer _app;
late Directory _dir;

Future<void> _open(WidgetTester tester, Widget page) async {
  await tester.runAsync(() async {
    Hive.init(_dir.path);
    await Hive.openBox<dynamic>(StorageKeys.settingsBox);
    _app = await signedInCoach(t, overrides: [
      featureFlagServiceProvider.overrideWithValue(PtFlags()),
      serverTestingModeProvider.overrideWith((ref) async => false),
    ]);
  });
  addTearDown(_app.dispose);
  await pumpCoachPage(tester, _app, page, locale: 'ar');
}

/// Taps [target] and lets the sign-out reach the phone's real storage.
Future<void> _tapForReal(WidgetTester tester, Finder target) async {
  await tester.runAsync(() async {
    await tester.tap(target);
    await Future<void>.delayed(const Duration(milliseconds: 100));
  });
  await tester.pumpAndSettle();
}

Iterable<Map<String, dynamic>?> _sent(String method) =>
    [for (final r in t.adapter.recorded) if (r.method == method) r.bodyAsMap];

AuthStatus get _status => _app.read(authProvider).status;

void main() {
  setUp(() {
    t = buildTestApiClient();
    _dir = Directory.systemTemp.createTempSync('account_actions');
  });
  tearDown(() async {
    await Hive.close();
    _dir.deleteSync(recursive: true);
  });
  _profileTests();
  _choicesTests();
  _passwordTests();
  _leavingTests();
}

void _choicesTests() {
  testWidgets('the language and the dark look are used at once and kept on the phone', (tester) async {
    await _open(tester, const SettingsScreen());

    await _tapForReal(tester, find.byType(Switch).first);
    await tapAndSettle(tester, find.text('المظهر').last);
    await _tapForReal(tester, find.text('داكن'));

    expect((_app.read(localeProvider).languageCode, _app.read(themeModeProvider)), ('en', ThemeMode.dark));
    final reopened = ProviderContainer();
    addTearDown(reopened.dispose);
    expect((reopened.read(localeProvider).languageCode, reopened.read(themeModeProvider)), ('en', ThemeMode.dark),
        reason: 'the app opens on them the next time');
  });
}

void _passwordTests() {
  testWidgets('the coach changes the password reception gave them', (tester) async {
    t.adapter.onPost(ApiEndpoints.changePassword, respond: (_) => t.adapter.ok(null));
    await _open(tester, const SettingsScreen());

    await tapAndSettle(tester, find.text('تغيير كلمة المرور'));
    await tester.enterText(find.byType(TextFormField).first, 'first-pass1');
    await tester.enterText(find.byType(TextFormField).last, 'mine-now-9');
    await _tapForReal(tester, find.text('حفظ'));

    final sent = t.adapter.recorded.singleWhere((r) => r.path == ApiEndpoints.changePassword).bodyAsMap;
    expect((sent?['currentPassword'], sent?['newPassword']), ('first-pass1', 'mine-now-9'));
    expect(find.textContaining('كلمة المرور اتغيّرت'), findsOneWidget);
  });
}

void _profileTests() {
  testWidgets("a new name is sent for this coach and shown after saving", (tester) async {
    t.adapter.onPut(ApiEndpoints.profile, respond: (_) => t.adapter.noContent());
    t.adapter.onGet(ApiEndpoints.profile, respond: (_) => t.adapter.ok({...Samples.trainerUser(), 'firstName': 'عمر'}));
    await _open(tester, const ProfileScreen());

    await fillFields(tester, {'الاسم الأول': ' عمر '});
    await _tapForReal(tester, find.text('حفظ التغييرات'));

    expect(_sent('PUT').single, {'userId': kTrainerId, 'firstName': 'عمر', 'lastName': 'Hassan', 'phone': '+201000000001'});
    expect(_app.read(authProvider).user!.firstName, 'عمر');
    expect(find.text('تم حفظ التغييرات'), findsOneWidget);
  });

  testWidgets('an empty name is refused before it is sent', (tester) async {
    await _open(tester, const ProfileScreen());

    await fillFields(tester, {'اسم العائلة': '  '});
    await tapAndSettle(tester, find.text('حفظ التغييرات'));

    expect(_sent('PUT'), isEmpty);
    expect(find.text('الاسم الأول واسم العائلة مطلوبان'), findsOneWidget);
  });
}

void _leavingTests() {
  testWidgets('signing out asks first', (tester) async {
    await _open(tester, const SettingsScreen());

    await tapAndSettle(tester, find.text('تسجيل الخروج'));
    await tapAndSettle(tester, find.text('إلغاء'));
    expect(_status, AuthStatus.authenticated);

    await tapAndSettle(tester, find.text('تسجيل الخروج'));
    await _tapForReal(tester, find.text('نعم'));
    expect(_status, AuthStatus.unauthenticated);
  });

  testWidgets('deleting the account asks first, and signs out once it is gone', (tester) async {
    t.adapter.onDelete(ApiEndpoints.deleteAccount, respond: (_) => t.adapter.noContent());
    await _open(tester, const SettingsScreen());

    await tapAndSettle(tester, find.text('حذف الحساب'));
    await tapAndSettle(tester, find.text('إلغاء'));
    expect(_sent('DELETE'), isEmpty);

    await tapAndSettle(tester, find.text('حذف الحساب'));
    await _tapForReal(tester, find.text('حذف نهائيًا'));
    expect(t.requestWhere(method: 'DELETE').path, '/api/v1/identity/account');
    expect(_status, AuthStatus.unauthenticated);
  });

  testWidgets('an account that could not be deleted stays signed in', (tester) async {
    t.adapter.onDelete(ApiEndpoints.deleteAccount, respond: (_) => t.adapter.error(500));
    await _open(tester, const SettingsScreen());

    await tapAndSettle(tester, find.text('حذف الحساب'));
    await _tapForReal(tester, find.text('حذف نهائيًا'));

    expect(_status, AuthStatus.authenticated);
    expect(find.byType(SnackBar), findsOneWidget);
  });
}
