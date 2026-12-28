import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

class _Phone implements FeatureFlagCache {
  Map<String, dynamic>? stored;

  @override
  Future<Map<String, dynamic>?> read() async => stored;
  @override
  Future<void> write(Map<String, dynamic> json) async => stored = json;
  @override
  Future<void> clear() async => stored = null;
}

/// A server on a slow network: each ask waits until the test answers it.
class _SlowServer {
  final asks = <Completer<Map<String, dynamic>>>[];

  Future<Map<String, dynamic>> ask() {
    asks.add(Completer());
    return asks.last.future;
  }

  void answer(int ask, String feature) => asks[ask].complete({'preset': 'pt_module', 'flags': {feature: true}});
}

void main() {
  const firstGym = FeatureFlagKeys.classes;
  const secondGym = FeatureFlagKeys.nutrition;
  late _SlowServer server;
  late _Phone phone;
  late ApiFeatureFlagService flags;

  setUp(() {
    server = _SlowServer();
    phone = _Phone();
    flags = ApiFeatureFlagService(fetch: server.ask, cache: phone);
  });

  test("a slow answer for the person who signed out does not switch their gym's features on again", () async {
    final asked = flags.refresh();
    await flags.clear();
    server.answer(0, firstGym);
    await asked;

    expect(flags.current.isEnabled(firstGym), isFalse);
    expect(phone.stored, isNull, reason: 'the next start would read it back');
  });

  test('the next person sees the features of their own gym, whichever answer comes first', () async {
    final before = flags.refresh();
    await flags.clear();
    final after = flags.refresh();
    expect(server.asks, hasLength(2), reason: 'the new account asks for itself');

    server.answer(1, secondGym);
    expect((await after).isEnabled(secondGym), isTrue);
    server.answer(0, firstGym);
    await before;

    expect(flags.current.isEnabled(secondGym), isTrue);
    expect(flags.current.isEnabled(firstGym), isFalse);
    expect(phone.stored!['flags'], {secondGym: true});
  });

  test('a coach who changes gym while the first gym is still being asked for gets the second one', () async {
    unawaited(flags.refresh());
    final afterTheChange = Future.wait([flags.refresh(), flags.refresh()]);

    server.answer(0, firstGym);
    await pumpEventQueue();
    server.answer(1, secondGym);

    expect((await afterTheChange).every((f) => f.isEnabled(secondGym)), isTrue);
    expect(flags.current.isEnabled(firstGym), isFalse);
    expect(server.asks, hasLength(2), reason: 'however often it is asked meanwhile, once more is enough');
  });

  test('what the phone kept is read back with every switch as it was', () async {
    final asked = flags.refresh();
    server.asks.single.complete({'preset': 'business', 'flags': {firstGym: true, secondGym: false, 'broken': 'yes'}});
    await asked;

    final nextStart = ApiFeatureFlagService(fetch: server.ask, cache: phone);
    final kept = await nextStart.load();

    expect(kept.values, {firstGym: true, secondGym: false});
    expect(kept.preset, 'business');
  });
}
