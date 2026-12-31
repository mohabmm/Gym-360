import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../support/readable.dart';
import '../support/test_net.dart';

/// An app whose one page has a field, as each of the three apps wraps its pages.
class _App extends StatelessWidget {
  final TestNet net;
  final String language;
  final Brightness brightness;

  const _App(this.net, {this.language = 'ar', this.brightness = Brightness.light});

  @override
  Widget build(BuildContext context) => ProviderScope(
        overrides: [netWorldProvider.overrideWithValue(net)],
        child: MaterialApp(
          locale: Locale(language),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: ThemeData(brightness: brightness),
          builder: (_, child) => NetStatusFrame(child: child!),
          home: Scaffold(appBar: AppBar(title: const Text('Members')), body: const TextField()),
        ),
      );
}

const _noNetwork = 'مفيش نت. افتح الواي فاي أو الداتا.';
const _noInternet = 'متوصّل بس النت مش شغال. جرّب شبكة تانية أو مكان إشارته أحسن.';
const _serverDown = 'جيم 360 واقف دلوقتي. المشكلة من عندنا، وهيرجع لوحده.';

Future<void> _open(WidgetTester tester, _App app) async {
  tester.view
    ..physicalSize = const Size(360, 740)
    ..devicePixelRatio = 1
    ..padding = const FakeViewPadding(top: 40);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(app);
  await tester.pumpAndSettle();
}

Future<void> _later(WidgetTester tester, [Duration time = const Duration(seconds: 6)]) async {
  await tester.pump(time);
  await tester.pumpAndSettle();
}

double _topOfPage(WidgetTester tester) => tester.getTopLeft(find.byType(Scaffold)).dy;

void main() {
  group('what it says', _wordsTests);
  group('while the app is used', _useTests);
  group('for everybody', _everybodyTests);
}

void _wordsTests() {
  testWidgets('with a good net there is nothing to see, and the page has the whole screen', (tester) async {
    await _open(tester, _App(TestNet()));

    expect(find.byIcon(Icons.wifi_off_rounded), findsNothing);
    expect(_topOfPage(tester), 0);
  });

  final cases = {
    'no network': (TestNet(network: false), _noNetwork, 'No internet. Connect to Wi-Fi or mobile data.'),
    'a network with no internet': (TestNet(internet: false), _noInternet, 'Connected, but there is no internet. Try another network or a spot with better signal.'),
    'our server down': (TestNet(server: false), _serverDown, "Gym 360 is down right now. The problem is on our side, and it will come back by itself."),
  };
  for (final MapEntry(key: name, value: (net, ar, en)) in cases.entries) {
    testWidgets('$name is told in both languages, already when the app opens', (tester) async {
      await _open(tester, _App(net));
      expect(find.text(ar), findsOneWidget);
      await _open(tester, _App(net, language: 'en'));
      expect(find.text(en), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  }
}

void _useTests() {
  testWidgets('the net goes while somebody is typing: the page moves down, whole, and what was typed stays', (tester) async {
    final net = TestNet();
    await _open(tester, _App(net));
    await tester.enterText(find.byType(TextField), 'Mona Hassan');
    net.drop();
    await _later(tester);

    final line = tester.getRect(find.ancestor(of: find.text(_noNetwork), matching: find.byType(Material)).first);
    expect(line.top, 0, reason: 'it has the clock of the phone on it');
    expect(tester.getTopLeft(find.text(_noNetwork)).dy, greaterThanOrEqualTo(40), reason: 'its words are under the clock');
    expect(_topOfPage(tester), line.bottom);
    expect(tester.getSize(find.byType(AppBar)).height, kToolbarHeight, reason: 'the clock is not made room for twice');
    expect(find.text('Mona Hassan'), findsOneWidget);
    expect(tester.testTextInput.isVisible, isTrue, reason: 'the keyboard stays');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the net is back: it says so for a moment, then the page has the whole screen again', (tester) async {
    final net = TestNet(network: false);
    await _open(tester, _App(net));
    net.join();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('النت رجع.'), findsOneWidget);
    expect(find.text(_noNetwork), findsNothing);

    await _later(tester);
    expect(find.text('النت رجع.'), findsNothing);
    expect(_topOfPage(tester), 0);
  });

  testWidgets('our server coming back is not "the net is back"', (tester) async {
    final net = TestNet(server: false);
    await _open(tester, _App(net));
    net.server = true;
    await tester.pump(NetMonitor.askAgainAfter);
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('جيم 360 رجع يشتغل.'), findsOneWidget);
    await _later(tester);
  });

  testWidgets('it stays in sight over a window and a sheet', (tester) async {
    final net = TestNet();
    await _open(tester, _App(net));
    final page = tester.element(find.byType(TextField));
    showModalBottomSheet<void>(context: page, builder: (_) => const Text('sheet'));
    net.drop();
    await _later(tester);

    expect(find.text('sheet'), findsOneWidget);
    expect(find.text(_noNetwork).hitTestable(), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}

void _everybodyTests() {
  testWidgets('a screen reader is told by itself', (tester) async {
    final handle = tester.ensureSemantics();
    await _open(tester, _App(TestNet(network: false)));

    expect(tester.getSemantics(find.text(_noNetwork)), isSemantics(label: _noNetwork, isLiveRegion: true));
    handle.dispose();
    await tester.pumpWidget(const SizedBox());
  });

  for (final brightness in Brightness.values) {
    testWidgets('it reads well on a small phone with big letters, in the ${brightness.name} look', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      for (final net in [TestNet(network: false), TestNet(internet: false), TestNet(server: false)]) {
        await _open(tester, _App(net, brightness: brightness));
        expect(find.textContaining(RegExp('نت|جيم 360')), findsOneWidget);
        expect(hardToRead(tester, least: 4.5), isEmpty);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      }
    });
  }

  testWidgets('the clock of the phone is light on the dark line', (tester) async {
    await _open(tester, _App(TestNet(network: false)));

    expect(SystemChrome.latestStyle?.statusBarIconBrightness, Brightness.light);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('leaving the app stops the asking, coming back asks at once', (tester) async {
    final net = TestNet(network: false);
    await _open(tester, _App(net));
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
      ..handleAppLifecycleStateChanged(AppLifecycleState.paused);
    net
      ..network = true
      ..asked = 0;
    await tester.pump(const Duration(minutes: 2));
    expect(net.asked, 0);

    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('النت رجع.'), findsOneWidget);
    await _later(tester);
  });
}
