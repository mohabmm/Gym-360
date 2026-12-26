import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';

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
          // Override the core placeholder with the actual billing API implementation
          planFeaturesProvider.overrideWith(_loadPlanFeatures),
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
    Hive.openBox(StorageKeys.consentBox),
  ]);
  await WebCacheOwner.claim('gymapp-trainee', const [
    StorageKeys.userBox,
    StorageKeys.gymBox,
    StorageKeys.planFeaturesBox,
    HiveFeatureFlagCache.boxName,
    StorageKeys.exerciseCacheBox,
    StorageKeys.workoutCacheBox,
    StorageKeys.offlineQueueBox,
    StorageKeys.consentBox,
    StorageKeys.telemetryQueueBox,
  ]);

  // Force portrait mode
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
}

/// No active gym (newly registered user not yet linked to a gym): an empty
/// plan so FeatureGate renders fallbacks instead of firing
/// GYM_CONTEXT_REQUIRED 400s against the API.
const _noGymPlan = PlanFeaturesModel(
  gymId: '',
  planCode: '',
  planName: '',
  memberLimit: 0,
  trainerLimit: 0,
  staffLimit: 0,
  features: <PlanFeatureItemModel>[],
);

/// Plan features for the active gym: Hive cache first, then the billing API.
Future<PlanFeaturesModel> _loadPlanFeatures(Ref ref) async {
  final apiClient = ref.watch(apiClientProvider);
  final authState = ref.watch(authProvider);
  if (authState.valueOrNull?.status != AuthStatus.authenticated) {
    throw Exception('Not authenticated');
  }
  final gymId = authState.valueOrNull?.currentGymId;
  if (gymId == null || gymId.isEmpty) return _noGymPlan;

  // Try cache first
  final planBox = Hive.box(StorageKeys.planFeaturesBox);
  final cached = _cachedPlanFeatures(planBox);
  if (cached != null) return cached;

  // Pass gymId explicitly as a query param. The GymIdInterceptor
  // also sets the X-Gym-Id header, but sending both makes this
  // resilient to header drops on proxies / stale BE builds that
  // still require the query param.
  final features = await apiClient.get<PlanFeaturesModel>(
    ApiEndpoints.planFeatures,
    queryParameters: {'gymId': gymId},
    parser: (data) => PlanFeaturesModel.fromJson(data as Map<String, dynamic>),
  );
  await planBox.put(StorageKeys.cachedPlanFeatures, features.toJson());
  return features;
}

PlanFeaturesModel? _cachedPlanFeatures(Box<dynamic> planBox) {
  final cachedJson = planBox.get(StorageKeys.cachedPlanFeatures);
  if (cachedJson == null) return null;
  try {
    return PlanFeaturesModel.fromJson(
        Map<String, dynamic>.from(cachedJson as Map));
  } catch (_) {
    return null;
  }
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
        // Overrides Flutter's default English `modalBarrierDismissLabel`
        // ("Scrim"), which otherwise leaks into screen readers and
        // accessibility trees as the literal word "Scrim" over every modal.
        _AppMaterialLocalizationsDelegate(),
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    );
  }
}

/// Localizations delegate that only overrides the modal-barrier dismiss label
/// so the accessibility tree shows a meaningful word instead of Flutter's
/// default English "Scrim" (see MaterialLocalizationEn.modalBarrierDismissLabel).
class _AppMaterialLocalizationsDelegate
    extends LocalizationsDelegate<MaterialLocalizations> {
  const _AppMaterialLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) =>
      locale.languageCode == 'en' || locale.languageCode == 'ar';

  @override
  Future<MaterialLocalizations> load(Locale locale) async {
    final base = await GlobalMaterialLocalizations.delegate.load(locale);
    return _AppMaterialLocalizations(base);
  }

  @override
  bool shouldReload(_AppMaterialLocalizationsDelegate old) => false;
}

class _AppMaterialLocalizations extends DefaultMaterialLocalizations {
  _AppMaterialLocalizations(this._base);

  final MaterialLocalizations _base;

  @override
  String get modalBarrierDismissLabel {
    final localeName =
        _base.runtimeType.toString().contains('Ar') ? 'ar' : 'en';
    return localeName == 'ar' ? 'إغلاق' : 'Dismiss';
  }
}
