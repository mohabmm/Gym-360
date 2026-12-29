import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/router.dart';

import 'languages.dart';
import 'member_app.dart';

void main() {
  MemberApp.setUpPhone();
  group('every sheet and question of the settings', _languageTests);
  group('the language and the look', _lookTests);
  group('the member\'s own details', _profileTests);
  group('a copy of the member\'s data', _dataTests);
  group('notification choices', _notificationTests);
  group('privacy choices', _consentTests);
  group('closing the account', _closingTests);
}

Future<void> _openSettings(WidgetTester tester, MemberApp app, [String? row]) async {
  await app.go(tester, AppRoutes.settings);
  if (row != null) await app.tap(tester, find.text(row));
}

void _languageTests() {
  for (final (ar, en) in const [
    ('اللغة', 'Language'),
    ('المظهر', 'Theme'),
    ('تفضيلات الإشعارات', 'Notification Preferences'),
    ('إعدادات الموافقة', 'Consent Settings'),
    ('تنزيل بياناتي', 'Download My Data'),
    ('حذف الحساب', 'Delete Account'),
    ('تسجيل الخروج', 'Logout'),
    ('Mona Ali', 'Mona Ali'),
  ]) {
    memberTestInBothLanguages('"$en" is in the member\'s language', (tester, app, isArabic) async {
      await _openSettings(tester, app, isArabic ? ar : en);

      expect(find.byType(BottomSheet).evaluate().length + find.byType(AlertDialog).evaluate().length, 1);
      expectOneLanguage(tester, app);
    });
  }
}

void _lookTests() {
  memberTest('picking English changes the whole app at once, and it stays English next time', (tester, app) async {
    await app.open(tester);
    await _openSettings(tester, app, 'اللغة');

    await app.tap(tester, find.widgetWithText(RadioListTile<String>, 'English'));
    expect(find.text('Settings'), findsOneWidget);
    await app.restart(tester);

    await _openSettings(tester, app);
    expect(find.text('Settings'), findsOneWidget);
  });

  for (final (name, mode) in const [('فاتح', ThemeMode.light), ('داكن', ThemeMode.dark), ('تلقائي', ThemeMode.system)]) {
    memberTest('picking "$name" is kept for the next time the app is opened', (tester, app) async {
      await app.open(tester);
      await _openSettings(tester, app, 'المظهر');

      await app.tap(tester, find.widgetWithText(RadioListTile<ThemeMode>, name));
      await app.restart(tester);

      expect(tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode, mode);
      await _openSettings(tester, app);
      expect(find.text(name), findsOneWidget);
    });
  }

  memberTest('closing the question changes nothing', (tester, app) async {
    await app.open(tester);
    await _openSettings(tester, app, 'اللغة');

    await tester.tapAt(const Offset(10, 10));
    await MemberApp.settle(tester);

    expect(find.text('الإعدادات'), findsOneWidget);
  });
}

void _profileTests() {
  String valueOf(WidgetTester tester, String label) {
    final row = find.ancestor(of: find.text(label), matching: find.byType(Row)).first;
    return tester.widgetList<Text>(find.descendant(of: row, matching: find.byType(Text))).last.data!;
  }

  memberTest('are what the desk typed', (tester, app) async {
    app.server.answers[ApiEndpoints.profile] = {...member(), 'dateOfBirth': '1995-03-09', 'height': 165, 'weight': 72.5};
    await app.open(tester);

    await _openSettings(tester, app, 'Mona Ali');

    expect({
      for (final label in ['رقم الهاتف', 'الجنس', 'تاريخ الميلاد', 'الطول', 'الوزن', 'رقم العضوية']) label: valueOf(tester, label),
    }, {
      'رقم الهاتف': '+201000000000',
      'الجنس': 'أنثى',
      'تاريخ الميلاد': '1995-03-09',
      'الطول': '165 سم',
      'الوزن': '72.5 كجم',
      'رقم العضوية': '100245',
    });
  });

  // The desk is never asked, and the server keeps "Male" for everyone it was not told about: every
  // woman the desk added read «ذكر» here.
  memberTest('do not call a member a man when nobody said so', (tester, app) async {
    app.server.answers[ApiEndpoints.profile] = {...member(), 'gender': 'Male'};
    await app.open(tester);

    await _openSettings(tester, app, 'Mona Ali');

    expect(find.text('رقم الهاتف'), findsOneWidget);
    expect(find.text('ذكر'), findsNothing);
    expect(find.text('الجنس'), findsNothing);
  });

  memberTest('leave out what nobody typed', (tester, app) async {
    app.server.answers[ApiEndpoints.profile] = {...member(), 'phone': null, 'gender': null, 'gymMemberships': <dynamic>[]};
    await app.open(tester);

    await _openSettings(tester, app, 'Mona Ali');

    for (final label in ['رقم الهاتف', 'الجنس', 'تاريخ الميلاد', 'الطول', 'الوزن', 'رقم العضوية', '—']) {
      expect(find.text(label), findsNothing, reason: label);
    }
  });
}

void _dataTests() {
  memberTest('is asked for after a yes, and handed to the phone to save or send', (tester, app) async {
    app.server.answers[ApiEndpoints.myData] = {'profile': {'firstName': 'Mona'}};
    await app.open(tester);
    await _openSettings(tester, app, 'تنزيل بياناتي');
    expect(app.server.reads(ApiEndpoints.myData), 0);

    await app.tap(tester, find.text('تأكيد'));

    final file = app.shareSheet.shared.single.files!.single;
    expect(jsonDecode(utf8.decode((await tester.runAsync(file.readAsBytes))!)), {
      'profile': {'firstName': 'Mona'},
    });
  });

  memberTest('is not asked for when the member backs out', (tester, app) async {
    await app.open(tester);
    await _openSettings(tester, app, 'تنزيل بياناتي');

    await app.tap(tester, find.text('إلغاء'));

    expect(app.server.reads(ApiEndpoints.myData), 0);
    expect(app.shareSheet.shared, isEmpty);
  });
}

void _notificationTests() {
  const row = 'تفضيلات الإشعارات';
  List<String> rows(WidgetTester tester) =>
      tester.widgetList<SwitchListTile>(find.byType(SwitchListTile)).map((s) => (s.title! as Text).data!).toList();

  memberTest('has a row only for what this gym really sends', (tester, app) async {
    app.server.answers[ApiEndpoints.featureFlagsMe] = ptGymFlags();
    await app.open(tester);
    await _openSettings(tester, app, row);
    expect(rows(tester), ['حصصك', 'خطتك', 'باقتك', 'الاشتراك بعد الحصص التجريبية']);
  });

  memberTest('each row silences on the phone the notices it names, and they stay in the list', (tester, app) async {
    await app.open(tester);
    await _openSettings(tester, app, row);

    for (final (title, kinds) in const [
      ('حصصك', ['SessionReminder', 'SessionRecap']),
      ('خطتك', ['TrainingPlan', 'TrialRecap', 'MealPlan', 'WorkoutAssigned']),
      ('باقتك', ['PackageOpened', 'PackageLow', 'PaymentReceived', 'MembershipExpiry']),
      ('إنجازاتك', ['Achievement', 'StreakMilestone', 'FirstMonthChallenge', 'SuccessStory']),
      ('الإعلانات', ['Announcement']),
      ('الرسائل', ['Message']),
    ]) {
      await app.tap(tester, find.widgetWithText(SwitchListTile, title));
      expect(app.server.sent('PUT', ApiEndpoints.notificationPreferences).last['preferences'], [
        for (final kind in kinds) {'notificationType': kind, 'pushEnabled': false, 'inAppEnabled': true},
      ], reason: title);
    }
  });

  // Turning «العروض» off also hid that somebody gave him a new password.
  memberTest('do not offer to silence what is about the account itself, and say so', (tester, app) async {
    await app.open(tester);
    await _openSettings(tester, app, row);

    expect(find.widgetWithText(SwitchListTile, 'العروض'), findsNothing);
    expect(find.textContaining('تغيير كلمة المرور والتأكد من حصصك'), findsOneWidget);
  });

  memberTestInBothLanguages('that cannot be loaded or saved say so', (tester, app, isArabic) async {
    app.server.refuse(ApiEndpoints.notificationPreferences, 500);
    await _openSettings(tester, app, isArabic ? row : 'Notification Preferences');
    expect(find.text(isArabic ? 'تعذّر تحميل التفضيلات' : 'Could not load preferences'), findsOneWidget);
    expect(find.byType(SwitchListTile), findsNothing);

    app.server.recover(ApiEndpoints.notificationPreferences);
    await app.tap(tester, find.text(isArabic ? row : 'Notification Preferences'));
    app.server.refuse(ApiEndpoints.notificationPreferences, 500);
    await app.tap(tester, find.byType(SwitchListTile).first);
    await tester.pump(const Duration(seconds: 5));
    await MemberApp.settle(tester);
    expect(find.text(isArabic ? 'حصلت مشكلة. جرّب تاني بعد شوية.' : 'Something went wrong. Please try again in a bit.'),
        findsOneWidget);
  });
}

void _consentTests() {
  final share = find.widgetWithText(SwitchListTile, 'تحليلات الاستخدام');
  final saved = [
    {'id': 'c-1', 'userId': 'user-1', 'consentType': 'Analytics', 'isGranted': true, 'consentedAt': '2026-12-01T10:00:00Z'},
    // A kind this app does not know, from a later version.
    {'id': 'c-2', 'userId': 'user-1', 'consentType': 'SomethingNew', 'isGranted': true, 'consentedAt': '2026-12-01T10:00:00Z'},
  ];

  // Both were switches that changed nothing: the coach sees the numbers either way.
  memberTest('are only the ones that change something; who sees the numbers is said, not asked', (tester, app) async {
    await app.open(tester);
    await _openSettings(tester, app, 'إعدادات الموافقة');

    expect(find.textContaining('مشاركة البيانات مع المدرب'), findsNothing);
    expect(find.descendant(of: find.byType(SwitchListTile), matching: find.textContaining('المتصدرين')), findsNothing);
    expect(find.textContaining('مدربك بيشوف حصصك وقياساتك'), findsOneWidget);
    expect(find.textContaining('في صفحة «المتصدرين» أعضاء الجيم بيشوفوا اسمك'), findsOneWidget, reason: 'this gym has a leaderboard');
  });

  memberTest('can each be changed back and forth', (tester, app) async {
    app.server.answers[ApiEndpoints.consent] = saved;
    await app.open(tester);
    await _openSettings(tester, app, 'إعدادات الموافقة');
    expect(tester.widgetList<SwitchListTile>(find.byType(SwitchListTile)).map((s) => s.value), [false, true]);

    await app.tap(tester, share);
    expect(tester.widget<SwitchListTile>(share).value, isFalse);
    await app.tap(tester, share);

    expect(tester.widget<SwitchListTile>(share).value, isTrue);
    expect([for (final sent in app.server.sent('POST', ApiEndpoints.consent)) sent['isGranted']], [false, true]);
  });

  // They were all shown as "off": a member who said yes read that they had not.
  memberTestInBothLanguages('that cannot be read are not shown as "no" to everything, and can be asked for again',
      (tester, app, isArabic) async {
    app.server.answers[ApiEndpoints.consent] = saved;
    app.server.refuse(ApiEndpoints.consent, 500);
    await _openSettings(tester, app, isArabic ? 'إعدادات الموافقة' : 'Consent Settings');
    expect(find.byType(SwitchListTile), findsNothing);
    expectOneLanguage(tester, app);

    app.server.recover(ApiEndpoints.consent);
    await app.tap(tester, find.descendant(of: find.byType(AppErrorWidget), matching: find.byType(TextButton)));

    expect(tester.widgetList<SwitchListTile>(find.byType(SwitchListTile)).map((s) => s.value), [false, true]);
  });
}

void _closingTests() {
  memberTest('and leaving the page before the answer still signs the member out', (tester, app) async {
    await app.open(tester);
    await app.go(tester, AppRoutes.settings);
    final answer = app.server.hold('DELETE', ApiEndpoints.deleteAccount);
    await app.tap(tester, find.text('حذف الحساب'));
    await app.tap(tester, find.text('حذف نهائياً'));
    await app.go(tester, AppRoutes.home);

    answer();
    await MemberApp.settle(tester);

    expect(app.at, AppRoutes.login);
  });
}
