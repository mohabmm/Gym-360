import 'dart:async';

import 'package:bcrypt/bcrypt.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/providers.dart';
import 'package:gymapp_gym/core/router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../helpers/desk_app.dart';
import '../../helpers/gym_answers.dart';
import '../../helpers/held_answers.dart';
import '../../integration/helpers/test_api_client.dart';

/// Keeps the first request on its way until told.
class _Holds extends Interceptor {
  final Future<void> _until;
  bool _first = true;

  _Holds(this._until);

  @override
  Future<void> onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    if (_first && options.path == _checkIn) {
      _first = false;
      await _until;
    }
    handler.next(options);
  }
}

final _checkIn = ApiEndpoints.checkIn(kGym);
final _pin = ApiEndpoints.kioskPin(kGym);
final _verify = ApiEndpoints.kioskPinVerify(kGym);
const _letIn = {'success': true, 'checkInId': 'c-1', 'memberName': 'منى علي'};
const _refused = {'success': false, 'memberName': null, 'errorCode': 'x', 'errorMessage': 'membership expired'};

/// The kiosk of a gym, opened in the app on a tablet that has no camera.
class _Kiosk {
  _Kiosk(this.tester, {GymWords words = GymWords.arabic}) : app = DeskApp(tester, words: words);

  final WidgetTester tester;
  final DeskApp app;
  final List<MethodCall> system = [];

  Future<void> open({Map<String, Object?> pin = const {'isSet': false, 'hash': null}}) async {
    _fakeTablet();
    app.server.answersGet(_pin, pin);
    await app.open(RoutePaths.kiosk);
  }

  void _fakeTablet() {
    final messenger = tester.binding.defaultBinaryMessenger;
    void answer(MethodChannel channel, Object? Function(MethodCall) reply) =>
        messenger.setMockMethodCallHandler(channel, (call) async => reply(call));
    answer(const MethodChannel('dev.steenbakker.mobile_scanner/scanner/method'), (call) => call.method == 'request' ? false : null);
    answer(const MethodChannel('dev.fluttercommunity.plus/connectivity'), (_) => 'wifi');
    answer(const MethodChannel('dev.fluttercommunity.plus/connectivity_status'), (_) => null);
    answer(SystemChannels.platform, (call) {
      system.add(call);
      return null;
    });
  }

  /// The network goes away and comes back while the kiosk is open.
  Future<void> networkIsBack() async {
    for (final network in ['none', 'wifi']) {
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        'dev.fluttercommunity.plus/connectivity_status',
        const StandardMethodCodec().encodeSuccessEnvelope(network),
        (_) {},
      );
      await settled();
    }
  }

  void scan(List<String?> codes) => tester.widget<MobileScanner>(find.byType(MobileScanner)).onDetect!(
        BarcodeCapture(barcodes: [for (final code in codes) Barcode(rawValue: code)]),
      );

  Future<void> scanned(List<String?> codes) async {
    scan(codes);
    await settled();
  }

  Future<void> settled() async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
  }

  Future<void> press(List<String> keys) async {
    for (final key in keys) {
      await app.tap(find.text(key));
    }
  }

  /// Presses the exit button and types [pin] in the question.
  Future<void> leaveWith(String pin) async {
    await app.tap(find.text('خروج'));
    await tester.enterText(find.byType(TextField), pin);
    await app.tap(find.widgetWithText(TextButton, 'خروج'));
  }

  List<String?> get memberNumbersSent => [
        for (final r in app.server.api.adapter.recorded)
          if (r.path == _checkIn) r.bodyAsMap?['memberNumber'] as String?,
      ];
}

void _isOffline(DeskApp app, String path) => app.server.api.adapter.onPost(path,
    respond: (r) => throw DioException(requestOptions: RequestOptions(path: r.path), type: DioExceptionType.connectionError));

void _answersPost(DeskApp app, String path, Object? body) =>
    app.server.api.adapter.onPost(path, respond: (_) => app.server.api.adapter.ok(body));

void main() {
  useDeskPhone();
  _qrTests();
  _numpadTests();
  _offlineTests();
  _wayBackTests();
  _lockTests();
  _lockKeptTests();
  _lockHoldsTests();
}

void _qrTests() {
  testWidgets("a member's code is sent once, greets them, and the camera is ready for the next one", (tester) async {
    final kiosk = _Kiosk(tester);
    _answersPost(kiosk.app, _checkIn, _letIn);
    await kiosk.open();
    // The camera reports the same code many times a second.
    kiosk
      ..scan(['code-1', 'code-2'])
      ..scan(['code-1']);
    await kiosk.settled();

    expect(kiosk.app.server.writes, ['POST $_checkIn']);
    expect(kiosk.app.server.lastSent, {'method': 'QR', 'qrToken': 'code-1', 'staffId': kDeskId});
    expect(find.text('منى علي'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    await kiosk.scanned(['code-3']);
    expect(kiosk.app.server.lastSent?['qrToken'], 'code-3');
    await kiosk.app.close();
  });

  testWidgets('a code with nothing in it is ignored', (tester) async {
    final kiosk = _Kiosk(tester);
    await kiosk.open();
    await kiosk.scanned([null]);
    await kiosk.scanned([]);

    expect(kiosk.app.server.writes, isEmpty);
    await kiosk.app.close();
  });

  testWidgets('a refusal says why for three seconds, then the kiosk is ready again', (tester) async {
    final kiosk = _Kiosk(tester);
    _answersPost(kiosk.app, _checkIn, _refused);
    await kiosk.open();
    await kiosk.scanned(['code-1']);

    expect(find.text('العضوية منتهية'), findsOneWidget);
    expect(find.text('سيتم الاعادة خلال 3 ثواني...'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    expect(find.byType(MobileScanner), findsOneWidget);
    await kiosk.app.close();
  });

  // The kiosk's English screen printed whatever a crashed server answered.
  testWidgets('a server that crashed is a plain sentence, also in English', (tester) async {
    final kiosk = _Kiosk(tester, words: GymWords.english);
    final api = kiosk.app.server.api.adapter;
    api.onPost(_checkIn, respond: (_) => api.error(500, message: 'Object reference not set to an instance'));
    await kiosk.open();
    await kiosk.scanned(['code-1']);

    expect(find.text('The server had a problem. Please try again shortly.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await kiosk.app.close();
  });
}

void _numpadTests() {
  testWidgets('the number pad deletes, clears, stops at eight digits and empties itself after sending', (tester) async {
    final kiosk = _Kiosk(tester);
    _answersPost(kiosk.app, _checkIn, _letIn);
    await kiosk.open();
    await kiosk.press(['رقم العضو', 'تسجيل']);
    expect(kiosk.memberNumbersSent, isEmpty, reason: 'nothing typed, nothing sent');

    await kiosk.press(['9', 'مسح', ...'1023456789'.split('')]);
    expect(find.text('10234567'), findsOneWidget);
    await kiosk.app.tap(find.byIcon(Icons.backspace_outlined));
    await kiosk.press(['تسجيل']);
    expect(kiosk.memberNumbersSent, ['1023456']);

    await tester.pump(const Duration(seconds: 5));
    await tester.pump();
    expect(find.text('أدخل رقم العضو'), findsOneWidget);
    await kiosk.app.close();
  });

  testWidgets('while a check-in is on its way the kiosk waits and says so', (tester) async {
    final kiosk = _Kiosk(tester);
    _answersPost(kiosk.app, _checkIn, _letIn);
    await kiosk.open();
    final held = holdAnswers(kiosk.app.server.api);
    kiosk.app.state.read(apiClientProvider).dio.httpClientAdapter = held;
    kiosk.scan(['code-1']);
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(MobileScanner), findsNothing);
    held.release();
    await kiosk.settled();
    expect(find.text('منى علي'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await kiosk.app.close();
  });
}

void _offlineTests() {
  testWidgets('a code scanned with no internet is kept, says so, and is sent when the internet is back', (tester) async {
    final kiosk = _Kiosk(tester);
    _isOffline(kiosk.app, _checkIn);
    await kiosk.open();
    await kiosk.scanned(['code-1']);
    expect(find.text('حضورك اتسجّل على الجهاز'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    kiosk.app.server.api.adapter.recorded.clear();

    kiosk.app.server.api.adapter.instead(_checkIn).post(_letIn);
    await kiosk.networkIsBack();
    await kiosk.networkIsBack();

    expect(kiosk.app.server.writes, ['POST $_checkIn']);
    expect(kiosk.app.server.lastSent, {'method': 'QR', 'qrToken': 'code-1', 'staffId': kDeskId});
    await kiosk.app.close();
  });

  // The gym's Wi-Fi says "connected" all along: no change of network is coming to send what was kept,
  // and each member stood for twenty seconds in front of the tablet until the request gave up.
  testWidgets('on a Wi-Fi with no internet members are let in at once, and all are sent when it is back', (tester) async {
    final kiosk = _Kiosk(tester);
    _answersPost(kiosk.app, _checkIn, _letIn);
    await kiosk.open();
    kiosk.app.net
      ..internet = false
      ..join();
    await kiosk.settled();
    for (final code in ['code-1', 'code-2']) {
      await kiosk.scanned([code]);
      expect(find.text('حضورك اتسجّل على الجهاز'), findsOneWidget, reason: code);
      await tester.pump(const Duration(seconds: 5));
    }
    expect(kiosk.app.server.writes, isEmpty);

    kiosk.app.net.internet = true;
    await tester.pump(NetMonitor.askAgainAfter);
    await kiosk.settled();
    await kiosk.settled();

    expect(kiosk.app.server.writes, ['POST $_checkIn', 'POST $_checkIn']);
    await kiosk.app.close();
  });

  // Dec 30: the proxy in front of a stopped server answers with a page of its own.
  testWidgets('with our server stopped the member is let in too', (tester) async {
    final kiosk = _Kiosk(tester);
    kiosk.app.server.api.adapter.onPost(_checkIn, respond: (_) => kiosk.app.server.api.adapter.okRaw('404 page not found', statusCode: 404));
    await kiosk.open();
    kiosk.app.net.answersPagesOnly = true;
    await kiosk.scanned(['code-1']);

    expect(find.text('حضورك اتسجّل على الجهاز'), findsOneWidget);

    kiosk.app.server.api.adapter
      ..recorded.clear()
      ..instead(_checkIn).post(_letIn);
    kiosk.app.net.answersPagesOnly = false;
    await tester.pump(NetMonitor.askAgainAfter);
    await kiosk.settled();
    await kiosk.settled();
    expect(kiosk.app.server.writes, ['POST $_checkIn']);
    await kiosk.app.close();
  });
}

void _wayBackTests() {
  // The first try was still waiting when our server came back, and one of the three stayed behind until the next
  // change of network.
  testWidgets('a way back found while the kept ones are being sent sends the ones that did not get through', (tester) async {
    final kiosk = _Kiosk(tester);
    await kiosk.open();
    kiosk.app.net.server = false;
    for (final code in ['code-1', 'code-2', 'code-3']) {
      await kiosk.scanned([code]);
      await tester.pump(const Duration(seconds: 5));
    }
    final firstHangs = Completer<void>();
    var tries = 0;
    kiosk.app.server.api.adapter.onPost(_checkIn, respond: (r) {
      if (++tries > 1) return kiosk.app.server.api.adapter.ok(_letIn);
      throw DioException(requestOptions: RequestOptions(path: r.path), type: DioExceptionType.connectionTimeout);
    });
    kiosk.app.state.read(apiClientProvider).dio.interceptors.insert(0, _Holds(firstHangs.future));
    await kiosk.networkIsBack();
    kiosk.app.net.server = true;
    await tester.pump(NetMonitor.askAgainAfter);
    firstHangs.complete();
    await kiosk.settled();
    await kiosk.settled();

    expect(kiosk.app.server.writes, hasLength(4), reason: 'three members, and the one that did not get through again');
    await kiosk.app.close();
  });

  testWidgets('what the member reads does not promise more than is known', (tester) async {
    final kiosk = _Kiosk(tester);
    await kiosk.open();
    expect(find.text('سجّل عادي، الحضور بيتحفظ على الجهاز.'), findsNothing);
    kiosk.app.net.drop();
    await tester.pump(const Duration(seconds: 3));
    await kiosk.settled();
    expect(find.text('سجّل عادي، الحضور بيتحفظ على الجهاز.'), findsOneWidget);

    await kiosk.scanned(['code-1']);
    expect(find.text('أهلًا وسهلا'), findsNothing, reason: 'nobody has looked the number up yet');
    expect(find.text('هيتراجع ويتبعت أول ما الاتصال يرجع.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await kiosk.app.close();
  });

  // The closed kiosk went on listening to the network and threw at every change of it.
  testWidgets('a change of network after the kiosk was closed is not an error', (tester) async {
    final kiosk = _Kiosk(tester);
    await kiosk.open();
    await kiosk.app.go(RoutePaths.dashboard);
    await kiosk.networkIsBack();

    expect(tester.takeException(), isNull);
    await kiosk.app.close();
  });
}

final _hash = BCrypt.hashpw('4321', BCrypt.gensalt(logRounds: 4));

void _lockTests() {
  testWidgets('a kiosk with no PIN closes at once, back to the home page with the phone bars', (tester) async {
    final kiosk = _Kiosk(tester);
    await kiosk.open();
    expect(kiosk.system.map((c) => c.arguments), contains('SystemUiMode.immersiveSticky'));
    kiosk.system.clear();
    await kiosk.app.tap(find.text('خروج'));

    expect(kiosk.app.address, RoutePaths.dashboard);
    expect(kiosk.system.map((c) => c.method), contains('SystemChrome.setEnabledSystemUIOverlays'));
    await kiosk.app.close();
  });

  testWidgets('the right PIN leaves the kiosk, also typed on an Arabic keyboard', (tester) async {
    for (final typed in ['4321', '٤٣٢١']) {
      final kiosk = _Kiosk(tester);
      _answersPost(kiosk.app, _verify, {'verified': true});
      await kiosk.open(pin: {'isSet': true, 'hash': _hash});
      await kiosk.leaveWith(typed);

      expect(kiosk.app.server.lastSent, {'pin': '4321'}, reason: typed);
      expect(kiosk.app.address, RoutePaths.dashboard, reason: typed);
      await kiosk.app.close();
    }
  });

  testWidgets('with no internet the PIN is checked on the tablet itself', (tester) async {
    final kiosk = _Kiosk(tester);
    _isOffline(kiosk.app, _verify);
    await kiosk.open(pin: {'isSet': true, 'hash': _hash});
    await kiosk.leaveWith('1111');
    expect(find.text('PIN غير صحيح'), findsOneWidget);
    expect(kiosk.app.address, RoutePaths.kiosk);

    await tester.enterText(find.byType(TextField), '4321');
    await kiosk.app.tap(find.widgetWithText(TextButton, 'خروج'));
    expect(kiosk.app.address, RoutePaths.dashboard);
    await kiosk.app.close();
  });

  // Dec 30: the tablet could not be taken back while our server was stopped.
  testWidgets('with our server stopped the PIN is checked on the tablet itself too', (tester) async {
    final kiosk = _Kiosk(tester);
    kiosk.app.server.api.adapter.onPost(_verify, respond: (_) => kiosk.app.server.api.adapter.okRaw('404 page not found', statusCode: 404));
    await kiosk.open(pin: {'isSet': true, 'hash': _hash});
    kiosk.app.net.answersPagesOnly = true;
    await kiosk.leaveWith('4321');

    expect(kiosk.app.address, RoutePaths.dashboard);
    await kiosk.app.close();
  });
}

void _lockKeptTests() {
  testWidgets('a kiosk opened with no internet is still locked with the PIN it last had', (tester) async {
    final online = _Kiosk(tester);
    await online.open(pin: {'isSet': true, 'hash': _hash});
    await online.app.close();

    final offline = _Kiosk(tester);
    await offline.app.server.api.storage.write(
      SecureStorageKey.kioskPinHash(kGym),
      (await online.app.server.api.storage.read(SecureStorageKey.kioskPinHash(kGym)))!,
    );
    _isOffline(offline.app, _verify);
    offline.app.server.refusesGet(_pin, 503, 'DOWN');
    await offline.open();
    await offline.leaveWith('4321');

    expect(offline.app.address, RoutePaths.dashboard);
    await offline.app.close();
  });

  testWidgets('a PIN removed on another device no longer locks this tablet, online or off', (tester) async {
    final kiosk = _Kiosk(tester);
    await kiosk.app.server.api.storage.write(SecureStorageKey.kioskPinHash(kGym), _hash);
    await kiosk.open();

    expect(await kiosk.app.server.api.storage.read(SecureStorageKey.kioskPinHash(kGym)), isNull);
    await kiosk.app.close();
  });
}

void _lockHoldsTests() {
  // The PIN was read once, when the kiosk opened: set later on another device, or not read
  // that once, anybody could walk out of the kiosk into the members' data.
  testWidgets('a PIN set on another device after the kiosk opened locks this tablet too', (tester) async {
    final kiosk = _Kiosk(tester);
    await kiosk.open();
    kiosk.app.server.api.adapter.instead(_pin).get({'isSet': true, 'hash': _hash});
    await kiosk.app.tap(find.text('خروج'));

    expect(find.text('أدخل رقم PIN للخروج من وضع الكيوسك'), findsOneWidget);
    expect(kiosk.app.address, RoutePaths.kiosk);
    await kiosk.app.close();
  });

  testWidgets('pressing "exit" again while the PIN is looked up asks for it once', (tester) async {
    final kiosk = _Kiosk(tester);
    await kiosk.open();
    kiosk.app.server.api.adapter.instead(_pin).get({'isSet': true, 'hash': _hash});
    await tester.tap(find.text('خروج'));
    await tester.tap(find.text('خروج'));
    await kiosk.settled();

    expect(find.text('أدخل رقم PIN للخروج من وضع الكيوسك'), findsOneWidget);
    await kiosk.app.close();
  });

  testWidgets('a server that answers with an error does not open the lock, and the person can try again', (tester) async {
    final kiosk = _Kiosk(tester);
    kiosk.app.server.refusesPost(_verify, 500, 'SERVER_ERROR');
    await kiosk.open(pin: {'isSet': true, 'hash': _hash});
    await kiosk.leaveWith('4321');

    expect(find.text('تعذر التحقق. لا يوجد اتصال.'), findsOneWidget);
    expect(kiosk.app.address, RoutePaths.kiosk);
    await kiosk.app.tapText('إلغاء');
    expect(find.byType(AlertDialog), findsNothing);
    expect(kiosk.app.address, RoutePaths.kiosk);
    await kiosk.app.close();
  });

  testWidgets("the tablet's back button asks for the PIN instead of leaving", (tester) async {
    final kiosk = _Kiosk(tester);
    await kiosk.open(pin: {'isSet': true, 'hash': _hash});
    await tester.binding.handlePopRoute();
    await kiosk.settled();

    expect(find.text('تأكيد الخروج'), findsOneWidget);
    expect(kiosk.app.address, RoutePaths.kiosk);
    await kiosk.app.close();
  });
}
