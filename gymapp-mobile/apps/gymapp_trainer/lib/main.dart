import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'core/first_password.dart';
import 'core/pages_stay_fresh.dart';
import 'core/providers.dart';
import 'core/feature_flags.dart';
import 'core/push_routes.dart';
import 'core/router.dart';

Future<void> main() async {
  // The web only: keep this app's login apart from the other apps on the same site.
  SecureStorageService.useWebNamespace('gymapp-trainer');

  // Build telemetry first so the global error handlers wired by
  // runWithTelemetry can capture failures from the rest of startup too.
  final telemetry = TelemetryService(
    appName: 'gymapp-trainer',
    baseUrl: ApiBaseUrl.resolve(),
    storage: SecureStorageService(),
  );

  await runWithTelemetry('gymapp-trainer', telemetry, () async {
    WidgetsFlutterBinding.ensureInitialized();

    // Load Arabic + English date/time symbols so DateFormat and table_calendar
    // can render weekday/month names in the app locale instead of English.
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');

  // Firebase initialization (gracefully skip if not configured in dev).
  // Without google-services.json this throws; FCMService treats that as "FCM off".
  // Push is off on the web build, so it skips loading the Firebase JS SDK.
  try {
    if (!kIsWeb) await Firebase.initializeApp();
  } catch (e) {
    debugPrint('[main] Firebase.initializeApp failed: $e — running without FCM.');
  }

  // Hive initialization for local caching
  await Hive.initFlutter();
  await Hive.openBox(StorageKeys.userBox);
  await Hive.openBox(StorageKeys.gymBox);
  await Hive.openBox(StorageKeys.planFeaturesBox);
  await Hive.openBox(HiveFeatureFlagCache.boxName);
  await Hive.openBox(StorageKeys.offlineQueueBox);
  await Hive.openBox(StorageKeys.settingsBox);
  await Hive.openBox(StorageKeys.workoutCacheBox);
  await WebCacheOwner.claim('gymapp-trainer', const [
    StorageKeys.userBox,
    StorageKeys.gymBox,
    StorageKeys.planFeaturesBox,
    HiveFeatureFlagCache.boxName,
    StorageKeys.offlineQueueBox,
    StorageKeys.workoutCacheBox,
    StorageKeys.telemetryQueueBox,
  ]);

    // Force portrait orientation
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);

    // Gather device/app context + start the flush timer + reflush any queued
    // records from a previous session. Never throws.
    await telemetry.init();

    runApp(
      ProviderScope(
        overrides: [
          telemetryServiceProvider.overrideWithValue(telemetry),
          featureFlagServiceProvider.overrideWith(createTrainerFeatureFlagService),
        ],
        child: const TrainerFeatureFlagsSync(child: TrainerPushTapRouter(child: GymAppTrainer())),
      ),
    );
  });
}

class GymAppTrainer extends ConsumerWidget {
  const GymAppTrainer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    ref.watch(pagesStayFreshProvider);
    final locale = ref.watch(localeProvider);
    final themeMode = ref.watch(themeModeProvider);
    final branding = ref.watch(gymBrandingProvider);
    final isArabic = locale.languageCode == 'ar';

    return MaterialApp.router(
      title: isArabic ? AppConstants.appNameAr : AppConstants.appName,
      debugShowCheckedModeBanner: false,
      routerConfig: router,
      locale: locale,
      supportedLocales: const [
        Locale('ar'),
        Locale('en'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: AppTheme.light(
        isArabic: isArabic,
        branding: branding,
      ),
      darkTheme: AppTheme.dark(
        isArabic: isArabic,
        branding: branding,
      ),
      themeMode: themeMode,
      builder: (_, child) => NetStatusFrame(child: _WhileGymRuns(child: child ?? const SizedBox.shrink())),
    );
  }
}

/// The app itself, or what a suspended gym's coaches see in its place.
class _WhileGymRuns extends ConsumerWidget {
  final Widget child;

  const _WhileGymRuns({required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(gymSuspensionProvider)) return const GymSuspensionOverlay();
    final isArabic = ref.watch(localeProvider).languageCode == 'ar';
    return Directionality(
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: FirstPasswordGate(child: child),
    );
  }
}
