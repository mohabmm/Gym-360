import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/router.dart';

import '../../helpers/desk_app.dart';
import '../../integration/helpers/test_api_client.dart';

final _pin = ApiEndpoints.kioskPin(kGym);

Future<void> _type(WidgetTester tester, List<String> pins) async {
  for (final (i, pin) in pins.indexed) {
    await tester.enterText(find.byType(TextField).at(i), pin);
  }
}

void main() {
  useDeskPhone();

  Future<DeskApp> open(WidgetTester tester, {required bool isSet}) async {
    final app = DeskApp(tester, role: 'owner');
    app.server.answersGet(_pin, {'isSet': isSet, 'hash': isSet ? 'kept-hash' : null});
    await app.open(RoutePaths.kioskPin);
    return app;
  }

  testWidgets('a PIN typed on an Arabic keyboard is saved, and the page then asks for it to change it', (tester) async {
    final app = await open(tester, isSet: false);
    app.server
      ..acceptsPut(_pin)
      ..api.adapter.replaceGet(_pin, {'isSet': true, 'hash': 'kept-hash'});
    await _type(tester, ['٤٣٢١', '٤٣٢١']);
    await app.tap(find.byType(FilledButton));

    expect(app.server.lastSent, {'newPin': '4321'});
    expect(find.text('تم حفظ PIN'), findsOneWidget);
    expect(find.text('PIN الحالي'), findsOneWidget);
    expect(tester.widgetList<TextField>(find.byType(TextField)).map((field) => field.controller!.text), everyElement(isEmpty));
    expect(await app.server.api.storage.read(SecureStorageKey.kioskPinHash(kGym)), 'kept-hash', reason: 'to leave the kiosk offline');
    await app.close();
  });

  for (final (pins, message) in [
    (['1111', '12', '12'], 'يجب أن يكون PIN بين 4 و 8 أرقام'),
    (['1', '4321', '4321'], 'أدخل PIN الحالي'),
  ]) {
    testWidgets('PINs $pins are not sent: $message', (tester) async {
      final app = await open(tester, isSet: true);
      await _type(tester, pins);
      await app.tap(find.byType(FilledButton));

      expect(find.text(message), findsOneWidget);
      expect(app.server.writes, isEmpty);
      await app.close();
    });
  }

  Future<void> remove(DeskApp app, {String answer = 'إزالة'}) async {
    await app.tap(find.widgetWithText(OutlinedButton, 'إزالة PIN'));
    if (find.byType(AlertDialog).evaluate().isNotEmpty) await app.tapText(answer);
  }

  testWidgets('removing the PIN needs the current one and a yes, then nothing locks the kiosk', (tester) async {
    final app = await open(tester, isSet: true);
    app.server.api.adapter.onDelete(_pin, respond: (_) => app.server.api.adapter.noContent());
    await remove(app);
    expect(find.text('أدخل PIN الحالي للإزالة'), findsOneWidget);

    await _type(tester, ['1111']);
    await remove(app, answer: 'إلغاء');
    expect(app.server.writes, isEmpty);

    app.server.api.adapter.replaceGet(_pin, {'isSet': false, 'hash': null});
    await remove(app);
    expect(app.server.writes, ['DELETE $_pin']);
    expect(app.server.lastSent, {'currentPin': '1111'});
    expect(find.text('تمت إزالة PIN'), findsOneWidget);
    expect(find.text('أدخل PIN الحالي للإزالة'), findsNothing);
    expect(find.widgetWithText(OutlinedButton, 'إزالة PIN'), findsNothing);
    expect(await app.server.api.storage.read(SecureStorageKey.kioskPinHash(kGym)), isNull);
    await app.close();
  });

  testWidgets('a refused removal says why and keeps the PIN', (tester) async {
    for (final (status, code, message) in [
      (400, 'Gyms.KioskPinCurrentIncorrect', 'PIN الحالي غير صحيح.'),
      (403, 'FORBIDDEN', 'ليس لديك صلاحية لإزالة PIN الكيوسك'),
    ]) {
      final app = await open(tester, isSet: true);
      app.server.api.adapter.onDelete(_pin, respond: (_) => app.server.api.adapter.error(status, code: code));
      await _type(tester, ['1111']);
      await remove(app);

      expect(find.text(message), findsOneWidget, reason: code);
      expect(find.text('تمت إزالة PIN'), findsNothing);
      expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNotNull, reason: 'they can try again');
      await app.close();
    }
  });
}
