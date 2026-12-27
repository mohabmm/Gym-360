import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/providers.dart';

import '../features/home/journey_fixtures.dart';

/// A phone a screen is checked on, in logical pixels.
class Phone {
  final String name;
  final Size size;

  const Phone(this.name, this.size);

  static const smallIphone = Phone('320x568', Size(320, 568));
  static const smallAndroid = Phone('360x640', Size(360, 640));
  static const iphone = Phone('390x844', Size(390, 844));

  static const all = [smallIphone, smallAndroid, iphone];
}

/// A screen as a member with large text sees it: Arabic by default, text [textScale] times the
/// normal size, light or dark. The test font is wider than a real one, so a pass here is a safe pass.
class PhoneScene {
  final Widget screen;
  final List<Override> overrides;
  final Locale locale;
  final Brightness brightness;
  final double textScale;

  const PhoneScene(
    this.screen, {
    this.overrides = const [],
    this.locale = const Locale('ar'),
    this.brightness = Brightness.light,
    this.textScale = 1.3,
  });

  /// Pumps the screen on [phone]. A layout overflow fails the test by itself.
  Future<void> show(WidgetTester tester, Phone phone) async {
    tester.view.physicalSize = phone.size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    _noteLayoutErrors();
    await tester.pumpWidget(ProviderScope(
      overrides: [featureFlagServiceProvider.overrideWithValue(FakeFlags()), ...overrides],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: locale,
        supportedLocales: const [Locale('en'), Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: ThemeData(useMaterial3: true, colorSchemeSeed: AppColors.primary, brightness: brightness),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: screen,
      ),
    ));
    await tester.pumpAndSettle();
  }
}

/// Runs [body] once per phone size, as one test each.
void onEveryPhone(String description, Future<void> Function(WidgetTester tester, Phone phone) body) {
  for (final phone in Phone.all) {
    testWidgets('$description (${phone.name})', (tester) => body(tester, phone));
  }
}

/// The member the screens are shown to: signed in, with a long name and a long member number.
class SignedInMember extends AuthNotifier {
  @override
  Future<AuthState> build() async => const AuthState(
        status: AuthStatus.authenticated,
        user: longNamedMember,
        currentGymId: 'g1',
      );
}

const longNamedMember = UserModel(
  id: 'm1',
  email: 'abdelrahman.elmansoury.the.long.one@example.com',
  firstName: 'عبدالرحمن عبدالعزيز',
  lastName: 'المنصوري الشرقاوي Elmansoury',
  role: 'Member',
  memberNumber: '100245',
);

final _layoutNotes = <String>[];

/// Keeps the full text of every Flutter error (which widget, by how much) for [expectFits].
void _noteLayoutErrors() {
  _layoutNotes.clear();
  final report = FlutterError.onError;
  FlutterError.onError = (details) {
    _layoutNotes.add(details.toString());
    report?.call(details);
  };
  addTearDown(() => FlutterError.onError = report);
}

/// Nothing ran off the screen or failed to lay out; on failure, says which widget and by how much.
void expectFits(WidgetTester tester) {
  expect(tester.takeException(), isNull, reason: _layoutNotes.join('\n'));
}

/// Scrolls the screen's main list to its end, so the rows below the fold are laid out too.
Future<void> scrollThrough(WidgetTester tester) async {
  final list = find.byType(Scrollable);
  if (list.evaluate().isEmpty) return;
  for (var i = 0; i < 25; i++) {
    await tester.drag(list.first, const Offset(0, -350), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 50));
  }
  await tester.pumpAndSettle();
}
