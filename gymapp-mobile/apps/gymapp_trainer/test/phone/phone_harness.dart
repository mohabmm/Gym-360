import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// A phone the coach app is checked on. The default is the hardest case we support: a small
/// screen (320x568), Arabic, and the system text size turned up to 130%.
class Phone {
  final Size size;
  final double textScale;
  final String locale;

  const Phone({this.size = const Size(320, 568), this.textScale = 1.3, this.locale = 'ar'});

  /// The most common budget Android size.
  static const android = Phone(size: Size(360, 640));

  /// A current iPhone at the normal text size.
  static const iphone = Phone(size: Size(390, 844), textScale: 1);
}

/// A long Arabic client name: four words, as on many Egyptian IDs.
const longClientName = 'عبدالرحمن محمد عبدالعزيز الشرقاوي';

/// The pt_module defaults, as a PT gym has them.
class PtFlags implements FeatureFlagService {
  @override
  FeatureFlags get current => FeatureFlags.ptDefaults();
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

/// A PT gym that also takes bookings, so Home shows today's schedule.
class BookingFlags extends PtFlags {
  @override
  FeatureFlags get current => FeatureFlags(
        values: {...super.current.values, FeatureFlagKeys.schedulingBooking: true},
        preset: 'test',
        origin: FeatureFlagsOrigin.server,
      );
}

/// Pumps [home] on [phone]. A widget that does not fit shows up as an overflow error, which
/// `tester.takeException()` returns.
Future<void> pumpOnPhone(WidgetTester tester, Widget home, {Phone phone = const Phone(), List<Override> overrides = const []}) async {
  tester.view.physicalSize = phone.size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: overrides,
    child: MaterialApp(
      locale: Locale(phone.locale),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(phone.textScale)),
        child: child!,
      ),
      home: home,
    ),
  ));
  await tester.pumpAndSettle();
}

/// A page with one button that opens [sheet] the way the app opens its tall sheets.
class SheetOpener extends StatelessWidget {
  final Widget sheet;
  const SheetOpener({super.key, required this.sheet});

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              useSafeArea: true,
              showDragHandle: true,
              builder: (_) => sheet,
            ),
            child: const Text('open'),
          ),
        ),
      );
}
