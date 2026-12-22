import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/providers.dart';

/// Phone screens the desk app must fit: a small old iPhone, a common Android, a current iPhone.
const smallPhone = Size(320, 568);
const androidPhone = Size(360, 640);
const bigPhone = Size(390, 844);

/// iPad screens the desk app must fit, standing up and lying on its side: the mini, the
/// common 11-inch one and the large Pro.
const ipadSizes = [
  Size(744, 1133),
  Size(1133, 744),
  Size(820, 1180),
  Size(1180, 820),
  Size(1024, 1366),
  Size(1366, 1024),
];

/// A name long enough to break a row that does not wrap or shorten its text.
const longArabicName = 'عبدالرحمن عبدالعزيز المنصوري الشرقاوي';
const longEnglishName = 'Abdelrahman Abdelaziz Elmansoury Elsharkawy';

/// PT gym flags: the preset the demo gym runs on, with every desk follow-up list switched on.
class DeskFlags implements FeatureFlagService {
  final Map<String, bool> extra;
  const DeskFlags([this.extra = const {}]);

  @override
  FeatureFlags get current {
    final defaults = FeatureFlags.ptDefaults();
    return FeatureFlags(
      values: {
        ...defaults.values,
        FeatureFlagKeys.ptPackages: true,
        FeatureFlagKeys.ptTrialEndAlerts: true,
        FeatureFlagKeys.ptPackageInterest: true,
        FeatureFlagKeys.ptDualSessionLogging: true,
        FeatureFlagKeys.ptOwnerDashboard: true,
        ...extra,
      },
      preset: defaults.preset,
      origin: defaults.origin,
    );
  }

  @override
  Stream<FeatureFlags> get changes => const Stream.empty();
  @override
  Future<FeatureFlags> load() async => current;
  @override
  Future<FeatureFlags> refresh() async => current;
  @override
  Future<void> clear() async {}
  @override
  void dispose() {}
}

/// A signed-in desk user with the given staff role.
class DeskAuth extends AuthNotifier {
  final String role;
  DeskAuth([this.role = 'owner']);

  @override
  Future<AuthState> build() async =>
      AuthState(status: AuthStatus.authenticated, currentGymId: 'gym-1', staffRole: role);
}

/// How the screen is shown: which phone, how large the user set the text, which language.
class PhoneSetup {
  final Size size;
  final double textScale;
  final String locale;

  const PhoneSetup({this.size = smallPhone, this.textScale = 1.3, this.locale = 'ar'});
}

/// Shows [screen] as the real app would on a phone: the app theme, Arabic by default, larger
/// text, and the desk signed in. An overflow fails the test by itself.
Future<void> pumpOnPhone(
  WidgetTester tester,
  Widget screen, {
  List<Override> overrides = const [],
  PhoneSetup phone = const PhoneSetup(),
}) async {
  tester.view.physicalSize = phone.size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final isArabic = phone.locale == 'ar';
  await tester.pumpWidget(ProviderScope(
    overrides: [
      featureFlagServiceProvider.overrideWithValue(const DeskFlags()),
      authProvider.overrideWith(DeskAuth.new),
      currentGymIdProvider.overrideWithValue('gym-1'),
      ...overrides,
    ],
    child: MaterialApp.router(
      routerConfig: GoRouter(
        routes: [GoRoute(path: '/', builder: (_, __) => screen)],
        errorBuilder: (_, state) => Scaffold(body: Text('opened ${state.uri}')),
      ),
      theme: AppTheme.light(isArabic: isArabic),
      locale: Locale(phone.locale),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(phone.textScale)),
        child: child!,
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

/// One test per screen, phone size and language: the screen is shown with large text, and a
/// row that runs off the screen fails the test.
void testScreensFitPhones(
  Map<String, Widget Function()> screens, {
  required List<Override> overrides,
  List<Size> sizes = const [smallPhone, androidPhone, bigPhone],
}) {
  for (final screen in screens.entries) {
    for (final size in sizes) {
      for (final locale in const ['ar', 'en']) {
        testWidgets('${screen.key} fits a ${size.width.toInt()}x${size.height.toInt()} screen ($locale)', (tester) async {
          await pumpOnPhone(tester, screen.value(), overrides: overrides, phone: PhoneSetup(size: size, locale: locale));

          expect(tester.takeException(), isNull);
        });
      }
    }
  }
}
