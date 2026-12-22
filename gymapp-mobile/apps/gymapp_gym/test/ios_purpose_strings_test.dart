import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Apple rejects an uploaded build when a plugin can reach the camera, microphone or photo
/// library and the iOS settings file does not say why (ITMS-90683). The image picker alone
/// reaches all three, so each must have a sentence here even when the app never records sound.
void main() {
  final plist = File('ios/Runner/Info.plist').readAsStringSync();

  for (final key in const [
    'NSCameraUsageDescription',
    'NSMicrophoneUsageDescription',
    'NSPhotoLibraryUsageDescription',
  ]) {
    test('the iOS settings explain $key', () {
      final sentence = RegExp('<key>$key</key>\\s*<string>([^<]+)</string>').firstMatch(plist)?.group(1) ?? '';

      expect(sentence.trim().length, greaterThan(10), reason: '$key is missing or empty in ios/Runner/Info.plist');
    });
  }
}
