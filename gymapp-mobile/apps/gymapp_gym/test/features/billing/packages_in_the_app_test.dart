import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/router.dart';
import 'package:gymapp_gym/features/billing/data/package_sheet_parser.dart';
import 'package:gymapp_gym/features/billing/data/package_sheet_reader.dart';
import 'package:gymapp_gym/features/billing/presentation/widgets/assign_package_sections.dart';

import '../../helpers/desk_app.dart';
import '../../helpers/gym_answers.dart';
import '../../integration/helpers/test_api_client.dart';

const _packages = ApiEndpoints.packageTemplates;

/// What the phone reads off a photo of a price sheet; null is a photo it cannot read.
class _Sheet implements PackageSheetReader {
  final List<ScannedPackage>? rows;
  const _Sheet(this.rows);

  @override
  Future<List<ScannedPackage>> read(String imagePath) async => rows ?? (throw StateError('blurred'));
}

const _tenAndTwenty = [
  ScannedPackage(name: '10 Sessions', sessions: 10, totalPrice: 1800.5, validityDays: 20),
  ScannedPackage(name: '20 Sessions', sessions: 20, totalPrice: 2700, validityDays: 40),
];

Finder _field(String key) => find.descendant(of: find.byKey(Key(key)), matching: find.byType(TextField));

extension on DeskApp {
  /// Fills the form of a new package.
  Future<void> fillPackage(WidgetTester tester, {String days = ''}) async {
    await tester.enterText(_field('package_form_name'), 'باقة ٢٠');
    await tester.enterText(_field('package_form_sessions'), '٢٠');
    await tester.enterText(_field('package_form_price'), '٣٠٠٠');
    await tester.enterText(_field('package_form_validity'), days);
  }

  Future<void> save() => tap(find.byKey(const Key('package_form_save')));

  /// Photographs the price sheet from [page], with its [button].
  Future<void> scan(
    List<ScannedPackage>? rows, {
    String page = RoutePaths.packageTemplates,
    Key button = const Key('packages_scan'),
  }) async {
    phoneParts
      ..add(packageSheetReaderProvider.overrideWithValue(_Sheet(rows)))
      ..add(sheetPhotoPickerProvider.overrideWithValue((_) async => '/tmp/sheet.jpg'));
    await open(page);
    await tap(find.byKey(button));
    await tap(find.byKey(const Key('scan_source_camera')));
  }

  Future<void> addScanned() => tap(find.byKey(const Key('scan_save')));

  List<Object?> get names => [for (final body in sent('POST', _packages)) body!['name']];
}

void main() {
  useDeskPhone();
  _formTests();
  _sellTests();
  _scanTests();
  _scannedRowTests();
}

void _formTests() {
  // Tapping beside the form while it was saving closed it; a refusal then was never shown
  // and the owner believed the package was added.
  testWidgets('a new package that was refused says so and keeps the form, also when tapped away while saving', (tester) async {
    final app = DeskApp(tester, role: 'owner')..server.refusesPost(_packages, 500, 'DOWN');
    await app.open(RoutePaths.packageTemplates);
    await app.tap(find.byKey(const Key('packages_add')));
    await app.fillPackage(tester);
    final post = app.hold();
    await app.save();
    expect(app.enabled(find.byKey(const Key('package_form_save'))), isFalse, reason: 'one press, one package');
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    post.release();
    await tester.pumpAndSettle();

    expect(find.text('حصلت مشكلة في السيرفر. جرّب تاني بعد شوية.'), findsOneWidget);
    expect(find.text('تم إنشاء الباقة'), findsNothing);
    app.server.api.adapter.instead(_packages).post('tpl-new');
    await app.messageGone();
    await app.save();
    expect(app.names, ['باقة ٢٠', 'باقة ٢٠']);
    expect(find.text('تم إنشاء الباقة'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    await app.close();
  });

  testWidgets('a package may be valid for one day up to two years', (tester) async {
    final app = DeskApp(tester, role: 'owner')..server.accepts(_packages);
    await app.open(RoutePaths.packageTemplates);
    for (final days in const ['1', '730', '731', 'شهر']) {
      await app.tap(find.byKey(const Key('packages_add')));
      await app.fillPackage(tester, days: days);
      await app.save();
      if (find.byType(AlertDialog).evaluate().isNotEmpty) {
        expect(find.text('مدة الصلاحية من 1 إلى 730 يوم'), findsOneWidget, reason: days);
        await app.tapText('إلغاء');
      }
      await app.messageGone();
    }
    expect(app.sent('POST', _packages).map((body) => body!['validityDays']), [1, 730]);
    await app.close();
  });

  testWidgets('the show/hide switch waits for its answer', (tester) async {
    final app = DeskApp(tester, role: 'owner')..server.acceptsPut('$_packages/tpl-1');
    await app.open(RoutePaths.packageTemplates);
    final put = app.hold('PUT');
    final visible = find.byKey(const Key('package_active_tpl-1'));
    await app.tap(visible);
    expect(app.enabled(visible), isFalse);
    put.release();
    await tester.pumpAndSettle();
    expect(app.enabled(visible), isTrue);
    await app.close();
  });
}

void _sellTests() {
  testWidgets('a package made in the middle of a sale is offered for that sale', (tester) async {
    final app = DeskApp(tester, role: 'manager')
      ..server.answersGet(_packages, <Object>[])
      ..server.accepts(_packages);
    await app.open('${RoutePaths.assignPackage}?memberId=$kMemberId');
    await app.tap(find.byKey(const ValueKey('create-package-template')));
    expect(find.text('لا توجد باقات'), findsOneWidget);
    await app.tap(find.byKey(const Key('packages_add')));
    await app.fillPackage(tester);
    app.server.api.adapter.instead(_packages).get([templateJson(app.words)]);
    await app.save();
    await app.back();

    expect(find.byType(TemplateCard), findsOneWidget);
    await app.close();
  });

  testWidgets('the picked package is the one marked and the one sold, after its name and price were confirmed', (tester) async {
    final app = DeskApp(tester)..server.accepts(ApiEndpoints.assignPackage);
    app.server.answersGet(_packages, [
      templateJson(app.words),
      {...templateJson(app.words), 'id': 'tpl-8', 'sessionCount': 8, 'totalPrice': 1300},
    ]);
    await app.open('${RoutePaths.assignPackage}?memberId=$kMemberId');
    await app.tap(find.byKey(const ValueKey('template-tpl-1')));
    await app.tap(find.byKey(const ValueKey('template-tpl-8')));
    expect({for (final card in tester.widgetList<TemplateCard>(find.byType(TemplateCard))) card.template.id: card.selected},
        {'tpl-1': false, 'tpl-8': true});
    await app.tap(find.byKey(const ValueKey('assign-package')));
    expect(find.text('8 حصص مع الكابتن ${_name('عمر سعيد')} للعضو ${_name('منى علي')} مقابل 1,300 ج.م.'), findsOneWidget);
    await app.tapText('رجوع');
    expect(app.server.writes, isEmpty);

    await app.tap(find.byKey(const ValueKey('assign-package')));
    await app.tapText('تأكيد');
    expect(app.server.lastSent, {'gymId': kGymId, 'memberId': kMemberId, 'trainerId': kCoachId, 'templateId': 'tpl-8'});
    expect(find.text('تم تعيين الباقة'), findsOneWidget);
    await app.close();
  });

  testWidgets('a refused sale says why and stays on the page', (tester) async {
    final app = DeskApp(tester)..server.refusesPost(ApiEndpoints.assignPackage, 403, 'FORBIDDEN');
    await app.open('${RoutePaths.assignPackage}?memberId=$kMemberId');
    await app.tap(find.byKey(const ValueKey('template-tpl-1')));
    await app.tap(find.byKey(const ValueKey('assign-package')));
    await app.tapText('تأكيد');

    expect(find.text('ليس لديك صلاحية لتنفيذ هذا الإجراء.'), findsOneWidget);
    expect(find.text('تم تعيين الباقة'), findsNothing);
    expect(app.address, RoutePaths.assignPackage);
    await app.close();
  });
}

String _name(String name) => '\u2068$name\u2069';

void _scanTests() {
  testWidgets('a photo that cannot be read says so, and the package can be typed instead', (tester) async {
    final app = DeskApp(tester, role: 'owner');
    await app.scan(null);

    expect(find.text('تعذر قراءة الصورة'), findsOneWidget);
    await app.tapText('أضف باقة بنفسك');
    expect(find.byKey(const Key('package_form_name')), findsOneWidget);
    await app.close();
  });

  testWidgets('a sheet scanned in the middle of a sale offers its packages for that sale', (tester) async {
    final app = DeskApp(tester, role: 'manager')
      ..server.answersGet(_packages, <Object>[])
      ..server.accepts(_packages);
    await app.scan(_tenAndTwenty, page: '${RoutePaths.assignPackage}?memberId=$kMemberId', button: const ValueKey('scan-package-sheet'));
    app.server.api.adapter.instead(_packages).get([templateJson(app.words)]);
    await app.addScanned();

    expect(app.address, RoutePaths.assignPackage);
    expect(find.byType(TemplateCard), findsOneWidget);
    await app.close();
  });

  testWidgets('an unticked row is not added; with none ticked there is nothing to press', (tester) async {
    final app = DeskApp(tester, role: 'owner')..server.accepts(_packages);
    await app.scan(_tenAndTwenty);
    expect(tester.widget<TextField>(_field('scan_price_0')).controller!.text, '1800.50');
    await app.tap(find.byKey(const Key('scan_include_0')));
    await app.tap(find.byKey(const Key('scan_include_1')));
    expect(app.enabled(find.byKey(const Key('scan_save'))), isFalse);
    await app.tap(find.byKey(const Key('scan_include_0')));
    await app.addScanned();

    expect(app.names, ['10 Sessions']);
    expect(app.address, RoutePaths.packageTemplates);
    await app.close();
  });

  // "20 يوم" typed over a misread number was dropped without a word: the package was added
  // with no end date.
}

void _scannedRowTests() {
  testWidgets('days that are not a number of days are not dropped: the row waits to be fixed', (tester) async {
    final app = DeskApp(tester, role: 'owner')..server.accepts(_packages);
    await app.scan(_tenAndTwenty);
    for (final days in const ['20 يوم', '0', '731']) {
      await tester.enterText(_field('scan_days_0'), days);
      await app.addScanned();
      expect(find.text('مدة الصلاحية من 1 إلى 730 يوم'), findsOneWidget, reason: days);
      await app.messageGone();
    }
    expect(app.server.writes, isEmpty);

    await tester.enterText(_field('scan_days_0'), '');
    await app.addScanned();
    expect(app.sent('POST', _packages).map((body) => body!['validityDays']), [null, 40]);
    await app.close();
  });

  testWidgets('a ticked row with no name or no sessions is not sent', (tester) async {
    final app = DeskApp(tester, role: 'owner')..server.accepts(_packages);
    await app.scan(_tenAndTwenty);
    for (final (field, value) in const [('scan_name_0', ' '), ('scan_sessions_0', '0')]) {
      final before = tester.widget<TextField>(_field(field)).controller!.text;
      await tester.enterText(_field(field), value);
      await app.addScanned();
      expect(find.text('كمّل الاسم وعدد الحصص والسعر للباقات المختارة'), findsOneWidget);
      await app.messageGone();
      await tester.enterText(_field(field), before);
    }
    expect(app.server.writes, isEmpty);
    await app.close();
  });

  // Leaving in the middle went on adding packages while the list behind did not show them.
  testWidgets('Back waits until the packages are added, and the list then shows them', (tester) async {
    final app = DeskApp(tester, role: 'owner')
      ..server.answersGet(_packages, <Object>[])
      ..server.accepts(_packages);
    await app.scan(_tenAndTwenty);
    final post = app.hold();
    await app.addScanned();
    expect(app.enabled(find.byKey(const Key('scan_save'))), isFalse);
    await app.back();
    expect(find.byKey(const Key('scan_save')), findsOneWidget);

    app.server.api.adapter.instead(_packages).get([templateJson(app.words)]);
    post.release();
    await tester.pumpAndSettle();
    expect(app.names, ['10 Sessions', '20 Sessions']);
    expect(find.byKey(const Key('scan_save')), findsNothing);
    expect(find.byKey(const Key('package_row_tpl-1')), findsOneWidget);
    await app.close();
  });
}
