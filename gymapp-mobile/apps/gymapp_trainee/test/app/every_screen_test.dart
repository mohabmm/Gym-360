import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/router.dart';
import 'package:gymapp_trainee/features/plan/presentation/plan_routes.dart';

import 'member_app.dart';

/// Every address of the app and the title of the screen it opens, in Arabic. The food screens
/// have their own tests.
const _screens = {
  AppRoutes.home: 'Mona',
  PlanRoutes.plan: 'خطتي',
  '/plan/day/w1a': 'اليوم أ',
  AppRoutes.workouts: 'مكتبة التمارين',
  AppRoutes.exerciseLibrary: 'مكتبة التمارين',
  AppRoutes.workoutHistory: 'سجل التمارين',
  '${AppRoutes.workoutPreview}?workoutId=workout-1': 'تمرين من المدرب',
  AppRoutes.progress: 'تقدمي',
  AppRoutes.logWeight: 'تسجيل الوزن',
  AppRoutes.logMeasurements: 'قياسات الجسم',
  AppRoutes.inBodyScan: 'قراءة InBody',
  AppRoutes.trialComplete: 'جدّد باقتك',
  AppRoutes.schedule: 'الجدول',
  AppRoutes.bookSession: 'احجز جلسة',
  '/schedule/feedback/s3': 'تقييم الحصة',
  '/schedule/sessions/s3': 'تفاصيل الحصة',
  AppRoutes.classSchedule: 'الحصص الجماعية',
  AppRoutes.more: 'المزيد',
  AppRoutes.chat: 'المحادثات',
  AppRoutes.notifications: 'الإشعارات',
  AppRoutes.announcements: 'الإعلانات',
  AppRoutes.leaderboard: 'المتصدرون',
  '/more/trainer/trainer-1': 'ملف المدرب',
  '/more/rate-trainer/s3': 'تقييم المدرب',
  AppRoutes.settings: 'الإعدادات',
  AppRoutes.checkin: 'تسجيل الحضور',
  AppRoutes.membership: 'عضويتي',
  AppRoutes.exerciseProgress: 'تمريني',
  '/more/exercise-progress/session/s3': 'تفاصيل الحصة',
};

void main() {
  MemberApp.setUpPhone();

  group('every screen opens from its address, in Arabic, with nothing left in English', () {
    memberTest('for a member in the middle of a package', (tester, app) async {
      await app.open(tester);
      await _visitAll(tester, app, _Words.arabic, titles: true);
    });

    memberTest('for a member whose gym has nothing for them yet', (tester, app) async {
      _nothingYet(app.server);
      await app.open(tester);
      await _visitAll(tester, app, _Words.arabic);
    });

    memberTest('and when the server fails, each says so in Arabic instead of loading for ever', (tester, app) async {
      app.server.breakDown();
      await app.open(tester);
      await _visitAll(tester, app, _Words.arabic);
    });
  });

  group('a member who picked English never meets Arabic', () {
    memberTest('in the middle of a package', (tester, app) async {
      await app.open(tester, language: 'en');
      await _visitAll(tester, app, _Words.english);
    });

    memberTest('with nothing there yet', (tester, app) async {
      _nothingYet(app.server);
      await app.open(tester, language: 'en');
      await _visitAll(tester, app, _Words.english);
    });

    memberTest('when the server fails', (tester, app) async {
      app.server.breakDown();
      await app.open(tester, language: 'en');
      await _visitAll(tester, app, _Words.english);
    });
  });
}

/// The member was just added at the desk: no package, no sessions, no messages.
void _nothingYet(GymServer server) {
  const kept = {ApiEndpoints.profile, ApiEndpoints.featureFlagsMe, ApiEndpoints.progressDashboard};
  final journey = {'userId': 'user-1', 'entries': <dynamic>[]};
  for (final path in server.answers.keys.toList()) {
    if (!kept.contains(path)) server.answers[path] = <dynamic>[];
  }
  server.answers
    ..[ApiEndpoints.progressJourney] = journey
    ..[ApiEndpoints.myPlan] = {'plan': null}
    ..[ApiEndpoints.packageInterestMine] = {'pending': false}
    ..[ApiEndpoints.myExerciseProgress] = {'summary': <String, dynamic>{}, 'days': [], 'exercises': [], 'sessions': []};
}

/// Opens every screen, and every tab on it, and reads all of it.
Future<void> _visitAll(WidgetTester tester, MemberApp app, _Words words, {bool titles = false}) async {
  final wrong = <String>[];
  for (final MapEntry(key: path, value: title) in _screens.entries) {
    await app.go(tester, path);
    if (titles) expect(find.text(title), findsWidgets, reason: 'the title on $path');
    wrong.addAll(_problems(tester, app, words).map((p) => '$path: $p'));
    for (var tab = 1; tab < find.byType(Tab).evaluate().length; tab++) {
      await app.tap(tester, find.byType(Tab).at(tab));
      wrong.addAll(_problems(tester, app, words).map((p) => '$path tab $tab: $p'));
    }
  }
  expect(wrong.toSet().join('\n'), isEmpty);
}

Iterable<String> _problems(WidgetTester tester, MemberApp app, _Words words) sync* {
  if (find.byType(CircularProgressIndicator).evaluate().isNotEmpty) yield 'still loading';
  final initials = find.descendant(of: find.byType(AvatarWidget), matching: find.byType(RichText)).evaluate().toSet();
  final texts = find.byType(RichText).evaluate().where((e) => !initials.contains(e));
  yield* texts
      .map((e) => (e.widget as RichText).text.toPlainText())
      .where((text) => words.areWrong(text, app.server));
}

/// The language a screen must be in: what the gym typed (names, notes) may be in any.
class _Words {
  final RegExp otherLanguage;
  final List<Pattern> allowed;

  const _Words._(this.otherLanguage, this.allowed);

  /// The code in brackets under an error is for whoever helps the member.
  static final arabic =
      _Words._(RegExp('[A-Za-z]{2,}'), [RegExp(r'\([A-Z_]+\)'), 'InBody', 'QR', 'RPE', 'BMI', 'English']);
  static final english = _Words._(RegExp('[\u0600-\u06FF]'), ['العربية']);

  bool areWrong(String text, GymServer server) {
    var left = text;
    for (final known in [...allowed, ..._typed(server.answers.values)]) {
      left = left.replaceAll(known, '');
    }
    return otherLanguage.hasMatch(left);
  }

  /// Every text in the server's answers, the longest first.
  static List<String> _typed(Object? answer) => (_texts(answer).toSet().toList())..sort((a, b) => b.length.compareTo(a.length));

  static Iterable<String> _texts(Object? value) sync* {
    if (value is String && value.length > 2 && value != 'EGP') yield value;
    if (value is Map) yield* value.values.expand(_texts);
    if (value is Iterable) yield* value.expand(_texts);
  }
}
