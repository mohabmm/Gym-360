// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Stands in for the parts of a real phone the apps talk to (key store, folders, gallery, links).
/// Everything else in a live run is the real app.
void installPhonePlugins(Directory home) {
  FlutterSecureStorage.setMockInitialValues({});
  PackageInfo.setMockInitialValues(
      appName: 'Gym 360', packageName: 'live', version: '1.0.0', buildNumber: '1', buildSignature: '');
  _answer('plugins.flutter.io/path_provider', (_) => home.path);
  _answer('dev.fluttercommunity.plus/connectivity', (_) => 'wifi');
  _answer('plugins.flutter.io/url_launcher', (call) {
    printOnFailure('opened ${call.arguments}');
    return true;
  });
  _answer('dev.fluttercommunity.plus/share', (_) => 'shared');
  _answer('plugins.flutter.io/image_picker', (_) => Platform.environment['LIVE_PHOTO']);
}

void _answer(String channel, Object? Function(MethodCall call) answer) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(MethodChannel(channel), (call) async => answer(call));
}
