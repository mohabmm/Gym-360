import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/router.dart';

import '../app/member_app.dart';

/// The words on screen that end before their last letter.
List<String> _cutWords(WidgetTester tester) => [
      for (final words in tester.renderObjectList<RenderParagraph>(find.byType(RichText)))
        if (words.didExceedMaxLines || (!words.softWrap && words.getMaxIntrinsicWidth(double.infinity) > words.size.width + 0.5))
          words.text.toPlainText(),
    ];

/// A member who set the phone to big letters, on a common small Android phone.
void main() {
  MemberApp.setUpPhone();

  Future<void> open(WidgetTester tester, MemberApp app, String page) async {
    await app.open(tester);
    await app.go(tester, page);
    tester.view.physicalSize = const Size(360, 5000);
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
  }

  memberTest('the page of notices still has its name, and "mark all read" is an icon', (tester, app) async {
    await open(tester, app, AppRoutes.notifications);

    expect(_cutWords(tester), isNot(contains('الإشعارات')));
    await app.tap(tester, find.byTooltip('تعليم الكل كمقروء'));
    expect(app.server.sent('PUT', ApiEndpoints.notificationsReadAll), hasLength(1));
  });

  memberTest('the three tabs of my progress are read whole', (tester, app) async {
    await open(tester, app, AppRoutes.progress);

    expect(_cutWords(tester), isNot(anyOf(contains('نظرة عامة'), contains('القوة'), contains('الجسم'))));
  });

  memberTest('the numbers on home say what they are to the last word', (tester, app) async {
    await open(tester, app, AppRoutes.home);

    expect(_cutWords(tester).where((words) => words.contains('مع الكابتن') || words.contains('سلسلة')), isEmpty);
  });
}
