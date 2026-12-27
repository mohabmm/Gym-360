import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:hive/hive.dart';

class _Storage extends SecureStorageService {
  @override
  Future<String?> read(SecureStorageKey key) async => switch (key) {
        SecureStorageKey.accessToken => 'login',
        SecureStorageKey.currentGymId => 'gym-1',
        _ => null,
      };
}

/// The server: keeps what it was asked and answers [status] with [body].
class _Server implements HttpClientAdapter {
  int status = 200;
  Object? body = {'data': null};
  Object? failsWith;
  final asked = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? stream, Future<void>? cancelled) async {
    asked.add(options);
    if (failsWith != null) throw failsWith!;
    return ResponseBody.fromString(jsonEncode(body), status, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

class _Telemetry extends TelemetryService {
  _Telemetry() : super(appName: 'test', baseUrl: 'http://localhost', storage: _Storage());
  final attributes = <Map<String, dynamic>?>[];

  @override
  void log(TelemetryLevel level, String message,
          {Object? error, StackTrace? stackTrace, Map<String, dynamic>? attributes}) =>
      this.attributes.add(attributes);
}

void main() {
  late _Server server;
  late _Telemetry telemetry;
  late ApiClient api;

  setUp(() {
    server = _Server();
    telemetry = _Telemetry();
    api = ApiClient(baseUrl: 'https://api.test', storage: _Storage(), enableLogging: false, telemetry: telemetry)
      ..dio.httpClientAdapter = server;
  });

  test('every save goes out with its body, the login, the gym and the app\'s language', () async {
    await Hive.openBox<dynamic>(StorageKeys.settingsBox, bytes: Uint8List(0));
    addTearDown(Hive.close);
    const body = {'reps': 12};
    const query = {'gymId': 'g'};

    await api.post('/a', data: body, queryParameters: query, parser: (_) => null);
    await Hive.box<dynamic>(StorageKeys.settingsBox).put(StorageKeys.locale, 'en');
    await api.postVoid('/b', data: body, queryParameters: query);
    await api.put('/c', data: body, queryParameters: query, parser: (_) => null);
    await api.putVoid('/d', data: body, queryParameters: query);
    await api.delete('/e', data: body, queryParameters: query);

    expect([for (final r in server.asked) '${r.method} ${r.path}'], ['POST /a', 'POST /b', 'PUT /c', 'PUT /d', 'DELETE /e']);
    for (final request in server.asked) {
      expect([request.data, request.queryParameters], [body, query]);
      expect((request.headers['Authorization'], request.headers['X-Gym-Id']), ('Bearer login', 'gym-1'));
    }
    expect([for (final r in server.asked.take(2)) r.headers['Accept-Language']], ['ar', 'en']);
  });

  test('a refused save never looks saved', () async {
    server
      ..status = 409
      ..body = {
        'errors': [{'code': 'Taken', 'message': 'Already logged'}],
      };
    final refused = throwsA(isA<ApiException>()
        .having((e) => (e.statusCode, e.errorCode, e.message), 'why', (409, 'Taken', 'Already logged')));

    for (final save in <Future<Object?> Function()>[
      () => api.post<Object?>('/a', parser: (_) => null),
      () => api.postVoid('/a'),
      () => api.put<Object?>('/a', parser: (_) => null),
      () => api.putVoid('/a'),
      () => api.delete('/a'),
      () => api.upload<Object?>('/a', formData: FormData.fromMap({'x': '1'}), parser: (_) => null),
      () => api.getPaginated<Object?>('/a', params: const PaginationParams(), itemParser: (_) => null),
    ]) {
      await expectLater(save(), refused);
    }
  });

  test('times in an answer are already the phone\'s own time', () async {
    server.body = {'data': {'at': '2026-12-27T18:00:00Z'}};

    final at = await api.get<String>('/a', parser: (data) => (data as Map)['at'] as String);

    expect(DateTime.parse(at).isAtSameMomentAs(DateTime.utc(2026, 12, 27, 18)), isTrue);
    expect(DateTime.parse(at).isUtc, isFalse);
  });

  group('a list that comes in pages', () {
    Future<PaginatedResult<String>> page({int number = 2, int size = 10}) => api.getPaginated<String>('/members',
        params: PaginationParams(page: number, pageSize: size),
        additionalParams: {'search': 'مني'},
        itemParser: (json) => json['name'] as String);

    test('asks for the page and knows whether more come', () async {
      server.body = {
        'data': {
          'items': [{'name': 'Mona'}, {'name': 'Ali'}],
          'page': 2, 'pageSize': 10, 'totalCount': 25, 'totalPages': 3,
        },
      };

      final result = await page();

      expect(server.asked.single.queryParameters, {'page': '2', 'pageSize': '10', 'search': 'مني'});
      expect(result.items, ['Mona', 'Ali']);
      expect(result.meta, const PaginationMeta(totalCount: 25, pageSize: 10, currentPage: 2, totalPages: 3));
      expect(result.meta.hasNextPage, isTrue);
    });

    test('one broken row does not hide the others', () async {
      server.body = {
        'data': {
          'items': [{'name': null}, {'name': 'Ali'}],
        },
      };

      final result = await page();

      expect(result.items, ['Ali']);
      expect(result.meta, const PaginationMeta(totalCount: 2, pageSize: 10, currentPage: 2, totalPages: 1));
    });

    test('a bare list, with or without its page numbers beside it, is read too', () async {
      server.body = {'data': [{'name': 'Ali'}]};
      expect((await page()).meta, const PaginationMeta(totalCount: 1, pageSize: 10, currentPage: 2, totalPages: 1));

      server.body = {
        'data': [{'name': 'Ali'}],
        'meta': {'totalCount': 40, 'pageSize': 10, 'currentPage': 2, 'totalPages': 4},
      };
      expect((await page()).meta.totalPages, 4);

      server.body = {'data': {'items': null}};
      expect((await page()).items, isEmpty);
    });
  });

  group('what goes wrong is said plainly and logged without what the answer held', () {
    test('an answer the app cannot read', () async {
      server.body = {'data': 'not a map'};

      await expectLater(api.get('/a', parser: (data) => (data as Map)['x']),
          throwsA(isA<ApiException>().having((e) => e.errorCode, 'code', 'PARSE_ERROR')));
      await expectLater(api.get('/a', parser: (data) => DateTime.parse(data as String)),
          throwsA(isA<ApiException>().having((e) => e.errorCode, 'code', 'PARSE_ERROR')));
      expect(telemetry.attributes, List.filled(2, {'error.code': 'PARSE_ERROR'}));
    });

    test('a fault inside the app', () async {
      await expectLater(api.get('/a', parser: (_) => throw StateError('secret detail')),
          throwsA(isA<ApiException>().having((e) => (e.errorCode, e.message), 'what', ('UNKNOWN', ApiException.genericMessage))));
      expect(telemetry.attributes, [{'error.code': 'UNKNOWN'}]);
    });

    test('the network fails in a way nobody expected', () async {
      server.failsWith = const FileSystemException('odd');

      await expectLater(api.get('/a', parser: (_) => null), throwsA(isA<ApiException>()));
    });
  });
}
