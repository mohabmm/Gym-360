import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/features/settings/presentation/screens/amenities_screen.dart';
import 'package:gymapp_gym/features/settings/presentation/screens/gym_sections_screen.dart';
import 'package:gymapp_gym/features/settings/presentation/screens/seasonal_hours_screen.dart';
import 'package:gymapp_gym/features/settings/presentation/screens/session_policies_screen.dart';
import 'package:gymapp_gym/features/settings/presentation/screens/testing_mode_screen.dart';

import '../../helpers/desk_server.dart';
import '../../integration/helpers/test_api_client.dart';

final _gym = ApiEndpoints.gymById(kGym);
final _policy = ApiEndpoints.gymSessionPolicy(kGym);
final _sections = ApiEndpoints.gymSections(kGym);
final _seasons = ApiEndpoints.gymSeasonalHours(kGym);
final _testing = ApiEndpoints.gymTestingMode(kGym);

const _noPermission = 'ليس لديك صلاحية لتنفيذ هذا الإجراء.';

/// Ramadan as GymSeasonalHoursDto: the server adds the seconds.
const _ramadan = {
  'id': 'season-1',
  'name': 'رمضان',
  'startDate': '2027-02-08',
  'endDate': '2027-03-09',
  'isActive': true,
  'daySchedules': [
    {'dayOfWeek': 'Sunday', 'openTime': '13:00:00', 'closeTime': '02:00:00', 'isClosed': false},
  ],
};

DeskServer _server() => DeskServer()
  ..answersGet(_gym, {
    'id': kGymId,
    'name': 'First Gym',
    'address': {'street': 'التسعين', 'city': 'القاهرة', 'state': '', 'country': 'EG', 'zipCode': '', 'latitude': 30.02, 'longitude': 31.47},
    'contact': {'email': '', 'phone': '0100', 'website': null},
    'amenities': ['ساونا', 'جراج'],
  })
  ..answersGet(_policy, {'gymId': kGymId, 'cancellationWindowHours': 12, 'noshowThreshold': 2, 'noshowWindowDays': 45, 'noshowAction': 'NotifyTrainer'})
  ..answersGet(_sections, [
    {'id': 's-1', 'sectionType': 'Mens', 'name': null, 'isActive': true},
    {'id': 's-2', 'sectionType': 'Womens', 'name': null, 'isActive': false},
  ])
  ..answersGet(_seasons, [_ramadan])
  ..answersGet(_testing, {'enabled': false});

Future<void> _tap(WidgetTester tester, Finder button) async {
  await tester.tap(button);
  await tester.pumpAndSettle();
}

Future<void> _addPool(WidgetTester tester) async {
  await tester.enterText(find.byType(TextField), ' مسبح ');
  await _tap(tester, find.byIcon(Icons.add_circle));
}

Future<void> _savePolicies(WidgetTester tester) => _tap(tester, find.text('حفظ السياسات'));
Future<void> _openWomens(WidgetTester tester) => _tap(tester, find.text('نساء'));
Future<void> _deleteFirst(WidgetTester tester) => _tap(tester, find.byIcon(Icons.delete_outline).first);

/// A season is asked about first (D-8): it cannot be brought back.
Future<void> _deleteSeason(WidgetTester tester) async {
  await _deleteFirst(tester);
  await _tap(tester, find.byKey(const Key('season_delete_yes')));
}

/// The switch stops moving before the screen has read the new state back.
Future<void> _switchTesting(WidgetTester tester) async {
  await _tap(tester, find.byType(Switch));
  await tester.pump(const Duration(milliseconds: 1));
}

/// One save on one settings screen: what the desk does, and the body the API must get.
class _Save {
  final Widget screen;
  final String path;
  final Future<void> Function(WidgetTester) act;
  final Map<String, dynamic> body;

  const _Save(this.screen, this.path, this.act, this.body);
}

final _saves = {
  // UpdateGymEndpoint keeps whatever is left out, and replaces an address whole: sending the
  // address without its map point erased the point, and a gym with no email was refused.
  'adding an amenity sends the amenities and nothing else of the gym':
      _Save(const AmenitiesScreen(), _gym, _addPool, const {
    'amenities': ['ساونا', 'جراج', 'مسبح'],
  }),
  'removing an amenity sends the ones that stay and nothing else of the gym':
      _Save(const AmenitiesScreen(), _gym, _deleteFirst, const {
    'amenities': ['جراج'],
  }),
  "saving the session rules sends the gym's own numbers back": _Save(
    const SessionPoliciesScreen(),
    _policy,
    _savePolicies,
    const {'cancellationWindowHours': 12, 'noshowThreshold': 2, 'noshowWindowDays': 45, 'noshowAction': 'NotifyTrainer'},
  ),
  'opening the women section keeps the men section open': _Save(const GymSectionsScreen(), _sections, _openWomens, const {
    'sections': ['mens', 'womens'],
  }),
  'removing the only season sends an empty list':
      _Save(const SeasonalHoursScreen(), _seasons, _deleteSeason, const {'overrides': <Object>[]}),
  'the testing switch sends the new state': _Save(const TestingModeScreen(), _testing, _switchTesting, const {'enabled': true}),
};

void main() {
  for (final MapEntry(key: name, value: save) in _saves.entries) {
    _testSave(name, save);
  }
  _readingTests();
  _typingTests();
}

/// The testing switch is the one setting that is a POST.
bool _isPost(_Save save) => save.path == _testing;

void _testSave(String name, _Save save) {
  testWidgets(name, (tester) async {
    final server = _server();
    _isPost(save) ? server.accepts(save.path) : server.acceptsPut(save.path);
    await server.open(tester, save.screen, role: 'owner');
    await save.act(tester);

    expect(server.writes, ['${_isPost(save) ? 'POST' : 'PUT'} ${save.path}']);
    expect(server.lastSent, save.body);
    expect(server.reads.last, save.path, reason: 'the screen shows what the server has now');
  });

  testWidgets('$name; refused, the desk is told and nothing says it was saved', (tester) async {
    final server = _server();
    _isPost(save) ? server.refusesPost(save.path, 403, 'FORBIDDEN') : server.refusesPut(save.path, 403, 'FORBIDDEN');
    await server.open(tester, save.screen, role: 'owner');
    await save.act(tester);

    expect(find.text(_noPermission), findsOneWidget);
    expect(find.textContaining('تم '), findsNothing);
  });
}

void _readingTests() {
  testWidgets('only the sections that are open are switched on', (tester) async {
    await _server().open(tester, const GymSectionsScreen(), role: 'owner');

    final states = tester.widgetList<Switch>(find.byType(Switch)).map((s) => s.value);
    expect(states, [true, false, false], reason: 'men on, women closed, mixed never added');
  });

  testWidgets('a season shows its days and its hours, past midnight included', (tester) async {
    await _server().open(tester, const SeasonalHoursScreen(), role: 'owner');

    expect(find.text('رمضان'), findsOneWidget);
    expect(find.text('2027-02-08 - 2027-03-09 · 13:00 - 02:00'), findsOneWidget);
  });
}

void _typingTests() {
  testWidgets('a new season is added to the ones already there, open every day', (tester) async {
    final server = _server()..acceptsPut(_seasons);
    await server.open(tester, const SeasonalHoursScreen(), role: 'owner');
    await _tap(tester, find.byKey(const Key('seasonal_add')));
    await tester.enterText(find.byType(TextField), 'العيد');
    await _tap(tester, find.byKey(const Key('season_save')));

    final [first as Map, added as Map] = server.lastSent!['overrides'] as List;
    expect(first, {..._ramadan}..remove('id'));
    expect((added['name'], added['isActive']), ('العيد', true));
    final days = (added['daySchedules'] as List).cast<Map<String, dynamic>>();
    expect(days.map((d) => d['dayOfWeek']).toSet(), hasLength(7));
    expect(days.map((d) => (d['openTime'], d['closeTime'])).toSet(), {('09:00', '22:00')});
  });

  testWidgets('session rules typed on an Arabic keyboard are saved', (tester) async {
    final server = _server()..acceptsPut(_policy);
    await server.open(tester, const SessionPoliciesScreen(), role: 'owner');
    await tester.enterText(find.byType(TextField).first, '٢٤');
    await _tap(tester, find.text('تعليق الحجز'));
    await _savePolicies(tester);

    expect(server.lastSent, containsPair('cancellationWindowHours', 24));
    expect(server.lastSent, containsPair('noshowAction', 'SuspendBooking'));
    expect(find.text('تم حفظ السياسات'), findsOneWidget);
  });

  testWidgets('a cancellation window over a week is stopped before it is sent', (tester) async {
    final server = _server();
    await server.open(tester, const SessionPoliciesScreen(), role: 'owner');
    await tester.enterText(find.byType(TextField).first, '169');
    await _savePolicies(tester);

    expect(server.writes, isEmpty);
    expect(find.text('أدخل قيم صحيحة'), findsOneWidget);
  });
}
