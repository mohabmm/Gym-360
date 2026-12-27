import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/features/checkin/presentation/screens/check_in_kiosk_screen.dart';
import 'package:gymapp_gym/features/checkin/presentation/screens/manual_check_in_screen.dart';
import 'package:gymapp_gym/features/settings/presentation/screens/kiosk_pin_screen.dart';

import '../../helpers/desk_server.dart';
import '../../helpers/memory_boxes.dart';
import '../../helpers/phone.dart';
import '../../integration/helpers/test_api_client.dart';

final _checkIn = ApiEndpoints.checkIn(kGym);
final _pin = ApiEndpoints.kioskPin(kGym);
final _verify = ApiEndpoints.kioskPinVerify(kGym);

/// CheckInResultDto for a member let in.
const _letIn = {
  'success': true,
  'checkInId': 'c-1',
  'memberName': 'منى علي',
  'memberPhotoUrl': null,
  'gymName': 'First Gym',
  'errorCode': null,
  'errorMessage': null,
};

extension on DeskServer {
  void letsIn() => api.adapter.onPost(_checkIn, respond: (_) => api.adapter.created(_letIn));

  void isOffline(String path) => api.adapter.onPost(
        path,
        respond: (r) => throw DioException(requestOptions: RequestOptions(path: r.path), type: DioExceptionType.connectionError),
      );
}

void main() {
  useMemoryBoxes([StorageKeys.offlineQueueBox]);
  _manualTests();
  _kioskTests();
  _offlineTests();
  _exitTests();
  _pinTests();
}

void _manualTests() {
  Future<DeskServer> checkIn(WidgetTester tester, DeskServer server, String number) async {
    await server.open(tester, const ManualCheckInScreen());
    await tester.enterText(find.byType(TextField), number);
    await tester.tap(find.widgetWithText(AppButton, 'تسجيل الحضور'));
    await tester.pumpAndSettle();
    return server;
  }

  testWidgets('a number typed on an Arabic keyboard checks the member in by name', (tester) async {
    final server = await checkIn(tester, DeskServer()..letsIn(), ' ١٠٤٢ ');

    expect(server.lastSent, {'method': 'MemberNumber', 'memberNumber': '1042'});
    expect(find.text('تم تسجيل الحضور'), findsOneWidget);
    expect(find.text('منى علي'), findsOneWidget);
  });

  const refusals = {
    'Gyms.InvalidCheckIn': 'العضو غير موجود. اتأكد من الرقم أو اسأل الموظف.',
    'Gyms.DuplicateCheckIn': 'تم تسجيل حضور هذا العضو اليوم بالفعل.',
    'Gyms.MemberFrozen': 'عضوية هذا العضو مجمدة ولا يمكن تسجيل حضوره.',
    'Gyms.MemberNotOnRoster': 'الشخص ده مابقاش عضو في الجيم. ضيفه تاني من الأعضاء الأول.',
  };
  for (final MapEntry(key: code, value: reason) in refusals.entries) {
    testWidgets('a check-in refused with $code says why and does not say it was recorded', (tester) async {
      await checkIn(tester, DeskServer()..refusesPost(_checkIn, 400, code), '1042');

      expect(find.text(reason), findsOneWidget);
      expect(find.text('تم تسجيل الحضور'), findsNothing);
    });
  }
}

/// The phone's own camera and network, which a test has none of: camera refused, on wifi.
void _fakePhone(WidgetTester tester) {
  void answer(String channel, Object? Function(MethodCall) reply) =>
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(MethodChannel(channel), (call) async => reply(call));
  answer('dev.steenbakker.mobile_scanner/scanner/method', (call) => call.method == 'request' ? false : null);
  answer('dev.fluttercommunity.plus/connectivity', (_) => 'wifi');
  answer('dev.fluttercommunity.plus/connectivity_status', (_) => null);
}

/// The kiosk with its endless scanning line held still.
Future<void> _openKiosk(WidgetTester tester, DeskServer server) async {
  _fakePhone(tester);
  await server.open(tester, const TickerMode(enabled: false, child: CheckInKioskScreen()));
}

/// Types [number] on the number pad and presses check in.
Future<void> _typeAtKiosk(WidgetTester tester, String number) async {
  await tester.tap(find.byIcon(Icons.dialpad));
  await tester.pumpAndSettle();
  for (final key in [...number.split(''), 'تسجيل']) {
    await tester.tap(find.text(key));
    await tester.pumpAndSettle();
  }
}

DeskServer _kioskServer({bool locked = false}) => DeskServer()
  ..device = const PhoneSetup(size: Size(820, 1180), textScale: 1)
  ..answersGet(_pin, {'isSet': locked, 'hash': locked ? 'hash' : null});

void _kioskTests() {
  testWidgets('a member types their number, is greeted by name, and the kiosk is ready again', (tester) async {
    final server = _kioskServer()..letsIn();
    await _openKiosk(tester, server);
    await _typeAtKiosk(tester, '1042');

    expect(server.lastSent, {'method': 'MemberNumber', 'memberNumber': '1042'});
    expect(find.text('أهلًا وسهلا'), findsOneWidget);
    expect(find.text('منى علي'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    expect(find.text('منى علي'), findsNothing);
  });

  testWidgets('a refused member is not welcomed', (tester) async {
    final server = _kioskServer();
    server.api.adapter.onPost(
      _checkIn,
      respond: (_) => server.api.adapter.error(400, code: 'Gyms.DuplicateCheckIn', message: 'A check-in already exists for this member today.'),
    );
    await _openKiosk(tester, server);
    await _typeAtKiosk(tester, '1042');

    expect(find.text('تم تسجيل الحضور مسبقا اليوم'), findsOneWidget);
    expect(find.text('أهلًا وسهلا'), findsNothing);
    await tester.pump(const Duration(seconds: 3));
  });
}

/// Checks in 1042 at a kiosk with no internet, then closes it.
Future<void> _checkInOffline(WidgetTester tester) async {
  await _openKiosk(tester, _kioskServer()..isOffline(_checkIn));
  await _typeAtKiosk(tester, '1042');
  expect(find.textContaining('تم حفظ الحضور بدون انترنت'), findsOneWidget);
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpWidget(const SizedBox());
}

/// What a kiosk opened on [server] sends by itself.
Future<List<String>> _sentOnOpening(WidgetTester tester, DeskServer server) async {
  await _openKiosk(tester, server);
  await tester.pumpWidget(const SizedBox());
  return server.writes;
}

void _offlineTests() {
  // It waited for the network to drop and come back while the kiosk was open: check-ins
  // kept from before a restart never reached the server.
  testWidgets('a check-in kept while offline reaches the server once, the next time the kiosk opens', (tester) async {
    await _checkInOffline(tester);

    final online = _kioskServer()..letsIn();
    expect(await _sentOnOpening(tester, online), ['POST $_checkIn']);
    expect(online.lastSent, {'method': 'MemberNumber', 'memberNumber': '1042'});
    expect(await _sentOnOpening(tester, _kioskServer()..letsIn()), isEmpty);
  });

  testWidgets('a kept check-in is dropped when the server refuses it, and kept when the server is down', (tester) async {
    await _checkInOffline(tester);

    final down = _kioskServer()..refusesPost(_checkIn, 503, 'SERVER_ERROR');
    final refusing = _kioskServer()..refusesPost(_checkIn, 400, 'Gyms.DuplicateCheckIn');
    expect(await _sentOnOpening(tester, down), hasLength(1));
    expect(await _sentOnOpening(tester, refusing), hasLength(1));
    expect(await _sentOnOpening(tester, _kioskServer()..letsIn()), isEmpty);
  });
}

void _exitTests() {
  Future<void> leaveWith(WidgetTester tester, String pin) async {
    await tester.tap(find.text('خروج'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), pin);
    await tester.tap(find.widgetWithText(TextButton, 'خروج'));
    await tester.pumpAndSettle();
  }

  for (final right in [true, false]) {
    testWidgets('a locked kiosk ${right ? 'opens for the right PIN' : 'stays closed for a wrong PIN'}', (tester) async {
      final server = _kioskServer(locked: true);
      server.api.adapter.onPost(_verify, respond: (_) => server.api.adapter.ok({'verified': right}));
      await _openKiosk(tester, server);
      await leaveWith(tester, '4321');

      expect(server.lastSent, {'pin': '4321'});
      expect(find.byType(AlertDialog), right ? findsNothing : findsOneWidget);
      expect(find.text('PIN غير صحيح'), right ? findsNothing : findsOneWidget);
    });
  }
}

void _pinTests() {
  Future<void> type(WidgetTester tester, List<String> pins) async {
    for (final (i, pin) in pins.indexed) {
      await tester.enterText(find.byType(TextField).at(i), pin);
    }
  }

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
  }

  testWidgets('changing the PIN sends the old one and the new one', (tester) async {
    final server = _kioskServer(locked: true)..acceptsPut(_pin);
    await server.open(tester, const KioskPinScreen(), role: 'owner');
    await type(tester, ['1111', '4321', '4321']);
    await save(tester);

    expect(server.lastSent, {'newPin': '4321', 'currentPin': '1111'});
    expect(find.text('تم حفظ PIN'), findsOneWidget);
  });

  testWidgets('a wrong current PIN is explained in Arabic and nothing says it was saved', (tester) async {
    final server = _kioskServer(locked: true)..refusesPut(_pin, 400, 'Gyms.KioskPinCurrentIncorrect');
    await server.open(tester, const KioskPinScreen(), role: 'owner');
    await type(tester, ['9999', '4321', '4321']);
    await save(tester);

    expect(find.text('PIN الحالي غير صحيح.'), findsOneWidget);
    expect(find.text('تم حفظ PIN'), findsNothing);
  });

  testWidgets('two different new PINs are not sent', (tester) async {
    final server = _kioskServer()..acceptsPut(_pin);
    await server.open(tester, const KioskPinScreen(), role: 'owner');
    await type(tester, ['4321', '4322']);
    await save(tester);

    expect(server.writes, isEmpty);
    expect(find.text('تأكيد PIN غير مطابق'), findsOneWidget);
  });
}
