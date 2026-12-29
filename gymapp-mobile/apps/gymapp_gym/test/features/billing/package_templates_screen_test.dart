import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/providers.dart';
import 'package:gymapp_gym/features/billing/presentation/providers/billing_provider.dart';
import 'package:gymapp_gym/features/billing/presentation/screens/package_templates_screen.dart';

import '../../integration/helpers/test_api_client.dart';

const _twelve = SessionPackageTemplateModel(
  id: 'tpl-12',
  gymId: 'gym-1',
  name: '12 sessions',
  sessionCount: 12,
  totalPrice: 1800,
  currency: 'EGP',
);
const _hidden = SessionPackageTemplateModel(
  id: 'tpl-old',
  gymId: 'gym-1',
  name: 'Old 8',
  sessionCount: 8,
  totalPrice: 1000,
  currency: 'EGP',
  isActive: false,
);

Future<TestApiClient> _pump(
  WidgetTester tester, {
  List<SessionPackageTemplateModel> packages = const [_twelve, _hidden],
}) async {
  final t = buildTestApiClient();
  t.adapter.onPut('${ApiEndpoints.packageTemplates}/tpl-12', respond: (_) => t.adapter.noContent());
  t.adapter.onPut('${ApiEndpoints.packageTemplates}/tpl-old', respond: (_) => t.adapter.noContent());
  t.adapter.onPost(ApiEndpoints.packageTemplates, respond: (_) => t.adapter.created('tpl-new'));
  tester.view.physicalSize = const Size(1200, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      apiClientProvider.overrideWithValue(t.apiClient),
      currentGymIdProvider.overrideWithValue('gym-1'),
      isFeatureEnabledProvider.overrideWith((ref, key) => key == FeatureFlagKeys.ptAutoExpiry),
      managedPackageTemplatesProvider.overrideWith((ref) async => packages),
    ],
    child: MaterialApp(
      locale: const Locale('en'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const PackageTemplatesScreen(),
    ),
  ));
  await tester.pumpAndSettle();
  return t;
}

void main() {
  _listTests();
  _newPackageTests();
  _validityTests();
}

/// The text field inside the form row with [key].
Finder _field(String key) => find.descendant(of: find.byKey(Key(key)), matching: find.byType(TextField));

void _listTests() {
  testWidgets('hidden packages are listed and labelled; active ones are not', (tester) async {
    await _pump(tester);
    expect(find.text('12 sessions'), findsOneWidget);
    expect(find.text('Old 8'), findsOneWidget);
    expect(find.byKey(const Key('package_hidden_tpl-old')), findsOneWidget);
    expect(find.byKey(const Key('package_hidden_tpl-12')), findsNothing);
  });

  testWidgets('tap a package → form prefilled → save sends PUT with per-session price', (tester) async {
    final t = await _pump(tester);
    await tester.tap(find.byKey(const Key('package_row_tpl-12')));
    await tester.pumpAndSettle();

    expect(find.text('Edit Package'), findsOneWidget);
    expect(find.widgetWithText(TextField, '1800'), findsOneWidget);
    expect(find.widgetWithText(TextField, '12'), findsOneWidget);

    await tester.enterText(_field('package_form_price'), '2400');
    await tester.pump();
    expect(find.textContaining('per session'), findsOneWidget);

    await tester.tap(find.byKey(const Key('package_form_save')));
    await tester.pumpAndSettle();

    final put = t.requestWhere(method: 'PUT', path: '${ApiEndpoints.packageTemplates}/tpl-12');
    final body = put.body as Map;
    expect(body['sessionCount'], 12);
    expect(body['pricePerSession'], 200);
    expect(body['name'], '12 sessions');
    expect(find.text('Edit Package'), findsNothing);
  });

  testWidgets('switch on a hidden package sends isActive=true', (tester) async {
    final t = await _pump(tester);
    await tester.tap(find.byKey(const Key('package_active_tpl-old')));
    await tester.pumpAndSettle();
    final put = t.requestWhere(method: 'PUT', path: '${ApiEndpoints.packageTemplates}/tpl-old');
    expect((put.body as Map)['isActive'], true);
  });
}

/// The Add form: what it creates, and the optional "valid for" days.
void _newPackageTests() {
  testWidgets('add creates with gymId and per-session price', (tester) async {
    final t = await _pump(tester);
    await tester.tap(find.byKey(const Key('packages_add')));
    await tester.pumpAndSettle();
    await tester.enterText(_field('package_form_name'), '20 sessions');
    await tester.enterText(_field('package_form_sessions'), '٢٠');
    await tester.enterText(_field('package_form_price'), '3,000');
    await tester.tap(find.byKey(const Key('package_form_save')));
    await tester.pumpAndSettle();
    final post = t.requestWhere(method: 'POST', path: ApiEndpoints.packageTemplates);
    final body = post.body as Map;
    expect(body['gymId'], 'gym-1');
    expect(body['sessionCount'], 20);
    expect(body['pricePerSession'], 150);
    expect(body.containsKey('clearValidity'), isFalse, reason: 'a new package has no validity to remove');
  });

  testWidgets('two taps in the same instant add one package, and the list stays on the screen', (tester) async {
    final t = await _pump(tester);
    await tester.tap(find.byKey(const Key('packages_add')));
    await tester.pumpAndSettle();
    await tester.enterText(_field('package_form_name'), '20 sessions');
    await tester.enterText(_field('package_form_sessions'), '20');
    await tester.enterText(_field('package_form_price'), '3000');
    await tester.tap(find.byKey(const Key('package_form_save')));
    await tester.tap(find.byKey(const Key('package_form_save')));
    await tester.pumpAndSettle();

    expect(t.adapter.recorded.where((r) => r.method == 'POST' && r.path == ApiEndpoints.packageTemplates), hasLength(1));
    expect(find.byKey(const Key('packages_add')), findsOneWidget);
  });

  testWidgets('valid-for days is optional, sent when typed, and checked', (tester) async {
    final t = await _pump(tester);
    await tester.tap(find.byKey(const Key('packages_add')));
    await tester.pumpAndSettle();
    await tester.enterText(_field('package_form_name'), '10 Sessions');
    await tester.enterText(_field('package_form_sessions'), '10');
    await tester.enterText(_field('package_form_price'), '1800');
    await tester.enterText(_field('package_form_validity'), '0');
    await tester.tap(find.byKey(const Key('package_form_save')));
    await tester.pumpAndSettle();
    expect(find.text('Valid days must be 1 to 730'), findsOneWidget);
    expect(t.adapter.recorded.where((r) => r.method == 'POST'), isEmpty);

    await tester.enterText(_field('package_form_validity'), '٢٠');
    await tester.tap(find.byKey(const Key('package_form_save')));
    await tester.pumpAndSettle();
    final body = t.requestWhere(method: 'POST', path: ApiEndpoints.packageTemplates).body as Map;
    expect(body['validityDays'], 20);
  });

  testWidgets('without pt.package_scan there is no scan button', (tester) async {
    await _pump(tester);
    expect(find.byKey(const Key('packages_scan')), findsNothing);
  });
}

/// A validity once set could not be taken off: an emptied field sent nothing, which the
/// server reads as "no change".
const _validityEdits = <String, (String, Map<String, Object>)>{
  'emptied: the save asks the server to remove the validity': ('', {'clearValidity': true}),
  'changed: the save sends the new days and no removal': ('٦٠', {'validityDays': 60}),
};

/// A package that already has a validity: on its row, and edited in the form.
void _validityTests() {
  for (final edit in _validityEdits.entries) {
    testWidgets('editing a package with a validity, ${edit.key}', (tester) async {
      final (typed, sent) = edit.value;
      final t = await _pump(tester, packages: [_twelve.copyWith(validityDays: 40)]);
      await tester.tap(find.byKey(const Key('package_row_tpl-12')));
      await tester.pumpAndSettle();
      final validity = _field('package_form_validity');
      expect(tester.widget<TextField>(validity).controller!.text, '40');

      await tester.enterText(validity, typed);
      await tester.tap(find.byKey(const Key('package_form_save')));
      await tester.pumpAndSettle();

      final body = t.requestWhere(method: 'PUT', path: '${ApiEndpoints.packageTemplates}/tpl-12').body as Map;
      expect({for (final key in const ['validityDays', 'clearValidity']) if (body.containsKey(key)) key: body[key]}, sent);
    });
  }

  testWidgets('a package with a validity shows it on its row', (tester) async {
    final t = buildTestApiClient();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(t.apiClient),
        currentGymIdProvider.overrideWithValue('gym-1'),
        isFeatureEnabledProvider.overrideWith((ref, key) => key == FeatureFlagKeys.ptAutoExpiry),
        managedPackageTemplatesProvider.overrideWith((ref) async => [_twelve.copyWith(validityDays: 40)]),
      ],
      child: const MaterialApp(locale: Locale('en'), home: PackageTemplatesScreen()),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('valid 40 days'), findsOneWidget);
  });
}
