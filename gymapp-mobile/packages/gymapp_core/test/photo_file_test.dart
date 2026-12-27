import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// Photo files as phones make them (the server is tested with the same ones).
Uint8List _photo(String name) => File('test/fixtures/photos/$name').readAsBytesSync();

bool _has(Uint8List file, String text) => latin1.decode(file).contains(text);

final _today = DateTime(2026, 12, 27, 13);

void main() {
  group('the day a photo was taken', () {
    test('is read from what an iPhone and an Android write', () {
      expect(PhotoFile(_photo('iphone.jpg')).takenOn(today: _today), DateTime(2026, 9, 3));
      expect(PhotoFile(_photo('android.jpg')).takenOn(today: _today), DateTime(2026, 10, 11));
      expect(PhotoFile(_photo('progressive.jpg')).takenOn(today: _today), DateTime(2026, 9, 3));
    });

    test('the day it was edited or saved is not that day', () {
      expect(_has(_photo('no_capture_day.jpg'), '2026:12:20'), isTrue, reason: 'the day it was edited');
      expect(PhotoFile(_photo('no_capture_day.jpg')).takenOn(today: _today), isNull);
    });

    for (final name in ['chat_app.jpg', 'bad_clock.jpg', 'screenshot.png']) {
      test('$name has none', () => expect(PhotoFile(_photo(name)).takenOn(today: _today), isNull));
    }

    test('a day that has not come yet is a wrong clock', () {
      expect(PhotoFile(_photo('iphone.jpg')).takenOn(today: DateTime(2026, 9, 2, 23)), isNull);
      expect(PhotoFile(_photo('iphone.jpg')).takenOn(today: DateTime(2026, 9, 3)), DateTime(2026, 9, 3));
    });

    test('a file cut short or no photo at all has none, without an error', () {
      final photo = _photo('iphone.jpg');
      for (var length = 0; length < photo.length; length += 7) {
        PhotoFile(Uint8List.sublistView(photo, 0, length)).takenOn(today: _today);
      }
      expect(PhotoFile(Uint8List.fromList('not a photo'.codeUnits)).takenOn(today: _today), isNull);
    });
  });

  group('what is sent', () {
    for (final (name, written) in [
      ('iphone.jpg', 'Apple'),
      ('android.jpg', 'Cairo gym'),
      ('progressive.jpg', 'Apple'),
      ('motion_photo.jpg', 'MotionPhoto_Data'),
    ]) {
      test('$name goes without the place, the time and the phone', () {
        expect(_has(_photo(name), written), isTrue);
        final sent = PhotoFile(_photo(name)).withoutNotes();
        expect((_has(sent, written), _has(sent, '2026:')), (false, false));
      });
    }

    testWidgets('the picture still opens, the right way up', (tester) async {
      Future<(int, int)> size(Uint8List file) async {
        final frame = await (await ui.instantiateImageCodec(file)).getNextFrame();
        return (frame.image.width, frame.image.height);
      }

      await tester.runAsync(() async {
        // Stored lying down (64 by 48), shown standing.
        expect(await size(PhotoFile(_photo('iphone.jpg')).withoutNotes()), (48, 64));
        expect(await size(PhotoFile(_photo('android.jpg')).withoutNotes()), (64, 48));
      });
      expect(_has(PhotoFile(_photo('iphone.jpg')).withoutNotes(), 'ICC_PROFILE'), isTrue);
    });

    test('a file with no notes, or that is no JPEG, goes as it is', () {
      for (final name in ['chat_app.jpg', 'screenshot.png']) {
        expect(PhotoFile(_photo(name)).withoutNotes(), _photo(name));
      }
    });
  });
}
