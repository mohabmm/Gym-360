import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// Fails every request the way a dropped connection (or a slow server) does.
class _FailingAdapter implements HttpClientAdapter {
  final DioExceptionType type;
  _FailingAdapter(this.type);

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) =>
      throw DioException(requestOptions: options, type: type, message: 'Failed host lookup: api.gym.example');

  @override
  void close({bool force = false}) {}
}

Future<ApiException> _failWith(DioExceptionType type) async {
  final dio = Dio(BaseOptions(baseUrl: 'https://api.gym.example/api/v1'))
    ..httpClientAdapter = _FailingAdapter(type)
    ..interceptors.add(ErrorInterceptor());
  try {
    await dio.get<Object?>('/ping');
  } on DioException catch (e) {
    return e.error! as ApiException;
  }
  throw StateError('the request should have failed');
}

/// An Arabic screen used to show "Could not reach the server … API host (https://…) is correct."
void main() {
  test('a failed connection never puts the API host in the message', () async {
    final error = await _failWith(DioExceptionType.connectionError);

    expect(error.errorCode, ConnectionErrorText.networkCode);
    expect(error.message, isNot(contains('gym.example')));
    expect(error.message, isNot(contains('http')));
  });

  test('timeout and no connection are worded in Arabic, short and without a host', () async {
    final offline = await _failWith(DioExceptionType.connectionError);
    final timeout = await _failWith(DioExceptionType.receiveTimeout);

    expect(ConnectionErrorText.of(offline, isArabic: true), 'مش قادرين نوصل للسيرفر. اتأكد من النت وجرّب تاني.');
    expect(ConnectionErrorText.of(timeout, isArabic: true), 'السيرفر اتأخر في الرد. جرّب تاني.');
    expect(ConnectionErrorText.of(timeout, isArabic: false), timeout.message);
    expect(ConnectionErrorText.of(const NotFoundException(), isArabic: true), isNull, reason: 'not a connection problem');
    expect(ConnectionErrorText.of(Exception('x'), isArabic: true), isNull);
  });

  test('the same wording for an error that already became text', () {
    const legacy = 'ApiException(null): Could not reach the server. Check your internet connection '
        'or that the API host (https://api.gym.example/api/v1) is correct.';
    expect(ConnectionErrorText.fromText(legacy, isArabic: true), ConnectionErrorText.offline(isArabic: true));
    expect(ConnectionErrorText.fromText('ApiException(408): The server is taking too long to respond. Please try again.',
        isArabic: true), ConnectionErrorText.timeout(isArabic: true));
    expect(ConnectionErrorText.fromText('ApiException(404): Member not found', isArabic: true), isNull);
  });

  testWidgets('AppErrorWidget shows the Arabic wording, not English with a host', (tester) async {
    final offline = await tester.runAsync(() => _failWith(DioExceptionType.connectionError));
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('ar'),
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Scaffold(body: AppErrorWidget(message: offline.toString())),
    ));

    expect(find.text('مش قادرين نوصل للسيرفر. اتأكد من النت وجرّب تاني.'), findsOneWidget);
    expect(find.textContaining('server'), findsNothing);
  });
}
