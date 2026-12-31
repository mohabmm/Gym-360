import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../support/test_net.dart';

/// Runs [body] on a phone in [net] whose app is open, with the clock in the test's hands.
void _open(TestNet net, void Function(FakeAsync time, NetMonitor monitor) body) {
  fakeAsync((time) {
    final monitor = NetMonitor(net)..watch();
    time.flushMicrotasks();
    body(time, monitor);
    monitor.dispose();
    time.flushTimers();
  });
}

void main() {
  group('what is wrong', () {
    final cases = {
      'everything works': (TestNet(), NetStatus.online),
      'no network at all': (TestNet(network: false), NetStatus.noNetwork),
      'a Wi-Fi with no internet behind it': (TestNet(internet: false), NetStatus.noInternet),
      'the internet works and Gym 360 does not answer': (TestNet(server: false), NetStatus.serverDown),
    };
    for (final MapEntry(key: name, value: (net, status)) in cases.entries) {
      test('$name, already when the app opens', () => _open(net, (_, monitor) => expect(monitor.status, status)));
    }
  });

  test('a request that fails is told why, and the app knows it from then on', () {
    final net = TestNet();
    _open(net, (time, monitor) {
      net.internet = false;
      NetStatus? told;
      monitor.requestFailed().then((status) => told = status);
      time.flushMicrotasks();

      expect(told, NetStatus.noInternet);
      expect(monitor.status, NetStatus.noInternet);
    });
  });

  test('one request that fails while all is well says nothing about the net', () {
    _open(TestNet(), (time, monitor) {
      NetStatus? told;
      monitor.requestFailed().then((status) => told = status);
      time.flushMicrotasks();

      expect(told, NetStatus.online);
    });
  });

  test('many requests failing together ask the world once', () {
    final net = TestNet();
    _open(net, (time, monitor) {
      net
        ..network = false
        ..asked = 0;
      for (var i = 0; i < 5; i++) {
        monitor.requestFailed();
      }
      time.flushMicrotasks();

      expect(net.asked, 1);
    });
  });

  // Walking from the Wi-Fi to the phone's own data loses the network for a moment.
  test('a network lost for a moment is not told; one that stays lost is', () {
    final net = TestNet();
    _open(net, (time, monitor) {
      net.drop();
      time.elapse(const Duration(seconds: 1));
      expect(monitor.status, NetStatus.online);
      net.join();
      time.elapse(const Duration(seconds: 10));
      expect(monitor.status, NetStatus.online);

      net.drop();
      time.elapse(const Duration(seconds: 3));
      expect(monitor.status, NetStatus.noNetwork);
    });
  });

  test('when the network is back the app knows at once', () {
    final net = TestNet(network: false);
    _open(net, (time, monitor) {
      net.join();
      time.flushMicrotasks();

      expect(monitor.status, NetStatus.online);
    });
  });

  test('joining a Wi-Fi with no internet is noticed without waiting for a request to fail', () {
    final net = TestNet();
    _open(net, (time, monitor) {
      net
        ..internet = false
        ..join();
      time.flushMicrotasks();

      expect(monitor.status, NetStatus.noInternet);
    });
  });

  test('while something is wrong it keeps asking, and stops once all is well', () {
    final net = TestNet(server: false);
    _open(net, (time, monitor) {
      net.server = true;
      time.elapse(NetMonitor.askAgainAfter);
      expect(monitor.status, NetStatus.online);

      net.asked = 0;
      time.elapse(const Duration(minutes: 5));
      expect(net.asked, 0, reason: 'a phone with a good net is left alone');
    });
  });

  test('an answer from the server ends it, also when an older question still says otherwise', () {
    final net = TestNet(internet: false);
    _open(net, (time, monitor) {
      final slowly = net.slowly = Completer<void>();
      time.elapse(NetMonitor.askAgainAfter);
      monitor.requestAnswered();
      expect(monitor.status, NetStatus.online);

      slowly.complete();
      time.flushMicrotasks();
      expect(monitor.status, NetStatus.online);
    });
  });

  test('in the background nothing is asked; coming back asks at once', () {
    final net = TestNet(network: false);
    _open(net, (time, monitor) {
      monitor.appLeft();
      net.asked = 0;
      time.elapse(const Duration(minutes: 10));
      expect(net.asked, 0);

      net.network = true;
      monitor.appBack();
      time.flushMicrotasks();
      expect(monitor.status, NetStatus.online);
    });
  });

  test('a question still open when the app is left is the last one', () {
    final net = TestNet(network: false);
    _open(net, (time, monitor) {
      net.slowly = Completer<void>();
      monitor.requestFailed();
      time.elapse(NetMonitor.askAgainAfter);
      monitor.appLeft();
      net.slowly!.complete();
      net
        ..slowly = null
        ..asked = 0;
      time.elapse(const Duration(minutes: 10));

      expect(net.asked, 0);
    });
  });

  test('the net lost just as the app is left is told on coming back', () {
    final net = TestNet();
    _open(net, (time, monitor) {
      net.drop();
      time.flushMicrotasks();
      monitor.appLeft();
      time.elapse(const Duration(minutes: 5));
      monitor.appBack();
      time.flushMicrotasks();

      expect(monitor.status, NetStatus.noNetwork);
    });
  });

  // On a weak signal one question gets lost now and then: that is not our server being down.
  test('the server is called down only when it does not answer twice', () {
    final net = TestNet();
    _open(net, (time, monitor) {
      net.missesNext = 1;
      monitor.requestFailed();
      time.flushMicrotasks();
      expect(monitor.status, NetStatus.online);

      net.missesNext = 2;
      monitor.requestFailed();
      time.flushMicrotasks();
      expect(monitor.status, NetStatus.serverDown);
    });
  });

  test('a request that outlives the app asks nothing', () async {
    final net = TestNet();
    final monitor = NetMonitor(net);
    await monitor.watch();
    monitor.dispose();
    net.asked = 0;

    expect((monitor.status, await monitor.requestFailed(), net.asked), (NetStatus.online, NetStatus.online, 0));
  });

  test('before the app is on screen nothing is asked and nothing is claimed', () {
    fakeAsync((time) {
      final net = TestNet(network: false);
      final monitor = NetMonitor(net);
      NetStatus? told;
      monitor.requestFailed().then((status) => told = status);
      time.flushMicrotasks();

      expect(told, NetStatus.online);
      expect(net.asked, 0);
      monitor.dispose();
    });
  });

  group('opening the app with a profile kept on the phone', () {
    Future<String> profile(NetMonitor monitor, Completer<String> answer) => monitor.unlessCutOff(() => answer.future);

    test('a gym Wi-Fi with no internet does not hold the first screen until the request gives up', () {
      _open(TestNet(internet: false), (time, monitor) {
        Object? failed;
        profile(monitor, Completer()).catchError((Object e) {
          failed = e;
          return '';
        });
        time.flushMicrotasks();

        expect(failed, isA<UnreachableException>().having((e) => e.net, 'net', NetStatus.noInternet));
      });
    });

    test('known to be cut off, nothing is sent', () {
      _open(TestNet(network: false), (time, monitor) {
        var sent = false;
        monitor.unlessCutOff(() async => sent = true).catchError((Object _) => false);
        time.flushMicrotasks();

        expect(sent, isFalse);
      });
    });

    test('with a good net the answer comes through, late or not, and so does a refusal', () {
      _open(TestNet(), (time, monitor) {
        final answer = Completer<String>(), refusal = Completer<String>();
        String? got;
        Object? failed;
        profile(monitor, answer).then((name) => got = name);
        profile(monitor, refusal).catchError((Object e) {
          failed = e;
          return '';
        });
        time.elapse(const Duration(seconds: 15));
        answer.complete('Mona');
        refusal.completeError(const UnauthorizedException());
        time.flushMicrotasks();

        expect(got, 'Mona');
        expect(failed, isA<UnauthorizedException>());
      });
    });

    test('the net going while the profile is on its way ends the wait too', () {
      final net = TestNet();
      _open(net, (time, monitor) {
        Object? failed;
        profile(monitor, Completer()).catchError((Object e) {
          failed = e;
          return '';
        });
        net.drop();
        time.elapse(const Duration(seconds: 3));

        expect(failed, isA<UnreachableException>());
      });
    });
  });
}
