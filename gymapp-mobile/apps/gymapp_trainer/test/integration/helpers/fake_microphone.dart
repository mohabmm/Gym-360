import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:record/record.dart';

/// The phone's microphone: [allowed] or not, writing a small file when it stops.
class FakeMicrophone extends Fake implements RecordPlatform {
  bool allowed = true;
  bool taken = false;
  int starts = 0;
  String? path;

  @override
  Future<void> create(String recorderId) async {}
  @override
  Future<bool> hasPermission(String recorderId, {bool request = true}) async => allowed;
  @override
  Future<void> start(String recorderId, RecordConfig config, {required String path}) async {
    if (taken) throw PlatformException(code: 'record', message: 'in use');
    starts++;
    this.path = path;
  }

  @override
  Future<String?> stop(String recorderId) async => path;
  @override
  Future<void> dispose(String recorderId) async {}
  @override
  Stream<RecordState> onStateChanged(String recorderId) => const Stream.empty();
}
