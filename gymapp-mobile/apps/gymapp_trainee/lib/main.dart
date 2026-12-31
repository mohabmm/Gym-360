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
import 'core/feature_flags.dart';
import 'core/member_data.dart';
import 'core/providers.dart';
import 'core/push_tap_navigator.dart';
import 'core/router.dart';
import 'core/trial_complete_auto_open.dart';

Future<void> main() async {
  // The web only: keep this app's login apart from the other apps on the same site.
  SecureStorageService.useWebNamespace('gymapp-trainee');

  final telemetry = TelemetryService(
    appName: 'gymapp-trainee',
    baseUrl: ApiBaseUrl.resolve(),
    storage: SecureStorageService(),
  );

  await runWithTelemetry('gymapp-trainee', telemetry, () async {
    WidgetsFlutterBinding.ensureInitialized();
    await _initializePlatform();
    await telemetry.init();

    runApp(
      ProviderScope(
        overrides: [
          telemetryServiceProvider.overrideWithValue(telemetry),
          featureFlagServiceProvider.overrideWith(createTraineeFeatureFlagService),
        ],
        child: const TraineeFeatureFlagsSync(child: GymAppTrainee()),
      ),
    );
  });
}

/// Locale data, Firebase, Hive boxes and orientation — everything that must be
/// ready before the first frame.
Future<void> _initializePlatform() async {
  // Load locale data for both UI languages so DateFormat('…', 'en') renders
  // Latin digits and English month names instead of falling back to the
  // device locale — fixes BUG-15 where the Next Session card showed Arabic
  // numerals / months while the rest of the UI was English.
  await Future.wait([
    initializeDateFormatting('ar'),
    initializeDateFormatting('en'),
  ]);

  // Initialize Firebase (gracefully skip if not configured in dev).
  // Without google-services.json this throws; FCMService treats that as "FCM off".
  // Skipped on the web: there is no web Firebase config, and push
  // notifications on the web test builds are not needed.
  if (!kIsWeb) {
    try {
      await Firebase.initializeApp();
    } catch (e) {
      debugPrint('[main] Firebase.initializeApp failed: $e — running without FCM.');
    }
  }

  // Initialize Hive for local cache
  await Hive.initFlutter();
  await Future.wait([
    Hive.openBox(StorageKeys.userBox),
    Hive.openBox(StorageKeys.gymBox),
    Hive.openBox(StorageKeys.planFeaturesBox),
    Hive.openBox(HiveFeatureFlagCache.boxName),
    Hive.openBox(StorageKeys.settingsBox),
    Hive.openBox(StorageKeys.exerciseCacheBox),
    Hive.openBox(StorageKeys.workoutCacheBox),
    Hive.openBox(StorageKeys.offlineQueueBox),
  ]);
  await WebCacheOwner.claim('gymapp-trainee', const [
    StorageKeys.userBox,
    StorageKeys.gymBox,
    StorageKeys.planFeaturesBox,
    HiveFeatureFlagCache.boxName,
    StorageKeys.exerciseCacheBox,
    StorageKeys.workoutCacheBox,
    StorageKeys.offlineQueueBox,
    StorageKeys.telemetryQueueBox,
  ]);

  // Force portrait mode
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
}

class GymAppTrainee extends ConsumerWidget {
  const GymAppTrainee({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final locale = ref.watch(localeProvider);
    final themeMode = ref.watch(themeModeProvider);
    final branding = ref.watch(gymBrandingProvider);
    // Keep the SignalR branding hub alive for the lifetime of the app shell;
    // it auto-connects after login, re-subscribes on reconnect, and invalidates
    // gymBrandingProvider on every server-pushed branding_updated event.
    ref.watch(brandingHubServiceProvider);
    // Tapped pushes open their screen (data.route).
    ref.watch(pushTapNavigatorProvider);
    // The finished free trial opens "Trial complete" once.
    ref.watch(trialCompleteAutoOpenProvider);
    // Coming back to the app (or a push arriving) reloads what the coach may have logged.
    ref.watch(refreshOnReturnProvider);
    // The net coming back does the same, and a member the gym removed is told so.
    ref.watch(refreshWhenBackOnlineProvider);
    ref.watch(gymStandingProvider);
    // Another member signing in never sees the previous member's data.
    ref.watch(memberDataResetProvider);

    final isArabic = locale.languageCode == 'ar';
    final brandingTheme = branding.when(
      data: (b) => GymBrandingTheme(branding: b),
      loading: () => GymBrandingTheme.defaultBranding,
      error: (_, __) => GymBrandingTheme.defaultBranding,
    );

    return MaterialApp.router(
      title: isArabic ? AppConstants.appNameAr : AppConstants.appName,
      debugShowCheckedModeBanner: false,
      routerConfig: router,
      theme: AppTheme.light(isArabic: isArabic, branding: brandingTheme),
      darkTheme: AppTheme.dark(isArabic: isArabic, branding: brandingTheme),
      themeMode: themeMode,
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
      builder: (_, child) => NetStatusFrame(child: FirstPasswordGate(child: child ?? const SizedBox.shrink())),
    );
  }
}
