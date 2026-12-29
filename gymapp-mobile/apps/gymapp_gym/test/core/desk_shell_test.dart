import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/router.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../helpers/desk_app.dart';
import '../helpers/gym_answers.dart';
import '../integration/helpers/test_api_client.dart';

/// Everything in the More menu, in its order, with the page each opens.
const _menu = {
  'التمارين': RoutePaths.exercises,
  'لوحة الإيرادات': RoutePaths.revenueDashboard,
  'تسجيل دفع': RoutePaths.recordPayment,
  'الباقات النشطة': RoutePaths.activePackages,
  'بيع باقة': RoutePaths.assignPackage,
  'باقات الحصص': RoutePaths.packageTemplates,
  'الإعلانات': RoutePaths.announcements,
  'تسجيل الحضور': RoutePaths.checkInLog,
  'لوحة المدربين': RoutePaths.coachLeaderboard,
  'ترتيب الأعضاء': RoutePaths.memberLeaderboard,
  'مراجعة آراء العملاء': RoutePaths.moderateTestimonials,
  'قصص النجاح': RoutePaths.moderateStories,
  'أنهوا التجربة ولم يشتركوا': RoutePaths.ptTrials,
  'خلصوا ومجددوش': RoutePaths.ptFinished,
  'مهتمون بالباقات': RoutePaths.ptInterests,
  'مكافآت الشهر الأول': RoutePaths.ptChallenge,
  'حصص للمراجعة': RoutePaths.ptReview,
  'لوحة التدريب الشخصي': RoutePaths.ptDashboard,
  'الموظفين': RoutePaths.staff,
  'الإعدادات': RoutePaths.gymProfile,
};

/// What only the owner and the manager see.
const _notForReception = {
  'لوحة الإيرادات',
  'لوحة المدربين',
  'ترتيب الأعضاء',
  'مراجعة آراء العملاء',
  'قصص النجاح',
  'لوحة التدريب الشخصي',
  'الموظفين',
};

/// The PT gym's switches, as the server sends them.
const _ptGym = {...FeatureFlagKeys.ptModuleDefaults, FeatureFlagKeys.memFirstMonthChallenge};

List<String?> _menuEntries(WidgetTester tester) => [
      for (final row in tester.widgetList<ListTile>(find.descendant(of: find.byType(BottomSheet), matching: find.byType(ListTile))))
        (row.title as Text?)?.data,
    ];

void main() {
  useDeskPhone();
  _menuTests();
  _tabTests();
  _suspensionTests();
  _switchedOffTests();
}

void _menuTests() {
  testWidgets('the owner has every page in More, and each entry opens its own page', (tester) async {
    final app = DeskApp(tester, role: 'owner');
    await app.open();
    for (final MapEntry(key: entry, value: page) in _menu.entries) {
      await app.tapText('المزيد');
      expect(_menuEntries(tester), _menu.keys);
      await app.tap(find.widgetWithText(ListTile, entry).last);
      expect(app.address, page, reason: entry);
      expect(find.byType(BottomSheet), findsNothing, reason: 'the menu closes');
      await app.go(RoutePaths.dashboard);
    }
    await app.close();
  });

  testWidgets('a manager has the same menu as the owner; reception has no revenue, boards, staff or PT numbers', (tester) async {
    for (final (role, entries) in [
      ('manager', _menu.keys),
      ('receptionist', _menu.keys.where((entry) => !_notForReception.contains(entry))),
    ]) {
      final app = DeskApp(tester, role: role);
      await app.open();
      await app.tapText('المزيد');

      expect(_menuEntries(tester), entries, reason: role);
      await app.close();
    }
  });

  testWidgets('a personal-training gym sees only what it uses', (tester) async {
    final app = DeskApp(tester, features: _ptGym);
    await app.open();
    expect(find.text('الحصص'), findsNothing, reason: 'no classes tab');
    await app.tapText('المزيد');

    expect(_menuEntries(tester), [
      'الباقات النشطة',
      'بيع باقة',
      'باقات الحصص',
      'أنهوا التجربة ولم يشتركوا',
      'خلصوا ومجددوش',
      'مهتمون بالباقات',
      'مكافآت الشهر الأول',
      'حصص للمراجعة',
      'الإعدادات',
    ]);
    await app.close();
  });
}

void _tabTests() {
  String selected(WidgetTester tester) {
    final bar = tester.widget<NavigationBar>(find.byType(NavigationBar));
    return (bar.destinations[bar.selectedIndex] as NavigationDestination).label;
  }

  testWidgets('the tabs open their pages, and a page inside one keeps its tab lit', (tester) async {
    final app = DeskApp(tester);
    await app.open();
    expect(selected(tester), 'الرئيسية');
    for (final (tab, page) in [('الأعضاء', RoutePaths.members), ('المدربين', RoutePaths.trainers), ('الحصص', RoutePaths.classes)]) {
      await app.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(tab)));
      expect((app.address, selected(tester)), (page, tab));
    }

    await app.push('/members/$kMemberId');
    expect(selected(tester), 'الأعضاء');
    await app.push(RoutePaths.activePackages);
    expect(selected(tester), 'المزيد');
    await app.close();
  });
}

void _suspensionTests() {
  testWidgets('a suspended gym is told so on every page, until it is active again', (tester) async {
    final app = DeskApp(tester);
    await app.open();
    expect(find.byType(GymSuspensionOverlay), findsNothing);

    app.pushes.suspend(true);
    await tester.pumpAndSettle();
    await app.go(RoutePaths.members);
    expect(find.byType(GymSuspensionOverlay), findsOneWidget);
    expect(find.text('منى علي'), findsOneWidget, reason: 'the desk still reads its lists');

    app.pushes.suspend(false);
    await tester.pumpAndSettle();
    expect(find.byType(GymSuspensionOverlay), findsNothing);
    expect(app.pushes.joined, {kGymId}, reason: "the gym's own messages reach this phone");
    await app.close();
  });
}

void _switchedOffTests() {
  testWidgets('a page whose feature is switched off closes, and leaves the menu', (tester) async {
    final app = DeskApp(tester);
    await app.open(RoutePaths.recordPayment);
    expect(app.address, RoutePaths.recordPayment);

    app.server.api.adapter.instead(ApiEndpoints.featureFlagsMe).get({
      'preset': 'business',
      'flags': {for (final feature in _ptGym) feature: true},
    });
    unawaited(app.state.read(featureFlagsProvider.notifier).refresh());
    await tester.pumpAndSettle();

    expect(app.address, RoutePaths.dashboard);
    await app.tapText('المزيد');
    expect(_menuEntries(tester), isNot(contains('تسجيل دفع')));
    await app.close();
  });

  // D-44: no button led to them, but the address did, for the owner and the manager.
  testWidgets('testing mode and the booking rules stay shut by their address too while booking is off', (tester) async {
    final app = DeskApp(tester, role: 'owner', features: _ptGym);
    await app.start();
    for (final page in [RoutePaths.testingMode, RoutePaths.sessionPolicies]) {
      await app.go(page);
      expect(app.address, RoutePaths.dashboard, reason: page);
    }
    await app.close();
  });

  testWidgets('the desk opens with no network on the switches it had last', (tester) async {
    final online = DeskApp(tester, features: {..._ptGym, FeatureFlagKeys.gymFinance});
    await online.open();
    await online.close();

    final offline = DeskApp(tester)..server.refusesGet(ApiEndpoints.featureFlagsMe, 503, 'DOWN');
    await offline.open();
    await offline.tapText('المزيد');

    expect(_menuEntries(tester), contains('تسجيل دفع'));
    expect(_menuEntries(tester), isNot(contains('الإعلانات')));
    expect(Hive.box<dynamic>(HiveFeatureFlagCache.boxName).isNotEmpty, isTrue);
    await offline.close();
  });
}
