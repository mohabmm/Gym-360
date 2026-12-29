import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// A server whose switches the test turns.
class _Server implements FeatureFlagService {
  bool nutrition = false;
  int refreshes = 0;
  final pushed = StreamController<FeatureFlags>.broadcast();

  @override
  FeatureFlags current = FeatureFlags.ptDefaults();

  FeatureFlags get _now => FeatureFlags(values: {FeatureFlagKeys.nutrition: nutrition}, preset: 'x', origin: FeatureFlagsOrigin.server);

  @override
  Stream<FeatureFlags> get changes => pushed.stream;
  @override
  Future<FeatureFlags> load() async => current;
  @override
  Future<FeatureFlags> refresh() async {
    refreshes++;
    return current = _now;
  }

  @override
  Future<void> clear() async => current = FeatureFlags.ptDefaults();
  @override
  void dispose() {}
}

late _Server server;
late FeatureFlagsController flags;
bool shown() => flags.state.isEnabled(FeatureFlagKeys.nutrition);

void main() {
  setUp(() {
    server = _Server();
    flags = FeatureFlagsController(server);
  });

  testWidgets('a feature switched on from the admin panel shows within five minutes, or on coming back to the app', (tester) async {
    await flags.start();
    await flags.refresh();
    server.nutrition = true;
    expect(shown(), isFalse);

    await tester.pump(FeatureFlagsController.interval);
    expect(shown(), isTrue);

    server.nutrition = false;
    flags.didChangeAppLifecycleState(AppLifecycleState.paused);
    await tester.pump();
    expect(shown(), isTrue, reason: 'nothing is asked while the app is leaving');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(shown(), isFalse);
    flags.dispose();
  });
  _askingAgainTests();

  testWidgets("signing out forgets this gym's features; after the screen is gone nothing is asked", (tester) async {
    server.nutrition = true;
    await flags.refresh();
    expect(shown(), isTrue);
    await flags.reset();
    expect(shown(), isFalse);
    final asked = server.refreshes;
    flags.didChangeAppLifecycleState(AppLifecycleState.resumed);
    expect(server.refreshes, asked, reason: 'nobody is signed in to ask for');

    flags.dispose();
    FeatureFlagSignals.reportDisabled(FeatureFlagKeys.nutrition);
    server.pushed.add(FeatureFlags.ptDefaults());
    await tester.pump(FeatureFlagsController.interval * 2);
    expect(server.refreshes, asked);
  });

  test('a screen that needs two features stays hidden while one of them is off', () {
    final one = FeatureFlags(
      values: const {FeatureFlagKeys.ptPackages: true, FeatureFlagKeys.nutrition: false},
      preset: 'x',
      origin: FeatureFlagsOrigin.server,
    );
    expect(one.allEnabled(const [FeatureFlagKeys.ptPackages, FeatureFlagKeys.nutrition]), isFalse);
    expect(one.allEnabled(const [FeatureFlagKeys.ptPackages]), isTrue);
  });
}

void _askingAgainTests() {
  testWidgets('asking again every five minutes says nothing to the app while nothing changed', (tester) async {
    await flags.start();
    await flags.refresh();
    var told = -1; // the listener is told the current value once when it is added
    final stop = flags.addListener((_) => told++);

    await tester.pump(FeatureFlagsController.interval * 3);
    expect(told, 0, reason: 'telling it rebuilt the navigation and threw open pages away');

    server.nutrition = true;
    await tester.pump(FeatureFlagsController.interval);
    expect(told, 1);
    stop();
    flags.dispose();
  });

  testWidgets('starting twice does not ask the server twice as often', (tester) async {
    await flags.start();
    await flags.start();
    await flags.refresh();
    await tester.pump(FeatureFlagsController.interval);
    expect(server.refreshes, 2);
    flags.dispose();
  });
}
