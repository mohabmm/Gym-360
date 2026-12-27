import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'account_scope.dart';

// ---------------------------------------------------------------------------
// Secure Storage
// ---------------------------------------------------------------------------
final secureStorageProvider = Provider<SecureStorageService>((ref) {
  return SecureStorageService();
});

// ---------------------------------------------------------------------------
// API Client
// ---------------------------------------------------------------------------
/// The current time. Overridden in tests so time-of-day defaults (e.g. "a session that just
/// finished" falls on yesterday right after midnight) do not depend on when the test runs.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Counts the times the server ended the session (it refused to renew the login). The API client
/// bumps it; [AuthNotifier] listens, signs the coach out and the router opens the login screen.
final sessionInvalidatedProvider = StateProvider<int>((ref) => 0);

final apiClientProvider = Provider<ApiClient>((ref) {
  final storage = ref.watch(secureStorageProvider);
  return ApiClient(
    baseUrl: ApiBaseUrl.resolve(),
    storage: storage,
    // Without this the app stayed on error screens after the server ended the session.
    onAuthInvalidated: () async => ref.read(sessionInvalidatedProvider.notifier).state++,
    telemetry: ref.watch(telemetryServiceProvider),
  );
});

// ---------------------------------------------------------------------------
// Telemetry (mobile → SigNoz). Overridden in main() with the live instance
// built before the ProviderScope; the throwing default guards against running
// without it.
// ---------------------------------------------------------------------------
final telemetryServiceProvider = Provider<TelemetryService>((ref) {
  throw UnimplementedError(
    'telemetryServiceProvider must be overridden in main()',
  );
});

// ---------------------------------------------------------------------------
// FCM Service
// ---------------------------------------------------------------------------
final fcmServiceProvider = Provider<FCMService>((ref) {
  final storage = ref.watch(secureStorageProvider);
  // apiClient is required so the device token reaches POST /device-tokens —
  // without it the backend has no token to push to.
  return FCMService(
    ref: ref,
    storage: storage,
    apiClient: ref.watch(apiClientProvider),
    telemetry: ref.watch(telemetryServiceProvider),
  );
});

// ---------------------------------------------------------------------------
// Auth State
// ---------------------------------------------------------------------------
enum AuthStatus { initial, authenticated, unauthenticated, pending }

class AuthState {
  final AuthStatus status;
  final UserModel? user;
  final String? error;

  /// The server ended the session (the coach did not sign out): the login screen says so.
  final bool sessionEnded;

  const AuthState({
    this.status = AuthStatus.initial,
    this.user,
    this.error,
    this.sessionEnded = false,
  });

  AuthState copyWith({
    AuthStatus? status,
    UserModel? user,
    String? error,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: user ?? this.user,
      error: error ?? this.error,
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  final Ref _ref;

  AuthNotifier(this._ref) : super(const AuthState()) {
    _ref.listen<int>(sessionInvalidatedProvider, (_, __) => _onSessionEnded());
    addListener(_dropPushWhenSignedOut, fireImmediately: false);
    _checkAuth();
  }

  void _dropPushWhenSignedOut(AuthState now) {
    if (now.status == AuthStatus.unauthenticated) unawaited(_ref.read(fcmServiceProvider).nobodySignedIn());
  }

  /// The server ended the session (signed in on another phone, account stopped, login too old):
  /// sign out here too. Nobody signed in (the login screen's own requests get refused as well)
  /// and the start-up check, which handles a refused login itself, are left alone.
  Future<void> _onSessionEnded() async {
    final signedIn = state.status == AuthStatus.authenticated || state.status == AuthStatus.pending;
    if (!signedIn) return;
    await logout();
    state = const AuthState(status: AuthStatus.unauthenticated, sessionEnded: true);
  }

  Future<void> _checkAuth() async {
    try {
      final storage = _ref.read(secureStorageProvider);
      final token = await storage.getAccessToken();
      if (token == null) {
        state = const AuthState(status: AuthStatus.unauthenticated);
        return;
      }

      // Always validate the token with the backend on startup.
      try {
        final apiClient = _ref.read(apiClientProvider);
        final user = await apiClient.get<UserModel>(
          ApiEndpoints.profile,
          parser: (data) => UserModel.fromJson(data as Map<String, dynamic>),
        );
        if (!_isTrainer(user)) {
          await _signOutForeignLogin(storage);
          return;
        }
        await _applyProfile(user);
      } on UnauthorizedException {
        await storage.clearAll();
        state = const AuthState(status: AuthStatus.unauthenticated);
      } catch (e, st) {
        // Offline or server unreachable: keep the trainer signed in with the
        // last known profile instead of sending them to the login screen.
        debugPrint('auto-login /profile failed: $e\n$st');
        state = _offlineState();
      }
    } catch (e) {
      // Keychain/storage read failed (e.g. after keychain reset).
      debugPrint('_checkAuth storage error: $e');
      state = const AuthState(status: AuthStatus.unauthenticated);
    }
  }

  /// Signs in with the fresh profile, in the gym its memberships name.
  Future<void> _applyProfile(UserModel user) => _enter(user, _profileGymId(user));

  /// Opens the app for [user] in [gymId]. A coach no gym has taken in yet (marked pending, or
  /// registered alone and in no gym at all) waits on the approval screen: without a gym every
  /// screen of the app would be empty or an error.
  Future<void> _enter(UserModel user, String? gymId) async {
    _cacheUser(user);
    if (_awaitsApproval(user, gymId)) {
      state = AuthState(status: AuthStatus.pending, user: user);
      return;
    }
    await _ref.read(activeGymIdProvider.notifier).setInitialGym(gymId!);
    final alreadyIn = state.status == AuthStatus.authenticated;
    state = AuthState(status: AuthStatus.authenticated, user: user);
    if (!alreadyIn) _initializeFcm();
  }

  /// The gym to work in: the active membership, else any membership, else the profile's own
  /// gym. Null when the coach is in no gym (an empty memberships list used to throw here).
  static String? _profileGymId(UserModel user) {
    final memberships = user.gymMemberships ?? const <GymMembershipModel>[];
    final active = memberships.where((m) => m.isActive ?? false);
    return _firstKnown([...active.map((m) => m.gymId), ...memberships.map((m) => m.gymId), user.gymId]);
  }

  static String? _firstKnown(Iterable<String?> ids) =>
      ids.firstWhere((id) => id != null && id.isNotEmpty, orElse: () => null);

  /// The last known trainer profile when the server can't be reached.
  static AuthState _offlineState() {
    final cached = _cachedUser();
    if (cached == null || !_isTrainer(cached)) {
      return const AuthState(status: AuthStatus.unauthenticated);
    }
    final waiting = _awaitsApproval(cached, _profileGymId(cached));
    return AuthState(status: waiting ? AuthStatus.pending : AuthStatus.authenticated, user: cached);
  }

  static bool _awaitsApproval(UserModel user, String? gymId) =>
      user.status?.toLowerCase() == 'pending' || gymId == null || gymId.isEmpty;

  Future<void> login(String email, String password) async {
    final apiClient = _ref.read(apiClientProvider);
    final storage = _ref.read(secureStorageProvider);

    final authResponse = await apiClient.post<AuthResponse>(
      ApiEndpoints.login,
      data: LoginRequest(email: email, password: password).toJson(),
      parser: (data) => AuthResponse.fromJson(data as Map<String, dynamic>),
    );

    await _saveSession(storage, authResponse);
    await _rejectNonTrainer(storage, authResponse.user);

    // Persist the trainer's active gym so X-Gym-Id is injected on subsequent
    // requests. Trainers can work at multiple gyms (Q3) and switch later via
    // the gym switcher; on login we seed the header with the backend's
    // chosen active membership.
    await _enter(authResponse.user, _loginGymId(authResponse.user));
  }

  Future<void> _saveSession(
    SecureStorageService storage,
    AuthResponse authResponse,
  ) async {
    await storage.saveTokens(
      accessToken: AccessToken(authResponse.accessToken),
      refreshToken: RefreshToken(authResponse.refreshToken),
    );
    await storage.saveUserId(UserId(authResponse.user.id));
  }

  static bool _isTrainer(UserModel user) => roleClaim(user.role) == 'trainer';

  /// A saved login that isn't a trainer's (e.g. one another app left on the same web
  /// site) never opens this app: drop it and ask for a sign-in.
  Future<void> _signOutForeignLogin(SecureStorageService storage) async {
    await storage.clearAll();
    try {
      await Hive.box(StorageKeys.userBox).clear();
    } catch (_) {
      // Box not open: nothing cached to drop.
    }
    state = const AuthState(status: AuthStatus.unauthenticated);
  }

  /// This app is for trainers only: wipe the just-saved session and fail.
  Future<void> _rejectNonTrainer(
    SecureStorageService storage,
    UserModel user,
  ) async {
    final normalizedRole = roleClaim(user.role);
    if (normalizedRole == 'trainer') return;

    await storage.clearAll();
    state = const AuthState(status: AuthStatus.unauthenticated);
    throw ApiException(
      message: 'This app is for trainers only. '
          'The signed-in account has role "${user.role}".',
      statusCode: 403,
      errorCode: normalizedRole == 'trainee'
          ? 'ROLE_TRAINEE_NOT_ALLOWED'
          : 'ROLE_NOT_ALLOWED',
    );
  }

  /// The scalar `gymId` the server chose, falling back to the first membership when blank.
  static String? _loginGymId(UserModel user) =>
      _firstKnown([user.gymId, ...?user.gymMemberships?.map((m) => m.gymId)]);

  /// Registers a trainer account. The role is always forced to `Trainer`.
  Future<void> register(RegisterRequest request) async {
    final apiClient = _ref.read(apiClientProvider);
    final storage = _ref.read(secureStorageProvider);

    final authResponse = await apiClient.post<AuthResponse>(
      ApiEndpoints.register,
      data: request.copyWith(role: 'Trainer').toJson(),
      parser: (data) => AuthResponse.fromJson(data as Map<String, dynamic>),
    );

    await _saveSession(storage, authResponse);

    // A coach who registers alone is in no gym yet: they wait until a gym takes them in.
    await _enter(authResponse.user, _loginGymId(authResponse.user));
  }

  Future<void> logout() async {
    // First, while the login is still on the phone: the server only takes this from its owner.
    await _ref.read(fcmServiceProvider).unregister();
    final storage = _ref.read(secureStorageProvider);
    await storage.clearAll();
    for (final box in const [StorageKeys.userBox, StorageKeys.gymBox, StorageKeys.planFeaturesBox]) {
      await _clearBox(box);
    }
    await _dropTestMode();
    // The next account on this phone starts clean: no gym, branding or counts of this one.
    accountScopedProviders.forEach(_ref.invalidate);
    state = const AuthState(status: AuthStatus.unauthenticated);
  }

  /// A box that can't be cleared must not keep the coach signed in.
  static Future<void> _clearBox(String name) async {
    try {
      await Hive.box(name).clear();
    } catch (_) {
      // Box not open: nothing cached to drop.
    }
  }

  /// Test mode belongs to the gym that was active; the settings box (language, theme) stays.
  static Future<void> _dropTestMode() async {
    try {
      await Hive.box(StorageKeys.settingsBox).delete(StorageKeys.testMode);
    } catch (_) {
      // Box not open: nothing cached to drop.
    }
  }

  void updateUser(UserModel user) {
    _cacheUser(user);
    state = state.copyWith(user: user);
  }

  /// The last profile fetched online, used when the app starts offline.
  static UserModel? _cachedUser() {
    try {
      final json = Hive.box(StorageKeys.userBox).get(StorageKeys.cachedUser);
      if (json == null) return null;
      return UserModel.fromJson(Map<String, dynamic>.from(json as Map));
    } catch (_) {
      return null; // Box not open or cache unreadable.
    }
  }

  static void _cacheUser(UserModel user) {
    try {
      Hive.box(StorageKeys.userBox).put(StorageKeys.cachedUser, user.toJson());
    } catch (_) {
      // Cache write failure is non-fatal.
    }
  }

  Future<void> refreshProfile() async {
    try {
      await recheckApproval();
    } catch (_) {
      // Keep existing state on error
    }
  }

  /// Reads the profile again; a waiting coach a gym took in meanwhile enters the app, in that
  /// gym. Returns whether the coach is in, and throws when the server can't be asked.
  Future<bool> recheckApproval() async {
    final user = await _ref.read(apiClientProvider).get<UserModel>(
          ApiEndpoints.profile,
          parser: (data) => UserModel.fromJson(data as Map<String, dynamic>),
        );
    await _applyProfile(user);
    return state.status == AuthStatus.authenticated;
  }

  void _initializeFcm() {
    final fcm = _ref.read(fcmServiceProvider);
    fcm.initialize();
    fcm.subscribeToGlobal();

    // Subscribe to active gym topic
    final activeGymId = _ref.read(activeGymIdProvider);
    if (activeGymId != null) {
      fcm.subscribeToGym(activeGymId);
    }
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier(ref);
});

// ---------------------------------------------------------------------------
// Active Gym
// ---------------------------------------------------------------------------
class ActiveGymNotifier extends StateNotifier<String?> {
  final Ref _ref;

  ActiveGymNotifier(this._ref) : super(null) {
    _loadSaved();
  }

  Future<void> _loadSaved() async {
    final storage = _ref.read(secureStorageProvider);
    final saved = await storage.getCurrentGymId();
    // setInitialGym (called from AuthNotifier.login/_checkAuth) may have run while the saved
    // value was being read; don't clobber what the auth path pushed.
    if (mounted && state == null) state = saved;
  }

  /// Publish a gym id immediately after login/token-validation so every
  /// `ref.watch(activeGymIdProvider)` consumer (clients roster, packages,
  /// conversations, meal plans, home stats) observes it without an app
  /// restart. Persists to storage as well.
  Future<void> setInitialGym(String gymId) async {
    if (gymId.isEmpty) return;
    final storage = _ref.read(secureStorageProvider);
    state = gymId;
    await storage.saveCurrentGymId(GymId(gymId));
  }

}

final activeGymIdProvider =
    StateNotifierProvider<ActiveGymNotifier, String?>((ref) {
  return ActiveGymNotifier(ref);
});

// ---------------------------------------------------------------------------
// Plan Features (overrides the core placeholder)
// ---------------------------------------------------------------------------
final trainerPlanFeaturesProvider =
    FutureProvider<PlanFeaturesModel>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  final gymId = ref.watch(activeGymIdProvider);
  if (gymId == null) {
    return const PlanFeaturesModel(
      gymId: '',
      planCode: 'free',
      planName: 'Free',
      memberLimit: 50,
      trainerLimit: 1,
      staffLimit: 1,
      features: <PlanFeatureItemModel>[],
    );
  }

  final features = await apiClient.get<PlanFeaturesModel>(
    ApiEndpoints.planFeatures,
    parser: (data) =>
        PlanFeaturesModel.fromJson(data as Map<String, dynamic>),
  );

  // Cache in Hive
  final box = Hive.box(StorageKeys.planFeaturesBox);
  await box.put(StorageKeys.cachedPlanFeatures, features.toJson());

  return features;
});

// ---------------------------------------------------------------------------
// Gym Suspension
// ---------------------------------------------------------------------------
class GymSuspensionNotifier extends StateNotifier<bool> {
  final FCMService _fcm;
  StreamSubscription<bool>? _sub;

  GymSuspensionNotifier(this._fcm) : super(false) {
    _sub = _fcm.onGymSuspensionChanged.listen((suspended) {
      state = suspended;
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

final gymSuspensionProvider =
    StateNotifierProvider<GymSuspensionNotifier, bool>((ref) {
  final fcm = ref.watch(fcmServiceProvider);
  return GymSuspensionNotifier(fcm);
});

// ---------------------------------------------------------------------------
// Gym Branding
// ---------------------------------------------------------------------------
final gymBrandingProvider = Provider<GymBrandingTheme>((ref) {
  // Branding is loaded from cached gym data
  final box = Hive.box(StorageKeys.gymBox);
  final brandingJson = box.get(StorageKeys.gymBranding);
  if (brandingJson != null) {
    try {
      final branding = GymBrandingModel.fromJson(
        Map<String, dynamic>.from(brandingJson as Map),
      );
      return GymBrandingTheme(branding: branding);
    } catch (_) {
      return GymBrandingTheme.defaultBranding;
    }
  }
  return GymBrandingTheme.defaultBranding;
});

// ---------------------------------------------------------------------------
// Locale
// ---------------------------------------------------------------------------
final localeProvider = StateProvider<Locale>((ref) {
  final box = Hive.box(StorageKeys.settingsBox);
  final savedLocale = box.get(StorageKeys.locale, defaultValue: 'ar') as String;
  return Locale(savedLocale);
});

// ---------------------------------------------------------------------------
// Theme Mode
// ---------------------------------------------------------------------------
final themeModeProvider = StateProvider<ThemeMode>((ref) {
  final box = Hive.box(StorageKeys.settingsBox);
  final savedTheme =
      box.get(StorageKeys.themeMode, defaultValue: 'system') as String;
  switch (savedTheme) {
    case 'light':
      return ThemeMode.light;
    case 'dark':
      return ThemeMode.dark;
    default:
      return ThemeMode.system;
  }
});

/// Internal "Test Mode" toggle. Reflects the gym-level `early_session_start`
/// feature override. Source of truth lives in the BE; trainer app cannot flip
/// it (the staff/owner toggles it from their app). The Hive value seeds the
/// initial state for offline launches; `serverTestingModeProvider` syncs it
/// from the BE on every shell mount and gym switch.
final testModeProvider = StateProvider<bool>((ref) {
  final box = Hive.box(StorageKeys.settingsBox);
  return box.get(StorageKeys.testMode, defaultValue: false) as bool;
});

/// Fetches the BE testing-mode flag for the currently active gym. The trainer
/// app shell watches this and pushes the value into [testModeProvider] +
/// Hive so the existing local readers stay in sync without each caller
/// becoming async.
final serverTestingModeProvider = FutureProvider<bool>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  final gymId = ref.watch(activeGymIdProvider);
  if (gymId == null || gymId.isEmpty) {
    return ref.read(testModeProvider);
  }
  try {
    final enabled = await apiClient.get<bool>(
      ApiEndpoints.gymTestingMode(GymId(gymId)),
      parser: (data) {
        if (data is Map<String, dynamic>) {
          return data['enabled'] == true;
        }
        return false;
      },
    );
    // Push into the local cache so legacy sync readers see the same value.
    ref.read(testModeProvider.notifier).state = enabled;
    await Hive.box(StorageKeys.settingsBox)
        .put(StorageKeys.testMode, enabled);
    return enabled;
  } catch (_) {
    // BE unreachable / 403 — fall back to whatever the cache already has.
    return ref.read(testModeProvider);
  }
});

// ---------------------------------------------------------------------------
// Connectivity
// ---------------------------------------------------------------------------
final connectivityProvider = Provider<ConnectivityService>((ref) {
  return ConnectivityService();
});

// ---------------------------------------------------------------------------
// Trainer Gyms List
// ---------------------------------------------------------------------------
final trainerGymsProvider = FutureProvider<List<GymModel>>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  final auth = ref.watch(authProvider);
  if (auth.user == null) return [];

  final memberships = auth.user!.gymMemberships ?? [];
  final gyms = <GymModel>[];
  for (final membership in memberships) {
    try {
      final gym = await apiClient.get<GymModel>(
        ApiEndpoints.gymById(GymId(membership.gymId)),
        parser: (data) => GymModel.fromJson(data as Map<String, dynamic>),
      );
      gyms.add(gym);
    } catch (_) {
      // Skip gyms that fail to load
    }
  }
  return gyms;
});
