import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/providers.dart';
import 'package:gymapp_gym/features/billing/data/package_sheet_parser.dart';
import 'package:gymapp_gym/features/billing/data/package_sheet_reader.dart';
import 'package:gymapp_gym/features/billing/presentation/providers/billing_provider.dart';
import 'package:gymapp_gym/features/billing/presentation/screens/package_templates_screen.dart';
import 'package:image_picker/image_picker.dart';

import '../../integration/helpers/test_api_client.dart';

class _FakeReader implements PackageSheetReader {
  final List<ScannedPackage> rows;
  String? readPath;
  _FakeReader(this.rows);

  @override
  Future<List<ScannedPackage>> read(String imagePath) async {
    readPath = imagePath;
    return rows;
  }
}

const _firstGymSheet = [
  ScannedPackage(name: '10 Sessions', sessions: 10, totalPrice: 1800, validityDays: 20),
  ScannedPackage(name: '20 Sessions', sessions: 20, totalPrice: 2700, validityDays: 40),
  ScannedPackage(name: '30 Sessions', sessions: 30, totalPrice: 3650),
];

const _existingTen = SessionPackageTemplateModel(
  id: 'tpl-10', gymId: 'gym-1', name: '10 sessions', sessionCount: 10, totalPrice: 1500, currency: 'EGP');

/// The one package name the fake server says no to.
const _refused = 'Refused 30';

Future<(TestApiClient, _FakeReader, List<ImageSource>)> _pump(
  WidgetTester tester, {
  List<ScannedPackage> rows = _firstGymSheet,
  List<SessionPackageTemplateModel> existing = const [_existingTen],
  bool onWebLink = false,
}) async {
  final t = buildTestApiClient();
  t.adapter.onPost(
    ApiEndpoints.packageTemplates,
    respond: (r) => r.bodyAsMap!['name'] == _refused ? t.adapter.error(500) : t.adapter.created('tpl-new'),
  );
  final reader = _FakeReader(rows);
  final sources = <ImageSource>[];
  tester.view.physicalSize = const Size(1200, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      apiClientProvider.overrideWithValue(t.apiClient),
      currentGymIdProvider.overrideWithValue('gym-1'),
      isFeatureEnabledProvider.overrideWith((ref, key) => const {FeatureFlagKeys.ptPackageScan, FeatureFlagKeys.ptAutoExpiry}.contains(key)),
      managedPackageTemplatesProvider.overrideWith((ref) async => existing),
      packageSheetReaderProvider.overrideWithValue(reader),
      if (onWebLink) sheetScanSupportedProvider.overrideWithValue(false),
      sheetPhotoPickerProvider.overrideWithValue((source) async {
        sources.add(source);
        return '/tmp/sheet.jpg';
      }),
    ],
    child: MaterialApp(
      locale: const Locale('en'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const PackageTemplatesScreen(),
    ),
  ));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('packages_scan')));
  await tester.pumpAndSettle();
  if (onWebLink) return (t, reader, sources);
  await tester.tap(find.byKey(const Key('scan_source_gallery')));
  await tester.pumpAndSettle();
  return (t, reader, sources);
}

Finder _field(String key) => find.descendant(of: find.byKey(Key(key)), matching: find.byType(TextField));

void main() {
  /// The text reader exists only in the phone app: on the web link the scan asked for a photo
  /// and then always failed with "couldn't read the photo".
  testWidgets('on the web link, scan says it works in the phone app and asks for no photo', (tester) async {
    final (_, reader, sources) = await _pump(tester, onWebLink: true);

    expect(find.byKey(const Key('scan_phone_app_only')), findsOneWidget);
    expect(find.textContaining('Gym 360 phone app only'), findsOneWidget);
    expect(find.byKey(const Key('scan_source_gallery')), findsNothing);

    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('packages_scan')), findsOneWidget, reason: 'back on Package Templates, where a package can be added by hand');
    expect(sources, isEmpty);
    expect(reader.readPath, isNull);
  });

  testWidgets('scan → rows read off the sheet; a size the gym already sells starts unticked', (tester) async {
    final (_, reader, sources) = await _pump(tester);

    expect(sources, [ImageSource.gallery]);
    expect(reader.readPath, '/tmp/sheet.jpg');
    expect(tester.widget<TextField>(_field('scan_name_1')).controller!.text, '20 Sessions');
    expect(tester.widget<TextField>(_field('scan_price_1')).controller!.text, '2700');
    expect(tester.widget<TextField>(_field('scan_days_1')).controller!.text, '40');
    expect(tester.widget<Checkbox>(find.byKey(const Key('scan_include_0'))).value, isFalse);
    expect(find.byKey(const Key('scan_duplicate_0')), findsOneWidget);
    expect(tester.widget<Checkbox>(find.byKey(const Key('scan_include_1'))).value, isTrue);
    expect(find.text('Add 2 packages'), findsOneWidget);
  });

  testWidgets('fix a misread price, add → one POST per ticked row with total ÷ sessions and validity', (tester) async {
    final (t, _, _) = await _pump(tester);

    await tester.enterText(_field('scan_price_2'), '3,600');
    await tester.tap(find.byKey(const Key('scan_save')));
    await tester.pumpAndSettle();

    final posts = t.adapter.recorded.where((r) => r.method == 'POST').map((r) => r.body as Map).toList();
    expect(posts.map((b) => (b['name'], b['sessionCount'], b['pricePerSession'], b['validityDays'])), [
      ('20 Sessions', 20, 135, 40),
      ('30 Sessions', 30, 120, null),
    ]);
    expect(posts.map((b) => b['totalPrice']), [2700, 3600]);
    expect(posts.every((b) => b['gymId'] == 'gym-1'), isTrue);
    expect(find.text('2 packages added'), findsOneWidget);
    expect(find.byKey(const Key('scan_save')), findsNothing, reason: 'back on Package Templates');
  });

  group('what can go wrong', _whatCanGoWrongTests);
}

void _whatCanGoWrongTests() {
  testWidgets('one package refused: the desk is told which, and trying again does not add the saved one twice', (tester) async {
    final (t, _, _) = await _pump(tester);
    await tester.enterText(_field('scan_name_2'), _refused);
    await tester.enterText(_field('scan_price_2'), '3600');
    await tester.tap(find.byKey(const Key('scan_save')));
    await tester.pumpAndSettle();

    expect(find.textContaining('1 added, failed:\n$_refused'), findsOneWidget);
    expect([for (final i in [1, 2]) tester.widget<Checkbox>(find.byKey(Key('scan_include_$i'))).value], [false, true]);

    await tester.tap(find.byKey(const Key('scan_save')));
    await tester.pumpAndSettle();
    final sent = t.adapter.recorded.where((r) => r.method == 'POST').map((r) => (r.body as Map)['name']);
    expect(sent, ['20 Sessions', _refused, _refused]);
  });

  testWidgets('a ticked row with no price is not sent; staff are told to fill it in', (tester) async {
    final (t, _, _) = await _pump(tester, existing: const []);

    await tester.enterText(_field('scan_price_0'), '');
    await tester.pump();
    expect(find.text('Required'), findsOneWidget);
    await tester.tap(find.byKey(const Key('scan_save')));
    await tester.pumpAndSettle();

    expect(t.adapter.recorded.where((r) => r.method == 'POST'), isEmpty);
    expect(find.textContaining('Fill in name, sessions and price'), findsOneWidget);
  });

  testWidgets('nothing read → explained, and the package can be added by hand', (tester) async {
    await _pump(tester, rows: const []);

    expect(find.text('No packages found in the photo'), findsOneWidget);
    // D-6: an Arabic sheet was photographed again and again, and nothing said it cannot be read.
    expect(find.textContaining('printed in English only'), findsOneWidget);
    await tester.tap(find.text('Add manually'));
    await tester.pumpAndSettle();
    expect(find.text('New Package'), findsOneWidget);
  });

  testWidgets('nothing read → another photo can be tried from the same page', (tester) async {
    final (_, _, sources) = await _pump(tester, rows: const []);
    await tester.tap(find.text('Try another photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('scan_source_camera')));
    await tester.pumpAndSettle();
    expect(sources, [ImageSource.gallery, ImageSource.camera]);
  });
}
