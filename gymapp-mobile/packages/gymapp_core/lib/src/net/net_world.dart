import 'dart:async';

import 'package:dio/dio.dart';

import '../services/connectivity_service.dart';
import 'internet_probe.dart' if (dart.library.js_interop) 'internet_probe_web.dart';

/// Everything outside the app that [NetMonitor] asks: the phone, the server and the internet itself.
abstract class NetWorld {
  /// Starts listening to the phone.
  Future<void> open();
  void close();

  /// The phone is on some network. It does not promise internet.
  bool get hasNetwork;
  Stream<bool> get networkChanges;

  /// Whether Gym 360 answers, and whether the internet does. Neither throws, and each gives up in seconds.
  Future<bool> serverAnswers();
  Future<bool> internetAnswers();
}

/// The real one.
class PhoneNetWorld implements NetWorld {
  /// The server gets longer than the internet: on a weak signal both are slow, and the server must
  /// not be called down because it was the slower of the two.
  static const _serverPatience = Duration(seconds: 6);

  final ConnectivityService _phone;
  final Uri _health;
  final Dio _dio;
  final Future<bool> Function() _internet;

  PhoneNetWorld({required String apiBaseUrl, ConnectivityService? phone, Future<bool> Function()? internet})
      : _phone = phone ?? ConnectivityService(),
        _health = Uri.parse(apiBaseUrl).resolve('/health/live'),
        _internet = internet ?? internetIsThere,
        _dio = Dio(BaseOptions(
          connectTimeout: _serverPatience,
          receiveTimeout: _serverPatience,
          validateStatus: (_) => true,
        ));

  @override
  Future<void> open() => _phone.initialize();

  @override
  void close() {
    _phone.dispose();
    _dio.close(force: true);
  }

  @override
  bool get hasNetwork => _phone.isConnected;

  @override
  Stream<bool> get networkChanges => _phone.networkChanges;

  /// Its own page says 200 only while it runs; the proxy in front of a stopped server says 404 or 502.
  @override
  Future<bool> serverAnswers() async {
    try {
      final answer = await _dio.getUri<Object?>(_health).timeout(_serverPatience);
      return answer.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> internetAnswers() => _internet();
}
