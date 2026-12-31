import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// The tablet's network, as the phone system reports it.
class _Network implements Connectivity {
  _Network(this.now);

  Object now;
  final changes = StreamController<ConnectivityResult>.broadcast();

  @override
  Future<ConnectivityResult> checkConnectivity() async => now as ConnectivityResult;

  @override
  Stream<ConnectivityResult> get onConnectivityChanged => changes.stream;
}

class _NoAnswer implements Connectivity {
  @override
  Future<ConnectivityResult> checkConnectivity() => Future.error(Exception('no such part on this phone'));

  @override
  Stream<ConnectivityResult> get onConnectivityChanged => const Stream.empty();
}

void main() {
  late _Network network;
  late ConnectivityService service;
  late List<bool> told;

  Future<void> start(ConnectivityResult now) async {
    network = _Network(now);
    service = ConnectivityService(connectivity: network);
    told = [];
    service.onConnectivityChanged.listen(told.add);
    await service.initialize();
    await pumpEventQueue();
  }

  Future<void> goes(ConnectivityResult result) async {
    network.changes.add(result);
    await pumpEventQueue();
  }

  test('the kiosk hears once that the network is gone, and once that it is back', () async {
    await start(ConnectivityResult.wifi);
    await goes(ConnectivityResult.none);
    await goes(ConnectivityResult.none);
    await goes(ConnectivityResult.mobile);
    await goes(ConnectivityResult.wifi);

    expect(told, [true, false, true]);
    expect(service.isConnected, isTrue);
  });

  test('it starts knowing there is no network', () async {
    await start(ConnectivityResult.none);

    expect(service.isConnected, isFalse);
    expect(told, [false]);
  });

  // A tablet on a VPN (or an iPad's "other" network) counted as offline: check-ins kept while the
  // network was down were not sent when it came back.
  test('a network over a VPN is a network', () async {
    await start(ConnectivityResult.none);
    await goes(ConnectivityResult.vpn);
    await goes(ConnectivityResult.none);
    await goes(ConnectivityResult.other);

    expect(told, [false, true, false, true]);
  });

  // From the phone's own data to the gym's Wi-Fi: connected all the time, and the Wi-Fi may lead nowhere.
  test('changing from one network to another is told to whoever asks for every change', () async {
    await start(ConnectivityResult.mobile);
    final every = <bool>[];
    service.networkChanges.listen(every.add);
    await goes(ConnectivityResult.wifi);
    await goes(ConnectivityResult.none);

    expect(every, [true, false]);
    expect(told, [true, false]);
  });

  test('a phone that cannot tell its network counts as connected', () async {
    final silent = ConnectivityService(connectivity: _NoAnswer());
    await silent.initialize();

    expect(silent.isConnected, isTrue);
  });

  test('closing the screen, even before the first answer, ends it quietly', () async {
    await start(ConnectivityResult.wifi);
    service.dispose();
    await goes(ConnectivityResult.none);
    expect(network.changes.hasListener, isFalse);

    final closedEarly = ConnectivityService(connectivity: network);
    final starting = closedEarly.initialize();
    closedEarly.dispose();
    await starting;
    expect(network.changes.hasListener, isFalse);
  });
}
