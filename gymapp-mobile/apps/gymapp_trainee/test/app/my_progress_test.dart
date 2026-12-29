import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/router.dart';
import 'package:gymapp_trainee/features/progress/data/inbody/inbody_sheet_parser.dart';
import 'package:gymapp_trainee/features/progress/data/inbody/inbody_text_reader.dart';
import 'package:gymapp_trainee/features/progress/presentation/screens/inbody_scan_screen.dart';

import '../integration/helpers/sample_payloads.dart';
import 'languages.dart';
import 'member_app.dart';

void main() {
  MemberApp.setUpPhone();
  group('the body tab', _bodyTests);
  group('the member\'s goal', _goalTests);
  group('logging a measurement', _measuringTests);
  group('an InBody sheet', _inBodyTests);
  group('sharing a session', _shareTests);
}

Future<void> _openBody(WidgetTester tester, MemberApp app) async {
  await app.go(tester, AppRoutes.progress);
  await app.tap(tester, find.byKey(const Key('progress_tab_body')));
}

void _bodyTests() {
  void numbers(MemberApp app, {required int training, required int longest, required int days, bool hideZeros = false}) => app.server.answers
    ..[ApiEndpoints.progressDashboard] = {
      ...Samples.progressDashboard(),
      'currentWorkoutStreak': training,
      'longestWorkoutStreak': longest,
      'currentCheckInStreak': days,
      'photoCount': 0,
    }
    ..[ApiEndpoints.featureFlagsMe] = flags({
      for (final key in everyFlag) key: true,
      FeatureFlagKeys.ptStrengthWins: hideZeros,
    });

  for (final (what, training, longest, days, shows) in const [
    ('nothing yet', 0, 0, 0, [false, false]),
    ('a streak that was broken', 0, 5, 0, [true, false]),
    ('days at the gym only', 0, 0, 3, [false, true]),
  ]) {
    memberTest('a gym that only shows wins hides what is zero: $what', (tester, app) async {
      numbers(app, training: training, longest: longest, days: days, hideZeros: true);
      await app.open(tester);
      await _openBody(tester, app);

      expect([for (final card in ['السلسلة الحالية', 'أيام الحضور']) find.text(card).evaluate().isNotEmpty], shows);
    });
  }

  memberTest('any other gym shows them all, with the days in words', (tester, app) async {
    numbers(app, training: 2, longest: 12, days: 0);
    await app.open(tester);
    await _openBody(tester, app);

    for (final text in ['السلسلة الحالية', 'يومين', '12 يوم', 'أيام الحضور']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
  });

  memberTest('pulling it down brings what the coach just measured; when it cannot, the numbers stay and it says so', (tester, app) async {
    await app.open(tester);
    await _openBody(tester, app);
    final entries = [...journeyJson()['entries'] as List];
    app.server.answers[ApiEndpoints.progressJourney] = {
      'userId': 'user-1',
      'entries': [...entries, {...entries.last as Map<String, dynamic>, 'id': 'new', 'date': '2026-12-20', 'weight': 74.5}],
    };
    Future<void> pull() async {
      await tester.fling(find.byType(ListView).last, const Offset(0, 2500), 4000);
      await MemberApp.settle(tester);
    }

    await pull();
    expect(find.textContaining('74.5'), findsWidgets);

    app.server.refuse(ApiEndpoints.progressJourney, 500);
    await pull();
    expect(find.textContaining('74.5'), findsWidgets);
    expect(find.text('معرفناش نحدّث دلوقتي. دي آخر بيانات اتحمّلت.'), findsOneWidget);
  });
}

void _goalTests() {
  Future<void> pickGoal(WidgetTester tester, MemberApp app) async {
    await _openBody(tester, app);
    await app.tap(tester, find.byKey(const Key('journey-edit-goal')).first);
    await app.tap(tester, find.text(ProgressJourneyStrings(app.isArabic).goal(ProgressGoalType.values.first)).last);
    await app.tap(tester, find.byKey(const Key('goal_picker_save')));
  }

  memberTest('is kept on the server and read again', (tester, app) async {
    await app.open(tester);
    final before = app.server.reads(ApiEndpoints.progressJourney);
    await pickGoal(tester, app);

    expect(app.server.sent('PUT', ApiEndpoints.progressGoal), hasLength(1));
    expect(app.server.reads(ApiEndpoints.progressJourney), before + 1);
  });

  memberTestInBothLanguages('that could not be kept says so', (tester, app, isArabic) async {
    app.server.refuse(ApiEndpoints.progressGoal, 500);
    await pickGoal(tester, app);

    expect(find.text(isArabic ? 'تعذر حفظ الهدف، حاول مرة أخرى' : "Couldn't save the goal. Try again."), findsOneWidget);
    expectOneLanguage(tester, app);
  });
}

void _measuringTests() {
  final weight = find.byKey(const ValueKey('metric-weight'));
  final save = find.byKey(const ValueKey('save-measurements'));

  memberTest('is sent as the member\'s own, then the numbers are read again', (tester, app) async {
    await app.open(tester);
    await _openBody(tester, app);
    await app.tap(tester, find.byIcon(Icons.add));
    final before = app.server.reads(ApiEndpoints.progressJourney);
    await tester.enterText(weight, '٧٦٫٥');
    await tester.pump();
    await app.tap(tester, save);

    final sent = app.server.sent('POST', ApiEndpoints.bodyMetrics).single as Map;
    expect((sent['weight'], sent['source'], sent['userId'], sent['gymId']), (76.5, 'SelfReported', 'user-1', 'gym-1'));
    expect(app.server.reads(ApiEndpoints.progressJourney), before + 1);
  });

  for (final status in [409, 500]) {
    memberTestInBothLanguages('refused with $status says why, and what was typed is still there', (tester, app, isArabic) async {
      final says = MeasurementFormStrings(isArabic);
      app.server.refuse(ApiEndpoints.bodyMetrics, status);
      await app.go(tester, AppRoutes.logMeasurements);
      await tester.enterText(weight, '76');
      await tester.pump();
      await app.tap(tester, save);

      expect(find.text(status == 409 ? says.alreadyRecorded : says.saveFailed), findsOneWidget);
      expect(find.text('76'), findsOneWidget);
      expectOneLanguage(tester, app);

      app.server.recover(ApiEndpoints.bodyMetrics);
      await app.tap(tester, save);
      expect(app.server.sent('POST', ApiEndpoints.bodyMetrics), hasLength(2), reason: 'the message does not sit on the button');
    });
  }
}

class _Reader extends Fake implements InBodyTextReader {
  final InBodyReading? sheet;

  _Reader(this.sheet);

  @override
  Future<InBodyReading> read(String imagePath) async => sheet ?? (throw Exception('no reader here'));
}

void _inBodyTests() {
  Future<void> photograph(WidgetTester tester, MemberApp app, {InBodyReading? sheet, Future<String?> Function()? camera}) async {
    app.overrides.addAll([
      inBodyPhotoPickerProvider.overrideWithValue((_) => camera == null ? Future.value('/tmp/sheet.jpg') : camera()),
      inBodyTextReaderProvider.overrideWithValue(_Reader(sheet)),
    ]);
    await app.open(tester);
    await app.go(tester, AppRoutes.inBodyScan);
    await app.tap(tester, find.text('التقط صورة'));
  }

  final weight = find.byKey(const ValueKey('inbody-weightKg'));
  final save = find.text('حفظ القياسات');

  // Nothing happened at all: the button looked dead.
  memberTest('a phone that does not allow the camera is told how to allow it', (tester, app) async {
    await photograph(tester, app, camera: () async => throw Exception('camera_access_denied'));

    expect(find.text('الموبايل مش سامح للتطبيق بالكاميرا أو الصور. افتحها من إعدادات الموبايل.'), findsOneWidget);
  });

  memberTest('closing the camera changes nothing', (tester, app) async {
    await photograph(tester, app, camera: () async => null);

    expect(find.text('التقط صورة'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
  });

  // The web link has no reader: it said "could not read the photo" and there was no way on.
  memberTest('where the photo cannot be read the member types the numbers, and they are saved', (tester, app) async {
    await photograph(tester, app);
    await tester.enterText(weight, '80.5');
    await tester.pump();
    await app.tap(tester, save);

    final sent = app.server.sent('POST', ApiEndpoints.inBodyScan).single as Map;
    expect('$sent', contains('80.5'));
    expect(find.text('تم حفظ قياسات InBody'), findsOneWidget);
    expect(app.at, isNot(AppRoutes.inBodyScan));
  });

  memberTest('a date on the sheet that has not come yet is taken as today', (tester, app) async {
    final ahead = DateTime.now().add(const Duration(days: 40));
    await photograph(tester, app, sheet: InBodyReading(weightKg: const ReadValue(80, ReadConfidence.high), testDate: ahead));
    await app.tap(tester, save);

    final today = DateTime.now().toIso8601String().split('T').first;
    expect('${app.server.sent('POST', ApiEndpoints.inBodyScan).single}', contains(today));
  });

  // The server's sentence is English and names its own fields.
  for (final (status, says) in const [
    (400, 'في رقم مش مظبوط. راجع الأرقام على ورقة الجهاز.'),
    (500, 'تعذر حفظ القياسات'),
  ]) {
    memberTest('refused with $status says so in Arabic and keeps what was typed', (tester, app) async {
      app.server.refuse(ApiEndpoints.inBodyScan, status);
      await photograph(tester, app);
      await tester.enterText(weight, '805');
      await tester.pump();
      await app.tap(tester, save);

      expect(find.text(says), findsOneWidget);
      expect(find.text('805'), findsOneWidget);
    });
  }
}

void _shareTests() {
  memberTest('hands the phone a picture of it, and words that name the gym and the coach', (tester, app) async {
    await app.open(tester);
    await app.go(tester, '/more/exercise-progress/session/s3');
    await app.tap(tester, find.byKey(const Key('recap_share_appbar')));

    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('share_card_send')));
      for (var i = 0; i < 40 && app.shareSheet.shared.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    });
    await MemberApp.settle(tester);

    final shared = app.shareSheet.shared.single;
    expect(shared.text, allOf(contains('Test Gym'), contains('Omar')));
    expect(await tester.runAsync(() async => (await shared.files!.single.readAsBytes()).take(4).toList()), [0x89, 0x50, 0x4E, 0x47],
        reason: 'a PNG picture');
    expect(tester.widget<FilledButton>(find.byKey(const Key('share_card_send'))).onPressed, isNotNull);
  });
}
