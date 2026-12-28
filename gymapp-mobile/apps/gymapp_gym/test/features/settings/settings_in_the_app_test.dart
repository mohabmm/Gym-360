import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/router.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../helpers/desk_app.dart';
import '../../helpers/gym_answers.dart';
import '../../integration/helpers/test_api_client.dart';

final _seasons = ApiEndpoints.gymSeasonalHours(kGym);
final _sections = ApiEndpoints.gymSections(kGym);
final _policy = ApiEndpoints.gymSessionPolicy(kGym);
const _notifications = ApiEndpoints.notificationPreferences;

/// The settings page's rows, with the page each opens.
const _tiles = {
  'اسم الجيم ورقمه وعنوانه': RoutePaths.editGym,
  'العلامة التجارية': RoutePaths.branding,
  'مرافق الجيم': RoutePaths.amenities,
  'سياسات الحصص': RoutePaths.sessionPolicies,
  'أقسام الجيم': RoutePaths.gymSections,
  'ساعات موسمية': RoutePaths.seasonalHours,
  'إعدادات الإشعارات': RoutePaths.notificationSettings,
  'رقم PIN الكيوسك': RoutePaths.kioskPin,
  'وضع الاختبار': RoutePaths.testingMode,
};

Map<String, Object?> _season(String name) => {
      'id': 'season-$name',
      'name': name,
      'startDate': '2027-02-08',
      'endDate': '2027-03-09',
      'isActive': name != 'العيد',
      'daySchedules': const [
        {'dayOfWeek': 'Sunday', 'openTime': '13:00:00', 'closeTime': '02:00:00', 'isClosed': false},
        {'dayOfWeek': 'Friday', 'openTime': '15:00:00', 'closeTime': '01:00:00', 'isClosed': false},
      ],
    };

void main() {
  useDeskPhone();
  _lookTests();
  _gymDetailsTests();
  _addressTest();
  _tilesTests();
  _seasonTests();
  _newSeasonTests();
  _sectionTests();
  _amenityTests();
  _switchTests();
  _brandingTests();
}

void _lookTests() {
  // D-1: the desk app had no way to English or to a dark screen.
  testWidgets('the language and the look change at once and are kept for the next start', (tester) async {
    final app = DeskApp(tester);
    await app.open(RoutePaths.gymProfile);
    await app.tapText('غامق');
    expect(Theme.of(tester.element(find.byType(Scaffold).last)).brightness, Brightness.dark);

    await app.tapText('English');
    expect(find.text('Settings'), findsOneWidget);
    final kept = Hive.box<dynamic>(StorageKeys.settingsBox);
    expect((kept.get(StorageKeys.locale), kept.get(StorageKeys.themeMode)), ('en', 'dark'));
    await kept.delete(StorageKeys.themeMode);
    await app.close();
  });
}

void _gymDetailsTests() {
  final gym = ApiEndpoints.gymById(kGym);

  // D-10. The page sends back what it does not show, so saving a phone never wipes the website.
  testWidgets('the owner changes the phone and the street; the rest of the gym stays as it was', (tester) async {
    final app = DeskApp(tester, role: 'owner')..server.acceptsPut(gym);
    final kept = gymJson(app.words);
    app.server.answersGet(gym, {...kept, 'contact': {'phone': '0100', 'email': 'hello@gym.eg', 'website': 'https://gym.eg'}});
    await app.open(RoutePaths.gymProfile);
    await app.tapText('اسم الجيم ورقمه وعنوانه');
    await tester.enterText(find.byType(TextField).at(1), '٠١٢٢٢٢٢٢٢٢٢');
    await tester.enterText(find.byType(TextField).at(3), '12 شارع التسعين');
    await app.tapText('حفظ');

    expect(app.server.lastSent, {
      'name': kept['name'],
      'contact': {'phone': '01222222222', 'email': 'hello@gym.eg', 'website': 'https://gym.eg'},
      'address': {...kept['address'] as Map, 'street': '12 شارع التسعين'},
    });
    expect(app.address, RoutePaths.gymProfile);
    await app.close();
  });

  testWidgets('a refused change says why on the page, and reception has no such page', (tester) async {
    final app = DeskApp(tester, role: 'owner')..server.refusesPut(gym, 403, 'FORBIDDEN');
    await app.open(RoutePaths.editGym);
    await app.tapText('حفظ');
    expect(find.text('ليس لديك صلاحية لتنفيذ هذا الإجراء.'), findsOneWidget);
    expect(app.address, RoutePaths.editGym);
    await app.close();

    final desk = DeskApp(tester);
    await desk.open(RoutePaths.editGym);
    expect(desk.address, RoutePaths.dashboard);
    await desk.close();
  });
}

void _addressTest() {
  // Until somebody writes the gym's address the server keeps "TBD" for it.
  testWidgets('a new gym does not show a made-up address to its owner', (tester) async {
    final app = DeskApp(tester);
    app.server.answersGet(ApiEndpoints.gymById(kGym), {
      ...gymJson(app.words),
      'address': {'street': 'TBD', 'city': 'Cairo', 'state': 'Cairo', 'zipCode': '00000', 'country': 'EG'},
    });
    await app.open(RoutePaths.gymProfile);
    expect(find.text(app.words.gym), findsWidgets);
    expect(find.textContaining('TBD'), findsNothing);
    expect(find.byIcon(Icons.location_on), findsNothing);
    await app.close();
  });
}

void _tilesTests() {
  testWidgets('the owner has every setting, and each row opens its page; reception has only its own notifications', (tester) async {
    final app = DeskApp(tester, role: 'owner');
    await app.open(RoutePaths.gymProfile);
    for (final MapEntry(key: row, value: page) in _tiles.entries) {
      await app.tapText(row);
      expect(app.address, page, reason: row);
      await app.go(RoutePaths.gymProfile);
    }
    await app.close();

    final desk = DeskApp(tester);
    await desk.open(RoutePaths.gymProfile);
    expect(_tiles.keys.where((row) => find.text(row).evaluate().isNotEmpty), ['إعدادات الإشعارات']);
    await desk.close();
  });

  testWidgets('a gym without branding, booking and check-in does not see their settings', (tester) async {
    final app = DeskApp(tester, role: 'owner', features: const {});
    await app.open(RoutePaths.gymProfile);

    expect(_tiles.keys.where((row) => find.text(row).evaluate().isNotEmpty),
        ['اسم الجيم ورقمه وعنوانه', 'مرافق الجيم', 'أقسام الجيم', 'ساعات موسمية', 'إعدادات الإشعارات']);
    await app.close();
  });
}

void _seasonTests() {
  Finder deleteOf(String season) => find.descendant(of: find.widgetWithText(ListTile, season), matching: find.byType(IconButton));

  // The list is saved whole: a second change made on the list as it was brought back what
  // the first one had just removed.
  testWidgets('a removed season stays removed: nothing else can be changed until the list is read again', (tester) async {
    final app = DeskApp(tester, role: 'owner');
    app.server
      ..answersGet(_seasons, [_season('رمضان'), _season('العيد')])
      ..acceptsPut(_seasons);
    await app.open(RoutePaths.seasonalHours);
    final put = app.hold('PUT');
    await app.tap(deleteOf('رمضان'));
    await app.tapText('رجوع');
    expect(app.sent('PUT', _seasons), isEmpty, reason: 'asked first');
    await app.tap(deleteOf('رمضان'));
    await app.tap(find.byKey(const Key('season_delete_yes')));
    expect(app.enabled(deleteOf('العيد')), isFalse);
    expect(app.enabled(find.byKey(const Key('seasonal_add'))), isFalse);

    app.server.api.adapter.instead(_seasons).get([_season('العيد')]);
    put.release();
    await tester.pumpAndSettle();
    expect(find.text('رمضان'), findsNothing);
    await app.tap(deleteOf('العيد'));
    await app.tap(find.byKey(const Key('season_delete_yes')));

    final [first!, second!] = app.sent('PUT', _seasons);
    expect(first['overrides'], [_season('العيد')..remove('id')], reason: 'a season that is off stays off');
    expect(second['overrides'], isEmpty);
    await app.close();
  });
}

void _newSeasonTests() {
  Future<DeskApp> openForm(WidgetTester tester) async {
    final app = DeskApp(tester, role: 'owner');
    app.server
      ..answersGet(_seasons, <Object>[])
      ..acceptsPut(_seasons);
    await app.open(RoutePaths.seasonalHours);
    expect(find.text('لا توجد تعديلات موسمية'), findsOneWidget);
    await app.tap(find.byKey(const Key('seasonal_add')));
    return app;
  }

  /// Opens the date of [row] and picks day [day] of the month after the one it shows.
  Future<void> pickDay(DeskApp app, String row, String day, {bool nextMonth = false}) async {
    await app.tap(find.widgetWithText(ListTile, row));
    if (nextMonth) await app.tap(find.byIcon(Icons.chevron_right).last);
    await app.tap(find.descendant(of: find.byType(DatePickerDialog), matching: find.text(day)).last);
    await app.tapText('حسنًا');
  }

  String shown(WidgetTester tester, String row) =>
      (tester.widget<ListTile>(find.widgetWithText(ListTile, row)).trailing! as Text).data!;

  testWidgets('a season without a name is not added', (tester) async {
    final app = await openForm(tester);
    await app.tap(find.byKey(const Key('season_save')));
    expect(find.text('اكتب اسم الموسم'), findsOneWidget);
    expect(find.byType(AlertDialog), findsOneWidget);
    await app.tapText('إلغاء');
    expect(app.server.writes, isEmpty);
    await app.close();
  });

  testWidgets('a season never ends before it starts, and is saved with the days picked', (tester) async {
    final app = await openForm(tester);
    await pickDay(app, 'من', '15', nextMonth: true);
    await pickDay(app, 'إلى', '20');
    await pickDay(app, 'من', '25');
    expect(shown(tester, 'إلى'), shown(tester, 'من'), reason: 'the end follows a later start');
    await pickDay(app, 'إلى', '1');
    expect(shown(tester, 'إلى'), shown(tester, 'من'), reason: 'an end before the start is the start');

    await pickDay(app, 'إلى', '28');
    await tester.enterText(find.byType(TextField), ' العيد ');
    final days = (shown(tester, 'من'), shown(tester, 'إلى'));
    expect((days.$1.substring(8), days.$2.substring(8)), ('25', '28'));
    await app.tap(find.byKey(const Key('season_save')));

    final added = (app.sent('PUT', _seasons).single!['overrides'] as List).single as Map;
    expect((added['startDate'], added['endDate']), days);
    expect((added['name'], added['isActive']), ('العيد', true));
    expect(find.byType(AlertDialog), findsNothing);
    await app.close();
  });

  testWidgets('the opening and closing times picked are the ones saved', (tester) async {
    final app = await openForm(tester);
    for (final (row, time) in const [('وقت الفتح', ['7', '30']), ('وقت الإغلاق', ['11', '45'])]) {
      await app.tap(find.widgetWithText(ListTile, row));
      await app.tap(find.byIcon(Icons.keyboard_outlined));
      final fields = find.descendant(of: find.byType(TimePickerDialog), matching: find.byType(TextField));
      await tester.enterText(fields.at(0), time[0]);
      await tester.enterText(fields.at(1), time[1]);
      await app.tapText('حسنًا');
    }
    await tester.enterText(find.byType(TextField), 'رمضان');
    await app.tap(find.byKey(const Key('season_save')));

    final added = (app.sent('PUT', _seasons).single!['overrides'] as List).single as Map;
    expect({for (final day in added['daySchedules'] as List) ((day as Map)['openTime'], day['closeTime'])}, {('07:30', '23:45')});
    await app.close();
  });
}

void _sectionTests() {
  // Both switches sent the sections as they were when the page loaded: the second save
  // closed the section the first one had just opened.
  testWidgets('two sections switched one after the other are both kept', (tester) async {
    final app = DeskApp(tester, role: 'owner');
    app.server
      ..answersGet(_sections, [{'id': 's-1', 'sectionType': 'Mens', 'isActive': true}])
      ..acceptsPut(_sections);
    await app.open(RoutePaths.gymSections);
    final put = app.hold('PUT');
    await app.tapText('نساء');
    await app.tapText('مختلط');
    expect(app.server.writes, isEmpty, reason: 'held: only the first is on its way');

    app.server.api.adapter.instead(_sections).get([
      for (final type in ['Mens', 'Womens']) {'id': type, 'sectionType': type, 'isActive': true},
    ]);
    put.release();
    await tester.pumpAndSettle();
    await app.tapText('رجال');

    expect(app.sent('PUT', _sections), [
      {'sections': ['mens', 'womens']},
      {'sections': ['womens']},
    ]);
    await app.close();
  });
}

void _amenityTests() {
  final gym = ApiEndpoints.gymById(kGym);
  Future<DeskApp> page(WidgetTester tester, List<String> now) async {
    final app = DeskApp(tester, role: 'owner');
    app.server
      ..answersGet(gym, {...gymJson(app.words), 'amenities': now})
      ..acceptsPut(gym);
    await app.open(RoutePaths.amenities);
    return app;
  }

  // The page's own example is «مسبح، ساونا...», and that was saved as one thing.
  testWidgets('several amenities typed with a comma, the Arabic one too, are saved one by one', (tester) async {
    final app = await page(tester, ['جراج']);
    await tester.enterText(find.byType(TextFormField), 'مسبح، ساونا , جراج،');
    await app.tap(find.byIcon(Icons.add_circle));
    expect(app.sent('PUT', gym), [
      {'amenities': ['جراج', 'مسبح', 'ساونا']},
    ]);
    await app.close();
  });

  testWidgets('two amenities removed one after the other both stay removed', (tester) async {
    final app = await page(tester, ['جراج', 'مسبح', 'ساونا']);
    final put = app.hold('PUT');
    await app.tap(find.byIcon(Icons.delete_outline).first);
    await app.tap(find.byIcon(Icons.delete_outline).last);
    app.server.api.adapter.instead(gym).get({...gymJson(app.words), 'amenities': ['مسبح', 'ساونا']});
    put.release();
    await tester.pumpAndSettle();
    await app.tap(find.byIcon(Icons.delete_outline).last);

    expect(app.sent('PUT', gym), [
      {'amenities': ['مسبح', 'ساونا']},
      {'amenities': ['مسبح']},
    ]);
    await app.close();
  });
}

void _switchTests() {
  testWidgets('after a page of settings that did not load, "try again" shows the real switches', (tester) async {
    final app = DeskApp(tester, role: 'owner')..server.refusesGet(_notifications, 503, 'DOWN');
    await app.open(RoutePaths.notificationSettings);
    expect(find.byType(Switch), findsNothing);

    app.server.api.adapter.instead(_notifications).get({
      'preferences': [
        for (final (type, on) in [('General', false), ('PaymentReceived', true), ('PackageLow', false), ('Announcement', true)])
          {'notificationType': type, 'pushEnabled': on, 'inAppEnabled': on},
      ],
    });
    await app.tapText('إعادة المحاولة');
    expect(tester.widgetList<Switch>(find.byType(Switch)).map((s) => s.value), [false, true, false, true]);

    app.server.acceptsPut(_notifications);
    await app.tapText('حفظ الإعدادات');
    expect(app.server.lastSent, containsPair('gymId', kGymId));
    await app.close();
  });

  testWidgets('"cancel any time" and a full week are allowed; no no-shows or no days are not', (tester) async {
    final app = DeskApp(tester, role: 'owner')..server.acceptsPut(_policy);
    await app.open(RoutePaths.sessionPolicies);
    Future<void> save(int field, String value) async {
      await tester.enterText(find.byType(TextField).at(field), value);
      await app.tapText('حفظ السياسات');
      await app.messageGone();
    }

    await save(0, '0');
    await save(0, '168');
    expect(app.sent('PUT', _policy).map((body) => body!['cancellationWindowHours']), [0, 168]);
    await save(1, '0');
    await save(1, '3');
    await save(2, '0');
    expect(app.sent('PUT', _policy), hasLength(3), reason: 'the zeros were stopped');
    await app.close();
  });
}

void _brandingTests() {
  final branding = ApiEndpoints.gymBranding(kGym);

  testWidgets('colours changed on the web reach the desk the next time it opens, and stay with no network', (tester) async {
    final first = DeskApp(tester, role: 'owner');
    await first.open(RoutePaths.branding);
    expect(find.text('#C41E3A'), findsOneWidget);
    await first.close();

    final changed = DeskApp(tester, role: 'owner')
      ..server.answersGet(branding, {'logoUrl': null, 'primaryColor': '#0B6E4F', 'secondaryColor': '#1A1A1A'});
    await changed.open(RoutePaths.branding);
    expect(find.text('#0B6E4F'), findsOneWidget);
    await changed.close();

    final offline = DeskApp(tester, role: 'owner')..server.refusesGet(branding, 503, 'DOWN');
    await offline.open(RoutePaths.branding);
    expect(find.text('#0B6E4F'), findsOneWidget);
    await offline.close();
  });

  testWidgets('an empty logo address changes nothing', (tester) async {
    final app = DeskApp(tester, role: 'owner')..server.acceptsPut(branding);
    await app.open(RoutePaths.branding);
    for (final answer in ['إلغاء', 'حفظ']) {
      await app.tapText('تحديث الشعار');
      await app.tapText(answer);
    }
    expect(app.server.writes, isEmpty);
    await app.close();
  });
}
