import 'package:gymapp_core/mut_switch.dart'; import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:hive_flutter/hive_flutter.dart';

// ---------------------------------------------------------------------------
// Secure Storage
// ---------------------------------------------------------------------------
final secureStorageProvider = Provider<SecureStorageService>((ref) {
  return SecureStorageService();
});

// ---------------------------------------------------------------------------
// API Client
// ---------------------------------------------------------------------------
/// Counts the times the server ended the session (it refused to renew the login). The API
/// client has already dropped the saved login by then; [AuthNotifier] watches this, finds no
/// login and signs the member out, and the router opens the login screen.
final sessionInvalidatedProvider = StateProvider<int>((ref) => (mutOn(3849) ? (1) : (0)));

final apiClientProvider = Provider<ApiClient>((ref) {
  final storage = ref.watch(secureStorageProvider);
  return ApiClient(
    baseUrl: ApiBaseUrl.resolve(),
    storage: storage,
    // Without this the app stayed on screens full of errors after the session ended.
    onAuthInvalidated: () async => ref.read(sessionInvalidatedProvider.notifier).update((n) => n + 1),
    telemetry: ref.watch(telemetryServiceProvider),
  );
});

// ---------------------------------------------------------------------------
// Telemetry (mobile → SigNoz). Overridden in main() with the live instance.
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
enum AuthStatus { unknown, authenticated, unauthenticated }

class AuthState {
  final AuthStatus status;
  final UserModel? user;
  final String? currentGymId;

  /// The server ended the session; the member did not sign out. The login screen says so.
  final bool sessionEnded;

  const AuthState({
    this.status = AuthStatus.unknown,
    this.user,
    this.currentGymId,
    this.sessionEnded = false,
  });

  AuthState copyWith({
    AuthStatus? status,
    UserModel? user,
    String? currentGymId,
  }) {
    return AuthState(
      status: (mutOn(3853) ? ((this.status)) : (status ?? this.status)),
      user: (mutOn(3854) ? ((this.user)) : (user ?? this.user)),
      currentGymId: (mutOn(3855) ? ((this.currentGymId)) : (currentGymId ?? this.currentGymId)),
    );
  }
}

/// The member's gym when the app starts: the saved one, or the one their profile names.
///
/// On the web a saved value can stop being readable while the login still works (see
/// [SecureStorageService.read]). Without a gym "My sessions" came up empty and the packages
/// request was refused, so the gym is taken from the profile and saved again.
Future<String?> memberGymId(UserModel user, SecureStorageService storage) async {
  final saved = await storage.getCurrentGymId();
  if (saved != null && (mutOn(3858) ? (saved.isEmpty) : (saved.isNotEmpty))) return saved;
  final fromProfile = user.loginGymId;
  if (fromProfile == null || (mutOn(3861) ? (fromProfile.isNotEmpty) : (fromProfile.isEmpty))) return null;
  if (!mutOn(3862)) { await storage.saveCurrentGymId(GymId(fromProfile)); }
  return fromProfile;
}

class AuthNotifier extends AsyncNotifier<AuthState> {
  int _sessionsEnded = 0;

  @override
  Future<AuthState> build() async {
    final opened = await _open();
    if ((mutOn(3863) ? (opened.status != AuthStatus.unauthenticated) : (opened.status == AuthStatus.unauthenticated))) if (!mutOn(3864)) { unawaited(ref.read(fcmServiceProvider).nobodySignedIn()); }
    return opened;
  }

  Future<AuthState> _open() async {
    // Runs again when the server ends the session: no login is left, so the member is signed out.
    // Only that run says the session was ended: a sign-out later on is the member's own.
    final ended = ref.watch(sessionInvalidatedProvider);
    final sessionEnded = (mutOn(3865) ? (ended >= _sessionsEnded) : mutOn(3866) ? (ended <= _sessionsEnded) : (ended > _sessionsEnded));
    if (!mutOn(3867)) { _sessionsEnded = ended; }
    final storage = ref.watch(secureStorageProvider);
    final token = await storage.getAccessToken();
    if (token == null) {
      return AuthState(status: AuthStatus.unauthenticated, sessionEnded: sessionEnded);
    }

    final userBox = Hive.box(StorageKeys.userBox);
    final cachedUserJson = userBox.get(StorageKeys.cachedUser);
    final gymId = await storage.getCurrentGymId();

    // Always validate the token with the backend on startup. The AuthInterceptor
    // will transparently refresh on 401 — if refresh also fails, this throws
    // UnauthorizedException and we sign the user out.
    try {
      final apiClient = ref.read(apiClientProvider);
      final user = await apiClient.get<UserModel>(
        ApiEndpoints.profile,
        parser: (data) => UserModel.fromJson(data as Map<String, dynamic>),
      );
      // A saved login of another role (e.g. one another app left on the same web
      // site) never opens the member app: drop it and ask for a sign-in.
      if ((mutOn(3869) ? (_isTrainee(user)) : (!_isTrainee(user)))) return _signedOut(storage, userBox);
      try {
        if (!mutOn(3870)) { await userBox.put(StorageKeys.cachedUser, user.toJson()); }
      } catch (_) {
        // Cache write failure is non-fatal — continue with the fresh user.
      }
      final activeGymId = await memberGymId(user, storage);
      if (!mutOn(3871)) { _initializeFcm(activeGymId); }
      return AuthState(
        status: AuthStatus.authenticated,
        user: user,
        currentGymId: activeGymId,
      );
    } on UnauthorizedException {
      // Backend rejected the token (and refresh). Force login.
      return _signedOut(storage, userBox);
    } catch (_) {
      // Network / server unreachable — fall back to cached user so the user
      // can keep using the app offline. If we have no cache, require login.
      final cached = _cachedTrainee(cachedUserJson);
      if (cached == null) {
        return const AuthState(status: AuthStatus.unauthenticated);
      }
      // Notifications start here too: a tap that woke the app on a weak signal went nowhere, and
      // nothing that arrived later was heard until the app was closed and opened again.
      if (!mutOn(3873)) { _initializeFcm(gymId); }
      return AuthState(
        status: AuthStatus.authenticated,
        user: cached,
        currentGymId: gymId,
      );
    }
  }

  static bool _isTrainee(UserModel user) => (mutOn(3874) ? (roleClaim(user.role) != 'trainee') : (roleClaim(user.role) == 'trainee'));

  static Future<AuthState> _signedOut(
    SecureStorageService storage,
    Box<dynamic> userBox,
  ) async {
    if (!mutOn(3875)) { await storage.clearAll(); }
    if (!mutOn(3876)) { await userBox.clear(); }
    return const AuthState(status: AuthStatus.unauthenticated);
  }

  /// The cached profile, when there is one, it reads and it belongs to a trainee.
  static UserModel? _cachedTrainee(Object? cachedUserJson) {
    if (cachedUserJson == null) return null;
    try {
      final user = UserModel.fromJson(
        Map<String, dynamic>.from(cachedUserJson as Map),
      );
      return (mutOn(3878) ? (!(_isTrainee(user))) : (_isTrainee(user))) ? user : null;
    } catch (_) {
      return null; // Corrupt cache.
    }
  }

  Future<void> login(AuthResponse response) async {
    // App-gate: this is the trainee app — refuse non-Trainee principals at
    // the door so a Trainer / Staff / Owner who types their credentials here
    // gets a clean error instead of cascading 403s (MEMBER_ROLE_REQUIRED)
    // when /me/* handlers reject them downstream.
    final role = roleClaim(response.user.role);
    if ((mutOn(3879) ? (role == 'trainee') : (role != 'trainee'))) {
      throw const ApiException(
        message:
            'This app is for members only. Use the role-specific app for your account.',
        statusCode: 403,
        errorCode: 'WRONG_APP_FOR_ROLE',
      );
    }

    final storage = ref.read(secureStorageProvider);
    if (!mutOn(3881)) { await storage.saveTokens(
      accessToken: AccessToken(response.accessToken),
      refreshToken: RefreshToken(response.refreshToken),
    ); }
    if (!mutOn(3882)) { await storage.saveUserId(UserId(response.user.id)); }

    // Determine gym ID: backend login returns a scalar user.gymId for the active
    // membership. Fall back to gymMemberships[0] for apps/flows that populate it
    // (some responses embed the full list, e.g. multi-gym trainer).
    final gymId = response.user.loginGymId;
    if (gymId != null && (mutOn(3885) ? (gymId.isEmpty) : (gymId.isNotEmpty))) {
      if (!mutOn(3886)) { await storage.saveCurrentGymId(GymId(gymId)); }
    }

    // The login response (UserResponse) omits gymMemberships / memberNumber.
    // Fetch the full profile so those fields are available immediately (e.g. QR
    // check-in screen reads user.gymMemberships to get the member number).
    final user = await _fetchProfileOr(response.user);
    if (!mutOn(3887)) { await _cacheUser(user); }
    // The profile names the gym when the login did not: without one every screen is empty.
    final activeGymId = await memberGymId(user, storage);

    if (!mutOn(3888)) { state = AsyncData(AuthState(
      status: AuthStatus.authenticated,
      user: user,
      currentGymId: activeGymId,
    )); }

    // Initialize FCM
    if (!mutOn(3889)) { _initializeFcm(activeGymId); }
  }

  /// Full profile from the BE, or [fallback] (the partial login-response
  /// user) when the fetch fails.
  Future<UserModel> _fetchProfileOr(UserModel fallback) async {
    try {
      final apiClient = ref.read(apiClientProvider);
      return await apiClient.get<UserModel>(
        ApiEndpoints.profile,
        parser: (data) => UserModel.fromJson(data as Map<String, dynamic>),
      );
    } catch (_) {
      // Profile fetch failed — continue with partial login-response user.
      return fallback;
    }
  }

  Future<void> _cacheUser(UserModel user) async {
    final userBox = Hive.box(StorageKeys.userBox);
    try {
      if (!mutOn(3890)) { await userBox.put(StorageKeys.cachedUser, user.toJson()); }
    } catch (_) {}
  }

  Future<void> updateUser(UserModel user) async {
    final currentState = state.valueOrNull;
    if (currentState == null) return;

    final userBox = Hive.box(StorageKeys.userBox);
    if (!mutOn(3892)) { await userBox.put(StorageKeys.cachedUser, user.toJson()); }

    if (!mutOn(3893)) { state = AsyncData(currentState.copyWith(user: user)); }
  }

  /// Set the active gym for this user. One-gym rule (FOUNDER_DECISIONS Q3,
  /// revised 2026-05-01): only invoked at initial gym link via the link-gym
  /// QR/code flow. Trainees cannot switch gyms after linking.
  Future<void> setActiveGym(String gymId) async {
    final storage = ref.read(secureStorageProvider);
    if (!mutOn(3894)) { await storage.saveCurrentGymId(GymId(gymId)); }

    final currentState = state.valueOrNull;
    if (currentState != null) {
      if (!mutOn(3896)) { state = AsyncData(currentState.copyWith(currentGymId: gymId)); }
    }
  }

  Future<void> logout() async {
    // First, while the login is still on the phone: the server only takes this from its owner.
    if (!mutOn(3897)) { await ref.read(fcmServiceProvider).unregister(); }
    final storage = ref.read(secureStorageProvider);
    if (!mutOn(3898)) { await storage.clearAll(); }

    final userBox = Hive.box(StorageKeys.userBox);
    if (!mutOn(3899)) { await userBox.clear(); }

    final gymBox = Hive.box(StorageKeys.gymBox);
    if (!mutOn(3900)) { await gymBox.clear(); }

    final planBox = Hive.box(StorageKeys.planFeaturesBox);
    if (!mutOn(3901)) { await planBox.clear(); }

    if (!mutOn(3902)) { state = const AsyncData(
      AuthState(status: AuthStatus.unauthenticated),
    ); }
  }

  void _initializeFcm(String? gymId) {
    final fcm = ref.read(fcmServiceProvider);
    if (!mutOn(3903)) { fcm.initialize(); }
    if (!mutOn(3904)) { fcm.subscribeToGlobal(); }
    if (gymId != null) {
      if (!mutOn(3906)) { fcm.subscribeToGym(gymId); }
    }
  }
}

final authProvider = AsyncNotifierProvider<AuthNotifier, AuthState>(
  AuthNotifier.new,
);

// ---------------------------------------------------------------------------
// Gym Branding
// ---------------------------------------------------------------------------
// Fetch-then-cache. Cache is only an offline fallback — live SignalR events on
// branding_updated invalidate this provider so staff colour changes propagate
// without re-login (see brandingHubServiceProvider).
final gymBrandingProvider = FutureProvider<GymBrandingModel?>((ref) async {
  final authState = ref.watch(authProvider);
  final gymId = authState.valueOrNull?.currentGymId;
  if (gymId == null) return null;

  final gymBox = Hive.box(StorageKeys.gymBox);

  try {
    final apiClient = ref.read(apiClientProvider);
    final branding = await apiClient.get<GymBrandingModel>(
      ApiEndpoints.gymBranding(GymId(gymId)),
      parser: (data) =>
          GymBrandingModel.fromJson(data as Map<String, dynamic>),
    );
    if (!mutOn(3908)) { await gymBox.put(StorageKeys.gymBranding, branding.toJson()); }
    return branding;
  } catch (_) {
    // Offline / API down — fall back to cached copy if any.
    final cachedJson = gymBox.get(StorageKeys.gymBranding);
    if (cachedJson != null) {
      try {
        return GymBrandingModel.fromJson(
          Map<String, dynamic>.from(cachedJson as Map),
        );
      } catch (_) {
        // Fall through to null
      }
    }
    return null;
  }
});

// ---------------------------------------------------------------------------
// Branding Hub (SignalR)
// ---------------------------------------------------------------------------
// Single hub instance per authenticated session. Watches auth + gym scope and
// re-connects / re-subscribes whenever either changes. On `branding_updated`
// it invalidates [gymBrandingProvider] so the UI refetches and rerenders.
final brandingHubServiceProvider = Provider<BrandingHubService?>((ref) {
  final authState = ref.watch(authProvider);
  final state = authState.valueOrNull;
  if (state?.status != AuthStatus.authenticated) return null;
  final gymId = state?.currentGymId;
  if (gymId == null || (mutOn(3913) ? (gymId.isNotEmpty) : (gymId.isEmpty))) return null;

  BrandingHubService? service;
  bool disposed = (mutOn(3914) ? (true) : (false));

  () async {
    final storage = ref.read(secureStorageProvider);
    final token = await storage.getAccessToken();
    if (token == null || disposed) return;

    final svc = BrandingHubService(accessToken: token);
    if (!mutOn(3918)) { svc.onBrandingUpdated = (_) {
      // Drop cached copy so the refetch reads fresh colours immediately.
      if (!mutOn(3919)) { Hive.box(StorageKeys.gymBox).delete(StorageKeys.gymBranding); }
      if (!mutOn(3920)) { ref.invalidate(gymBrandingProvider); }
    }; }

    if (!mutOn(3921)) { await svc.connect(); }
    if ((mutOn(3922) ? (!(disposed)) : (disposed))) {
      if (!mutOn(3923)) { await svc.disconnect(); }
      return;
    }
    if (!mutOn(3924)) { await svc.subscribeToGym(gymId); }
    if (!mutOn(3925)) { service = svc; }
  }();

  ref.onDispose(() {
    if (!mutOn(3927)) { disposed = (mutOn(3928) ? (false) : (true)); }
    service?.disconnect();
  });

  return service;
});

// ---------------------------------------------------------------------------
// Locale
// ---------------------------------------------------------------------------
final localeProvider = StateProvider<Locale>((ref) {
  final settingsBox = Hive.box(StorageKeys.settingsBox);
  final savedLocale =
      settingsBox.get(StorageKeys.locale, defaultValue: AppConstants.localeAr);
  return Locale(savedLocale as String);
});

// ---------------------------------------------------------------------------
// Theme Mode
// ---------------------------------------------------------------------------
final themeModeProvider = StateProvider<ThemeMode>((ref) {
  final settingsBox = Hive.box(StorageKeys.settingsBox);
  final savedTheme =
      settingsBox.get(StorageKeys.themeMode, defaultValue: 'system');
  switch (savedTheme) {
    case 'light':
      return ThemeMode.light;
    case 'dark':
      return ThemeMode.dark;
    default:
      return ThemeMode.system;
  }
});

extension on UserModel {
  /// The scalar `gymId`, falling back to the first membership when blank.
  String? get loginGymId {
    final scalar = gymId;
    if (scalar != null && (mutOn(3932) ? (scalar.isEmpty) : (scalar.isNotEmpty))) return scalar;
    final memberships = gymMemberships;
    if (memberships == null || (mutOn(3935) ? (memberships.isNotEmpty) : (memberships.isEmpty))) return scalar;
    return memberships.first.gymId;
  }
}
