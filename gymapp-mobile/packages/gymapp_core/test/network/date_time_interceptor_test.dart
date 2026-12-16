import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

void main() {
  group('DateTimeInterceptor.toLocalTimes', () {
    test('turns a UTC timestamp into the same moment in local time', () {
      final out = DateTimeInterceptor.toLocalTimes('2026-12-15T16:00:00Z') as String;
      final parsed = DateTime.parse(out);
      expect(parsed.isUtc, isFalse);
      expect(parsed, DateTime.utc(2026, 12, 15, 16).toLocal());
    });

    test('walks nested maps and lists', () {
      final out = DateTimeInterceptor.toLocalTimes({
        'data': [
          {'scheduledAt': '2026-12-15T16:00:00.000Z', 'name': 'Leg day'},
        ],
      }) as Map;
      final row = (out['data'] as List).first as Map;
      expect(DateTime.parse(row['scheduledAt'] as String),
          DateTime.utc(2026, 12, 15, 16).toLocal());
      expect(row['name'], 'Leg day');
    });

    test('keeps JSON map and list types so model casts still work', () {
      final out = DateTimeInterceptor.toLocalTimes(<String, dynamic>{
        'items': [<String, dynamic>{'id': '1'}],
      });
      expect(out, isA<Map<String, dynamic>>());
      expect((out as Map<String, dynamic>)['items'], isA<List<dynamic>>());
      expect((out['items'] as List).first, isA<Map<String, dynamic>>());
    });

    test('leaves dates, times and plain text alone', () {
      expect(DateTimeInterceptor.toLocalTimes('2026-12-15'), '2026-12-15');
      expect(DateTimeInterceptor.toLocalTimes('18:30:00'), '18:30:00');
      expect(DateTimeInterceptor.toLocalTimes('2026-12-15T18:30:00'),
          '2026-12-15T18:30:00');
      expect(DateTimeInterceptor.toLocalTimes(42), 42);
    });
  });

  group('DateTimeInterceptor.onResponse', () {
    Response<dynamic> run(ResponseType type, Object data) {
      final response = Response<dynamic>(
        requestOptions: RequestOptions(path: '/x', responseType: type),
        data: data,
      );
      DateTimeInterceptor().onResponse(response, ResponseInterceptorHandler());
      return response;
    }

    test('leaves a file download as bytes', () {
      final bytes = Uint8List.fromList([0, 0, 0, 24, 102, 116, 121, 112]);
      final out = run(ResponseType.bytes, bytes).data;
      expect(out, isA<List<int>>());
      expect(identical(out, bytes), isTrue);
    });

    test('still converts timestamps in a JSON body', () {
      final out = run(ResponseType.json, {'at': '2026-12-15T16:00:00Z'}).data as Map;
      expect(DateTime.parse(out['at'] as String), DateTime.utc(2026, 12, 15, 16).toLocal());
    });
  });
}
