import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/router.dart';

import '../integration/helpers/sample_payloads.dart';
import 'member_app.dart';

/// A sheet covers the page but not the bar at the bottom. A tab pressed there changed the page
/// under the sheet and the sheet stayed, so the member saw nothing happen (found on a real phone).
void main() {
  MemberApp.setUpPhone();
  group("the member's goal is open for a change", _goalTests);
  group('a food being added', _foodTests);
  group('a page of the app', _pageTests);
  group('a choice in the settings', _choiceTests);
}

final _goal = find.byKey(const Key('goal_picker_save'));

Finder _tab(String name) => find.descendant(of: find.byType(NavigationBar), matching: find.text(name));

/// The goal's sheet, on the Progress tab.
Future<void> _openGoal(WidgetTester tester, MemberApp app) async {
  await app.open(tester);
  await app.tap(tester, _tab('التقدم'));
  await app.tap(tester, find.byKey(const Key('progress_tab_body')));
  await app.tap(tester, find.byKey(const Key('journey-edit-goal')).first);
  expect(_goal, findsOneWidget);
}

void _goalTests() {
  for (final (tab, address) in const [
    ('الرئيسية', AppRoutes.home),
    ('التمارين', AppRoutes.workouts),
    ('حصصي', AppRoutes.schedule),
    ('المزيد', AppRoutes.more),
  ]) {
    memberTest('"$tab" closes it and opens its own page', (tester, app) async {
      await _openGoal(tester, app);

      await app.tap(tester, _tab(tab));

      expect(app.at, address);
      expect(_goal, findsNothing);
    });
  }

  memberTest('the tab the member is already on closes it and stays', (tester, app) async {
    await _openGoal(tester, app);

    await app.tap(tester, _tab('التقدم'));

    expect(app.at, AppRoutes.progress);
    expect(_goal, findsNothing);
  });

  memberTest('closing it this way saves nothing', (tester, app) async {
    await _openGoal(tester, app);
    await tester.enterText(find.byType(TextField).first, '70');

    await app.tap(tester, _tab('الرئيسية'));

    expect(app.server.sent('PUT', ApiEndpoints.progressGoal), isEmpty);
  });

  memberTest('a tab pressed on the page of a tapped notice shows its page, not the sheet left under it', (tester, app) async {
    await _openGoal(tester, app);
    app.pushes.tap(AppRoutes.notifications);
    await MemberApp.settle(tester);

    await app.tap(tester, _tab('التقدم'));

    expect(app.at, AppRoutes.progress);
    expect(_goal, findsNothing);
  });

  // On the web the browser's own Back, or a link, moves the app without the bar being pressed.
  memberTest('any other way to another tab opens its page with no sheet over it', (tester, app) async {
    await _openGoal(tester, app);

    await app.go(tester, AppRoutes.home);

    expect(app.at, AppRoutes.home);
    expect(_goal, findsNothing);
  });
}

void _foodTests() {
  final add = find.widgetWithText(FilledButton, 'إضافة');

  Future<void> openFood(WidgetTester tester, MemberApp app) async {
    app.server.answers[ApiEndpoints.foodDatabase] = [Samples.foodItem()];
    await app.open(tester);
    await app.go(tester, AppRoutes.nutrition);
    await app.tap(tester, find.text('إضافة وجبة'));
    await tester.enterText(find.byType(TextField).first, 'r');
    await MemberApp.settle(tester);
    await app.tap(tester, find.byType(ListTile).last);
  }

  memberTest('a tab closes it and opens its own page', (tester, app) async {
    await openFood(tester, app);

    await app.tap(tester, _tab('الرئيسية'));

    expect(app.at, AppRoutes.home);
    expect(add, findsNothing);
  });

  memberTest('while it is on its way to the gym it stays, and a refusal is still read', (tester, app) async {
    await openFood(tester, app);
    app.server.refuse(ApiEndpoints.foodLog, 500);
    final answer = app.server.hold('POST', ApiEndpoints.foodLog);
    await app.tap(tester, find.byType(FilledButton).last);

    await app.tap(tester, _tab('الرئيسية'));
    expect(app.at, AppRoutes.nutrition, reason: 'it waits for its answer, like Back does');

    answer();
    await MemberApp.settle(tester);
    expect(add, findsOneWidget);
    await app.tap(tester, _tab('الرئيسية'));
    expect(app.at, AppRoutes.home);
  });
}

void _pageTests() {
  final weight = find.byKey(const ValueKey('metric-weight'));

  memberTest('with numbers typed and not saved asks before a tab throws them away, as Back does', (tester, app) async {
    final s = MeasurementFormStrings(true);
    await app.open(tester);
    await app.go(tester, AppRoutes.logMeasurements);
    await tester.enterText(weight, '76');
    await tester.pump();

    await app.tap(tester, _tab('الرئيسية'));
    expect(find.text(s.discardTitle), findsOneWidget);
    await app.tap(tester, find.text(s.keepEditing));
    expect(app.at, AppRoutes.logMeasurements);
    expect(find.text('76'), findsOneWidget);

    await app.tap(tester, _tab('الرئيسية'));
    await app.tap(tester, find.text(s.discard));
    await app.tap(tester, _tab('الرئيسية'));
    expect(app.at, AppRoutes.home);
  });

  memberTest('with nothing typed lets the tab open at once', (tester, app) async {
    await app.open(tester);
    await app.go(tester, AppRoutes.logMeasurements);

    await app.tap(tester, _tab('الرئيسية'));

    expect(app.at, AppRoutes.home);
  });

  memberTest('an open chat is left by one press on a tab', (tester, app) async {
    await app.open(tester);
    await app.go(tester, AppRoutes.chat);
    await app.tap(tester, find.text('Coach Omar'));

    await app.tap(tester, _tab('الرئيسية'));

    expect(app.at, AppRoutes.home);
  });
}

/// A switch is saved as it is moved, and the sheet can be left at once: a gym that did not take the
/// choice still says so.
void _choiceTests() {
  for (final (row, method, path) in const [
    ('تفضيلات الإشعارات', 'PUT', ApiEndpoints.notificationPreferences),
    ('إعدادات الموافقة', 'POST', ApiEndpoints.consent),
  ]) {
    memberTest('in "$row" that was refused after leaving is told', (tester, app) async {
      await app.open(tester);
      await app.go(tester, AppRoutes.settings);
      await app.tap(tester, find.text(row));
      app.server.refuse(path, 500);
      final answer = app.server.hold(method, path);
      await app.tap(tester, find.byType(SwitchListTile).last);
      await app.tap(tester, _tab('الرئيسية'));
      expect(app.at, AppRoutes.home);

      answer();
      await MemberApp.settle(tester);

      expect(find.text('حصلت مشكلة. جرّب تاني بعد شوية.'), findsOneWidget);
    });
  }
}
