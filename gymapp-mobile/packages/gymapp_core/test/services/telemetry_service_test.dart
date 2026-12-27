import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:hive/hive.dart';
import 'package:package_info_plus/package_info_plus.dart';

class _Storage extends SecureStorageService {
  String? token = 'login';

  @override
  Future<String?> read(SecureStorageKey key) async => token;
}

/// The server's log intake: answers [status], or nothing at all when [offline].
class _Intake implements HttpClientAdapter {
  int status = 204;
  bool offline = false;
  Completer<void>? slow;
  final batches = <List<Map<String, dynamic>>>[];
  final logins = <Object?>[];
  final paths = <String>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? body, Future<void>? cancelled) async {
    batches.add([
      for (final r in (options.data as Map)['records'] as List) Map<String, dynamic>.from(r as Map),
    ]);
    logins.add(options.headers['Authorization']);
    paths.add(options.path);
    await slow?.future;
    if (offline) throw const SocketException('no network');
    return ResponseBody.fromString('', status);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late _Intake intake;
  late _Storage storage;

  setUp(() async {
    await Hive.openBox<dynamic>(StorageKeys.telemetryQueueBox, bytes: Uint8List(0)); // in memory
    intake = _Intake();
    storage = _Storage();
    PackageInfo.setMockInitialValues(
        appName: 'x', packageName: 'x', version: '1.4.0', buildNumber: '271', buildSignature: '');
  });
  tearDown(() async {
    await pumpEventQueue();
    await Hive.close();
  });

  TelemetryService service({int batchSize = 20, int maxQueue = 500, bool enabled = true, Duration? every}) {
    final telemetry = TelemetryService(
      appName: 'gymapp-trainer',
      baseUrl: 'https://api.test',
      storage: storage,
      enabled: enabled,
      batchSize: batchSize,
      maxQueue: maxQueue,
      flushInterval: every ?? const Duration(hours: 1),
      dio: Dio()..httpClientAdapter = intake,
    );
    addTearDown(telemetry.dispose);
    return telemetry;
  }

  List<Object?> sent([int batch = -1]) => [
        for (final r in intake.batches[batch < 0 ? intake.batches.length - 1 : batch]) r['message'],
      ];

  test('an error reaches the server with where it happened and from which build', () async {
    final telemetry = service();
    await telemetry.init();
    await pumpEventQueue();
    telemetry.currentRoute = '/clients/1';

    telemetry.recordError(const FormatException('bad date'), StackTrace.fromString('#0 main'), context: 'Zone');
    await telemetry.flush();

    final record = intake.batches.single.single;
    expect(intake.paths.single, ApiEndpoints.clientLogs);
    expect(intake.logins.single, 'Bearer login');
    expect(record['message'], 'Zone: FormatException: bad date');
    expect((record['level'], record['app'], record['appVersion'], record['route'], record['errorType']),
        ('error', 'gymapp-trainer', '1.4.0+271', '/clients/1', 'FormatException'));
    expect(record['stackTrace'], '#0 main');
    expect(DateTime.parse(record['clientTs'] as String).isUtc, isTrue);
  });

  test('before anyone signs in the log goes without a login', () async {
    storage.token = null;
    final telemetry = service()..log(TelemetryLevel.warning, 'start');
    await telemetry.flush();

    expect(intake.logins.single, isNull);
  });

  test('passwords, tokens, phones and bodies never leave the phone', () async {
    final telemetry = service()
      ..log(TelemetryLevel.warning, 'x', attributes: {
        'Password': 'secret1',
        'accessToken': 'secret2',
        'phone': '01000000000',
        'body': {'a': 1},
        'count': 3,
        'ok': true,
        'note': 'n' * 1001,
        'list': [1, 2],
      })
      ..recordApiError(method: 'GET', path: '/members?phone=01000000000', statusCode: 500, errorCode: 'E1');
    await telemetry.flush();

    final [first, second] = intake.batches.single;
    expect(first['attributes'], {
      for (final k in ['Password', 'accessToken', 'phone', 'body']) k: '[redacted]',
      'count': 3,
      'ok': true,
      'note': '${'n' * 1000}…',
      'list': '[1, 2]',
    });
    expect(second['message'], 'API 500 GET /members');
    expect(second['attributes'], {'http.method': 'GET', 'http.path': '/members', 'http.status': 500, 'error.code': 'E1'});
  });

  test('a full batch is sent at once, without waiting for the timer', () async {
    final telemetry = service(batchSize: 2)..log(TelemetryLevel.info, '1');
    await pumpEventQueue();
    expect(intake.batches, isEmpty);

    telemetry.log(TelemetryLevel.info, '2');
    await pumpEventQueue();
    expect(sent(), ['1', '2']);

    await telemetry.flush();
    expect(intake.batches, hasLength(1), reason: 'nothing new to send');
  });

  test('a lone record is sent when its time comes', () async {
    final telemetry = service(every: const Duration(milliseconds: 20));
    await telemetry.init();
    telemetry.log(TelemetryLevel.info, 'alone');
    await Future<void>.delayed(const Duration(milliseconds: 80));

    expect(sent(), ['alone']);
  });

  for (final (why, outage) in [
    ('no network', (_Intake i) => i.offline = true),
    ('a server error', (_Intake i) => i.status = 500),
    ('a busy server', (_Intake i) => i.status = 429),
  ]) {
    test('$why keeps the records, and the next app start sends them once', () async {
      outage(intake);
      final before = service()..log(TelemetryLevel.error, 'crash');
      await before.flush();
      intake
        ..offline = false
        ..status = 200;

      final after = service();
      await after.init();
      await eventually(() => intake.batches.length == 2);
      expect(sent(), ['crash']);

      after.log(TelemetryLevel.info, 'later');
      await eventually(() {
        unawaited(after.flush()); // does nothing while the first one is still finishing
        return intake.batches.length > 2;
      });
      await pumpEventQueue();
      expect(intake.batches, hasLength(3), reason: 'the old record is gone once delivered');
    });
  }

  test('records kept from an outage follow the first batch that gets through', () async {
    final telemetry = service()..log(TelemetryLevel.error, 'during');
    intake.offline = true;
    await telemetry.flush();
    intake.offline = false;
    telemetry.log(TelemetryLevel.error, 'after');
    await telemetry.flush();

    expect([sent(1), sent(2)], [['after'], ['during']]);
  });

  test('a batch the server calls wrong is not sent for ever', () async {
    intake.status = 400;
    final telemetry = service()..log(TelemetryLevel.error, 'odd');
    await telemetry.flush();
    telemetry.log(TelemetryLevel.error, 'next');
    await telemetry.flush();

    expect(intake.batches, hasLength(2));
    expect(sent(), ['next']);
  });

  // The old records were deleted after sending, with any that a failed send had added meanwhile.
  test('records that fail while the last start\'s are being sent are not lost', () async {
    intake.offline = true;
    final before = service()..log(TelemetryLevel.error, 'old');
    await before.flush();
    intake.offline = false;
    final slow = intake.slow = Completer<void>();

    final telemetry = service();
    await telemetry.init();
    await eventually(() => intake.batches.length == 2);
    intake
      ..slow = null
      ..offline = true;
    telemetry.log(TelemetryLevel.error, 'new');
    await telemetry.flush();
    intake.offline = false;
    slow.complete();
    await pumpEventQueue();
    telemetry.log(TelemetryLevel.error, 'newer');
    await telemetry.flush();

    expect(sent(), contains('new'));
  });

  test('a phone that keeps failing keeps the newest records and says how many it dropped', () async {
    final telemetry = service(batchSize: 100, maxQueue: 3);
    for (var i = 1; i <= 5; i++) {
      telemetry.log(TelemetryLevel.error, '$i');
    }
    await telemetry.flush();

    expect(sent(), ['3', '4', '5', 'Telemetry dropped 2 record(s) (buffer cap reached)']);
    expect(intake.batches.single.last['attributes'], {'client.dropped': 2});
  });

  test('what is kept through a long outage is capped too', () async {
    intake.offline = true;
    final telemetry = service(maxQueue: 2);
    for (var i = 1; i <= 3; i++) {
      telemetry.log(TelemetryLevel.error, '$i');
      await telemetry.flush();
    }

    final kept = jsonDecode(Hive.box(StorageKeys.telemetryQueueBox).values.single as String) as List;
    expect(kept.map((r) => (r as Map)['message']), ['2', '3']);
  });

  test('switched off, it records and sends nothing', () async {
    final telemetry = service(enabled: false);
    await telemetry.init();
    telemetry.log(TelemetryLevel.fatal, 'x');
    await telemetry.flush();

    expect(intake.batches, isEmpty);
  });

  group('failed calls to the server', () {
    Future<List<Map<String, dynamic>>> reportedFor(int status, {CancelToken? cancel}) async {
      final telemetry = service();
      final api = ApiClient(baseUrl: 'https://api.test', storage: storage, enableLogging: false, telemetry: telemetry);
      api.dio.httpClientAdapter = _Answers(status);
      await api.getBytes('/x?phone=0100', cancelToken: cancel).then((_) {}, onError: (_) {});
      await telemetry.flush();
      return intake.batches.isEmpty ? [] : intake.batches.last;
    }

    test('a broken server is an error, a refused request a warning', () async {
      for (final (status, level) in [(500, 'error'), (503, 'error'), (400, 'warning'), (409, 'warning')]) {
        intake.batches.clear();
        final record = (await reportedFor(status)).single;
        expect((record['level'], (record['attributes'] as Map)['http.status']), (level, status));
        expect((record['attributes'] as Map)['http.path'], '/x');
      }
    });

    test('a sign-in that ran out, a page not allowed or not there, and a closed screen are not reported', () async {
      for (final status in [403, 404]) {
        expect(await reportedFor(status), isEmpty, reason: '$status');
      }
      expect(await reportedFor(200, cancel: CancelToken()..cancel()), isEmpty);
    });
  });

  test('every way an error can escape is caught and named', () async {
    final telemetry = service();
    final (flutterBefore, platformBefore) = (FlutterError.onError, PlatformDispatcher.instance.onError);
    addTearDown(() {
      FlutterError.onError = flutterBefore;
      PlatformDispatcher.instance.onError = platformBefore;
    });
    FlutterError.onError = (_) {};
    var started = false;

    await runWithTelemetry('gymapp-trainer', telemetry, () {
      started = true;
      Timer.run(() => throw StateError('from a timer'));
    });
    FlutterError.onError!(FlutterErrorDetails(exception: StateError('in a widget'), context: ErrorDescription('building')));
    FlutterError.onError!(FlutterErrorDetails(exception: StateError('a picture'), silent: true));
    final handled = PlatformDispatcher.instance.onError!(StateError('from the phone'), StackTrace.empty);
    await pumpEventQueue();
    await telemetry.flush();

    expect((started, handled), (true, true));
    expect([for (final r in intake.batches.single) (r['level'], r['message'])], unorderedEquals([
      ('error', 'Zone: Bad state: from a timer'),
      ('error', 'building: Bad state: in a widget'),
      ('warning', 'Bad state: a picture'),
      ('fatal', 'PlatformDispatcher: Bad state: from the phone'),
    ]));
  });

  testWidgets('the screen an error happened on follows the person around', (tester) async {
    final telemetry = service();
    Route<void> page(String name) =>
        MaterialPageRoute(settings: RouteSettings(name: name), builder: (_) => const SizedBox());
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(MaterialApp(
      navigatorKey: navigator,
      navigatorObservers: [TelemetryNavigatorObserver(telemetry)],
      home: const SizedBox(),
    ));
    final seen = [telemetry.currentRoute];
    void look() => seen.add(telemetry.currentRoute);

    navigator.currentState!.push(page('/clients'));
    look();
    final sheet = page('/sheet');
    navigator.currentState!.push(sheet);
    look();
    navigator.currentState!.pop();
    look();
    navigator.currentState!.pushReplacement(page('/plan'));
    look();
    await tester.pumpAndSettle();

    expect(seen, ['/', '/clients', '/sheet', '/clients', '/plan']);
  });
}

class _Answers implements HttpClientAdapter {
  _Answers(this.status);

  final int status;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? body, Future<void>? cancelled) async =>
      ResponseBody.fromString('{}', status, headers: {'content-type': ['application/json']});

  @override
  void close({bool force = false}) {}
}

Future<void> eventually(bool Function() done) async {
  for (var i = 0; i < 100 && !done(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}
