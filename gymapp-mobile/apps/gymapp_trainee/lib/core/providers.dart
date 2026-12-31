import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'last_data.dart';
import 'membership_watch.dart';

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
final sessionInvalidatedProvider = StateProvider<int>((ref) => 0);

final apiClientProvider = Provider<ApiClient>((ref) {
  final storage = ref.watch(secureStorageProvider);
  final client = ApiClient(
    baseUrl: ApiBaseUrl.resolve(),
    storage: storage,
    // Without this the app stayed on screens full of errors after the session ended.
    onAuthInvalidated: () async => ref.read(sessionInvalidatedProvider.notifier).update((n) => n + 1),
    telemetry: ref.watch(telemetryServiceProvider),
    net: ref.watch(netMonitorProvider.notifier),
  );
  client.dio.interceptors.insert(0, MembershipWatch(ref));
  return client;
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
      status: status ?? this.status,
      user: user ?? this.user,
      currentGymId: currentGymId ?? this.currentGymId,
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
  if (saved != null && saved.isNotEmpty) return saved;
  final fromProfile = user.loginGymId;
  if (fromProfile == null || fromProfile.isEmpty) return null;
  await storage.saveCurrentGymId(GymId(fromProfile));
  return fromProfile;
}

class AuthNotifier extends AsyncNotifier<AuthState> {
  int _sessionsEnded = 0;

  @override
  Future<AuthState> build() async {
    final opened = await _open();
    if (opened.status == AuthStatus.unauthenticated) unawaited(ref.read(fcmServiceProvider).nobodySignedIn());
    return opened;
  }

  Future<AuthState> _open() async {
    // Runs again when the server ends the session: no login is left, so the member is signed out.
    // Only that run says the session was ended: a sign-out later on is the member's own.
    final ended = ref.watch(sessionInvalidatedProvider);
    final sessionEnded = ended > _sessionsEnded;
    _sessionsEnded = ended;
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
    final cached = _cachedTrainee(cachedUserJson);
    try {
      Future<UserModel> ask() => ref.read(apiClientProvider).get<UserModel>(
            ApiEndpoints.profile,
            parser: (data) => UserModel.fromJson(data as Map<String, dynamic>),
          );
      // With a profile kept on the phone there is no reason to wait for a request that a dead
      // Wi-Fi holds for twenty seconds.
      final user = await (cached == null ? ask() : ref.read(netMonitorProvider.notifier).unlessCutOff(ask));
      // A saved login of another role (e.g. one another app left on the same web
      // site) never opens the member app: drop it and ask for a sign-in.
      if (!_isTrainee(user)) return _signedOut(storage, userBox);
      try {
        await userBox.put(StorageKeys.cachedUser, user.toJson());
      } catch (_) {
        // Cache write failure is non-fatal — continue with the fresh user.
      }
      final activeGymId = await memberGymId(user, storage);
      _initializeFcm(activeGymId);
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
      if (cached == null) {
        return const AuthState(status: AuthStatus.unauthenticated);
      }
      // Notifications start here too: a tap that woke the app on a weak signal went nowhere, and
      // nothing that arrived later was heard until the app was closed and opened again.
      _initializeFcm(gymId);
      return AuthState(
        status: AuthStatus.authenticated,
        user: cached,
        currentGymId: gymId,
      );
    }
  }

  static bool _isTrainee(UserModel user) => roleClaim(user.role) == 'trainee';

  static Future<AuthState> _signedOut(
    SecureStorageService storage,
    Box<dynamic> userBox,
  ) async {
    await storage.clearAll();
    await userBox.clear();
    return const AuthState(status: AuthStatus.unauthenticated);
  }

  /// The cached profile, when there is one, it reads and it belongs to a trainee.
  static UserModel? _cachedTrainee(Object? cachedUserJson) {
    if (cachedUserJson == null) return null;
    try {
      final user = UserModel.fromJson(
        Map<String, dynamic>.from(cachedUserJson as Map),
      );
      return _isTrainee(user) ? user : null;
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
    if (role != 'trainee') {
      throw const ApiException(
        message:
            'This app is for members only. Use the role-specific app for your account.',
        statusCode: 403,
        errorCode: 'WRONG_APP_FOR_ROLE',
      );
    }

    final storage = ref.read(secureStorageProvider);
    await storage.saveTokens(
      accessToken: AccessToken(response.accessToken),
      refreshToken: RefreshToken(response.refreshToken),
    );
    await storage.saveUserId(UserId(response.user.id));

    // Determine gym ID: backend login returns a scalar user.gymId for the active
    // membership. Fall back to gymMemberships[0] for apps/flows that populate it
    // (some responses embed the full list, e.g. multi-gym trainer).
    final gymId = response.user.loginGymId;
    if (gymId != null && gymId.isNotEmpty) {
      await storage.saveCurrentGymId(GymId(gymId));
    }

    // The login response (UserResponse) omits gymMemberships / memberNumber.
    // Fetch the full profile so those fields are available immediately (e.g. QR
    // check-in screen reads user.gymMemberships to get the member number).
    final user = await _fetchProfileOr(response.user);
    await _cacheUser(user);
    // The profile names the gym when the login did not: without one every screen is empty.
    final activeGymId = await memberGymId(user, storage);

    state = AsyncData(AuthState(
      status: AuthStatus.authenticated,
      user: user,
      currentGymId: activeGymId,
    ));

    // Initialize FCM
    _initializeFcm(activeGymId);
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
      await userBox.put(StorageKeys.cachedUser, user.toJson());
    } catch (_) {}
  }

  Future<void> updateUser(UserModel user) async {
    final currentState = state.valueOrNull;
    if (currentState == null) return;

    final userBox = Hive.box(StorageKeys.userBox);
    await userBox.put(StorageKeys.cachedUser, user.toJson());

    state = AsyncData(currentState.copyWith(user: user));
  }

  /// The signed-in person chose a password of their own right after signing in: this phone stays
  /// signed in, and the app opens.
  Future<void> chooseOwnPassword(PasswordChange change) async {
    await ref.read(apiClientProvider).changePassword(change);
    final user = state.valueOrNull?.user;
    if (user == null) return;
    final settled = user.copyWith(onFirstPassword: false);
    await _cacheUser(settled);
    state = AsyncData(state.requireValue.copyWith(user: settled));
  }

  /// Set the active gym for this user. One-gym rule (FOUNDER_DECISIONS Q3,
  /// revised 2026-05-01): only invoked at initial gym link via the link-gym
  /// QR/code flow. Trainees cannot switch gyms after linking.
  Future<void> setActiveGym(String gymId) async {
    final storage = ref.read(secureStorageProvider);
    await storage.saveCurrentGymId(GymId(gymId));

    final currentState = state.valueOrNull;
    if (currentState != null) {
      state = AsyncData(currentState.copyWith(currentGymId: gymId));
    }
  }

  bool _askingWhoTheyAre = false;

  /// Asks the server which gym the member is in now, after it refused them theirs. When that
  /// changed the app starts over as if they had just signed in: nothing of the old gym stays.
  Future<void> askWhichGym() async {
    final signedIn = state.valueOrNull;
    if (_askingWhoTheyAre || signedIn?.user == null) return;
    _askingWhoTheyAre = true;
    try {
      final user = await ref.read(apiClientProvider).get<UserModel>(
            ApiEndpoints.profile,
            parser: (data) => UserModel.fromJson(data as Map<String, dynamic>),
          );
      if (user.standing == signedIn!.user!.standing) return;
      await _startOver(user);
    } on ApiException {
      // Asked again with the next refusal.
    } finally {
      _askingWhoTheyAre = false;
    }
  }

  Future<void> _startOver(UserModel user) async {
    await _cacheUser(user);
    final gymId = user.loginGymId;
    if (gymId != null && gymId.isNotEmpty) await ref.read(secureStorageProvider).saveCurrentGymId(GymId(gymId));
    ref.read(keepLastDataProvider.notifier).state = false;
    final startingOver = ref.read(startingOverProvider.notifier)..state = true;
    final letGo = ref.read(nobodySignedInProvider.notifier)..state = true;
    // The screens close and what they showed goes with them, before the new gym is asked.
    await Future<void>.delayed(const Duration(milliseconds: 200));
    state = AsyncData(AuthState(status: AuthStatus.authenticated, user: user, currentGymId: gymId));
    letGo.state = false;
    startingOver.state = false;
  }

  Future<void> logout() async {
    // First, while the login is still on the phone: the server only takes this from its owner.
    await ref.read(fcmServiceProvider).unregister();
    final storage = ref.read(secureStorageProvider);
    await storage.clearAll();

    final userBox = Hive.box(StorageKeys.userBox);
    await userBox.clear();

    final gymBox = Hive.box(StorageKeys.gymBox);
    await gymBox.clear();

    final planBox = Hive.box(StorageKeys.planFeaturesBox);
    await planBox.clear();

    state = const AsyncData(
      AuthState(status: AuthStatus.unauthenticated),
    );
  }

  void _initializeFcm(String? gymId) {
    final fcm = ref.read(fcmServiceProvider);
    fcm.initialize();
    fcm.subscribeToGlobal();
    if (gymId != null) {
      fcm.subscribeToGym(gymId);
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
    await gymBox.put(StorageKeys.gymBranding, branding.toJson());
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
  if (gymId == null || gymId.isEmpty) return null;

  BrandingHubService? service;
  bool disposed = false;

  () async {
    final storage = ref.read(secureStorageProvider);
    final token = await storage.getAccessToken();
    if (token == null || disposed) return;

    final svc = BrandingHubService(accessToken: token);
    svc.onBrandingUpdated = (_) {
      // Drop cached copy so the refetch reads fresh colours immediately.
      Hive.box(StorageKeys.gymBox).delete(StorageKeys.gymBranding);
      ref.invalidate(gymBrandingProvider);
    };

    await svc.connect();
    if (disposed) {
      await svc.disconnect();
      return;
    }
    await svc.subscribeToGym(gymId);
    service = svc;
  }();

  ref.onDispose(() {
    disposed = true;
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

extension GymStanding on UserModel {
  /// Which gym they are in and whether they still are.
  String get standing => '$loginGymId ${hasLeftTheGym ? 'left' : 'in'}';

  /// The gym removed them: they were a member, and are one of no gym now.
  bool get hasLeftTheGym {
    final memberships = gymMemberships ?? const <GymMembershipModel>[];
    return memberships.isNotEmpty && memberships.every((m) => m.isActive == false);
  }
}

extension on UserModel {
  /// The scalar `gymId`, falling back to the first membership when blank.
  String? get loginGymId {
    final scalar = gymId;
    if (scalar != null && scalar.isNotEmpty) return scalar;
    final memberships = gymMemberships;
    if (memberships == null || memberships.isEmpty) return scalar;
    return memberships.first.gymId;
  }
}
