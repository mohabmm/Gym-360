import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/features/billing/presentation/screens/package_templates_screen.dart';

import '../../helpers/desk_server.dart';

final _path = '${ApiEndpoints.packageTemplates}/tpl-1';

/// The packages page against a server that keeps what it is told, as the real one does.
class _Shop {
  final DeskServer server = DeskServer();
  Map<String, dynamic> package = {
    'id': 'tpl-1',
    'gymId': 'gym-1',
    'name': '12 sessions',
    'sessionCount': 12,
    'totalPrice': 1800,
    'pricePerSession': 150,
    'currency': 'EGP',
    'isActive': true,
  };

  Future<void> open(WidgetTester tester, {int status = 200}) async {
    final adapter = server.api.adapter;
    adapter.onGet(ApiEndpoints.packageTemplates, respond: (_) => adapter.ok([package]));
    adapter.onPut(_path, respond: (request) {
      if (status >= 300) return adapter.error(status, message: 'NullReferenceException');
      package = {...package, ...request.bodyAsMap!};
      return adapter.noContent();
    });
    await server.open(tester, const PackageTemplatesScreen(), role: 'owner');
  }
}

/// The text field inside the form row with [key].
Finder _field(String key) => find.descendant(of: find.byKey(Key(key)), matching: find.byType(TextField));

void main() {
  // D-2: the reason stood at the bottom of the page under the window, dark and half covered.
  testWidgets('a refused save says why inside the window, and what was typed stays', (tester) async {
    await _Shop().open(tester, status: 500);
    await tester.tap(find.byKey(const Key('package_row_tpl-1')));
    await tester.pumpAndSettle();
    await tester.enterText(_field('package_form_price'), '2000');
    await tester.tap(find.byKey(const Key('package_form_save')));
    await tester.pumpAndSettle();

    expect(find.descendant(of: find.byType(AlertDialog), matching: find.textContaining('حصلت مشكلة في السيرفر')), findsOneWidget);
    expect(tester.widget<TextField>(_field('package_form_price')).controller!.text, '2000');
  });
  _removingTests();
  _priceTests();
}

void _removingTests() {
  // D-3.
  testWidgets('a package nobody bought can be deleted, after one question', (tester) async {
    final shop = _Shop();
    shop.server.api.adapter.onDelete(_path, respond: (_) => shop.server.api.adapter.noContent());
    await shop.open(tester);
    await tester.tap(find.byKey(const Key('package_row_tpl-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('package_form_delete')));
    await tester.pumpAndSettle();
    expect(shop.server.writes, isEmpty);
    await tester.tap(find.byKey(const Key('package_delete_yes')));
    await tester.pumpAndSettle();

    expect(shop.server.writes, ['DELETE $_path']);
    expect(find.text('اتمسحت الباقة'), findsOneWidget);
  });

  testWidgets('a package that was sold is not deleted, and the window says to hide it', (tester) async {
    final shop = _Shop();
    shop.server.api.adapter.onDelete(_path,
        respond: (_) => shop.server.api.adapter.error(409, code: 'Billing.TemplateSold.Conflict', message: 'sold'));
    await shop.open(tester);
    await tester.tap(find.byKey(const Key('package_row_tpl-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('package_form_delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('package_delete_yes')));
    await tester.pumpAndSettle();

    expect(find.descendant(of: find.byType(AlertDialog), matching: find.textContaining('تقدر تخفيها')), findsOneWidget);
  });

  testWidgets('hiding a package takes it off sale: the row says hidden and the desk is told', (tester) async {
    final shop = _Shop();
    await shop.open(tester);
    expect(find.text('باقة 12 حصة'), findsOneWidget);

    await tester.tap(find.byKey(const Key('package_active_tpl-1')));
    await tester.pumpAndSettle();

    expect(shop.package['isActive'], isFalse);
    expect(find.text('الباقة مخفية عن الأعضاء'), findsOneWidget);
    expect(find.text('مخفية عن الأعضاء'), findsOneWidget);
    expect(tester.widget<Switch>(find.byKey(const Key('package_active_tpl-1'))).onChanged, isNotNull);
  });

  testWidgets('a package that could not be hidden stays on sale, and the desk reads why in Arabic', (tester) async {
    await _Shop().open(tester, status: 500);

    await tester.tap(find.byKey(const Key('package_active_tpl-1')));
    await tester.pumpAndSettle();

    expect(find.text('حصلت مشكلة في السيرفر. جرّب تاني بعد شوية.'), findsOneWidget);
    expect(tester.widget<Switch>(find.byKey(const Key('package_active_tpl-1'))).value, isTrue);
  });
}

void _priceTests() {
  // D-22: «صالحة 30 يوم» was asked for and shown while nothing ever ended a package by its date.
  testWidgets('while packages do not end by date, days are neither shown nor asked for, and the kept ones stay', (tester) async {
    final shop = _Shop();
    shop.package['validityDays'] = 30;
    await shop.open(tester);
    expect(find.textContaining('صالحة'), findsNothing);
    await tester.tap(find.byKey(const Key('package_row_tpl-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('package_form_validity')), findsNothing);
    await tester.tap(find.byKey(const Key('package_form_save')));
    await tester.pumpAndSettle();
    expect(shop.server.lastSent!.keys, isNot(anyOf(contains('validityDays'), contains('clearValidity'))));
  });

  // D-7: 1800.50 was shown as 1,801.
  testWidgets('a price with piasters is shown as it is', (tester) async {
    final shop = _Shop();
    shop.package['totalPrice'] = 1800.5;
    await shop.open(tester);
    expect(find.text('1,800.50 ج.م'), findsOneWidget);
  });

  testWidgets('a new price shows on the list as soon as it is saved', (tester) async {
    await _Shop().open(tester);
    expect(find.text('1,800 ج.م'), findsOneWidget);

    await tester.tap(find.byKey(const Key('package_row_tpl-1')));
    await tester.pumpAndSettle();
    await tester.enterText(_field('package_form_price'), '٢٤٠٠');
    await tester.pump();
    expect(find.text('12 حصة · 200 ج.م للحصة'), findsOneWidget, reason: 'the price of one session, before saving');
    await tester.tap(find.byKey(const Key('package_form_save')));
    await tester.pumpAndSettle();

    expect(find.text('2,400 ج.م'), findsOneWidget);
    expect(find.text('تم حفظ الباقة'), findsOneWidget);
  });

  const wrong = {
    'no name': ('', '12', '1800', 'اكتب اسم الباقة'),
    'no sessions': ('باقة', '0', '1800', 'عدد الحصص لازم يكون أكبر من صفر'),
    'a free package': ('باقة', '12', '0', 'السعر لازم يكون أكبر من صفر'),
  };
  for (final MapEntry(key: what, value: (name, sessions, price, message)) in wrong.entries) {
    testWidgets('a package with $what is not saved', (tester) async {
      final shop = _Shop();
      await shop.open(tester);
      await tester.tap(find.byKey(const Key('package_row_tpl-1')));
      await tester.pumpAndSettle();
      await tester.enterText(_field('package_form_name'), name);
      await tester.enterText(_field('package_form_sessions'), sessions);
      await tester.enterText(_field('package_form_price'), price);
      await tester.tap(find.byKey(const Key('package_form_save')));
      await tester.pump();

      final window = find.byType(AlertDialog);
      expect(find.descendant(of: window, matching: find.text(message)), findsOneWidget, reason: 'in the window, not behind it');
      if (name.isNotEmpty) expect(find.byKey(const Key('package_form_summary')), findsNothing, reason: 'no per-session price to show');
      expect(shop.server.writes, isEmpty);
    });
  }
}
