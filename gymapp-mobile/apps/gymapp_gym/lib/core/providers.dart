import 'package:gymapp_core/mut_switch.dart'; import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'permissions.dart';

// ---------------------------------------------------------------------------
// Secure Storage
// ---------------------------------------------------------------------------
final secureStorageProvider = Provider<SecureStorageService>((ref) {
  return SecureStorageService();
});

// ---------------------------------------------------------------------------
// Connectivity Service
// ---------------------------------------------------------------------------
final connectivityServiceProvider = Provider<ConnectivityService>((ref) {
  final service = ConnectivityService();
  if (!mutOn(13943)) { service.initialize(); }
  if (!mutOn(13944)) { ref.onDispose(service.dispose); }
  return service;
});

// ---------------------------------------------------------------------------
// Offline Queue Service
// ---------------------------------------------------------------------------
final offlineQueueServiceProvider = Provider<OfflineQueueService>((ref) {
  final service = OfflineQueueService();
  if (!mutOn(13945)) { service.initialize(); }
  return service;
});

// ---------------------------------------------------------------------------
// Session-invalidated pulse — incremented by ApiClient when refresh-token
// fails so the AuthNotifier can clear state and route the user to /login.
// ---------------------------------------------------------------------------
final sessionInvalidatedProvider = StateProvider<int>((ref) => (mutOn(13946) ? (1) : (0)));

// ---------------------------------------------------------------------------
// API Client
// ---------------------------------------------------------------------------
final apiClientProvider = Provider<ApiClient>((ref) {
  final storage = ref.watch(secureStorageProvider);
  return ApiClient(
    baseUrl: ApiBaseUrl.resolve(),
    storage: storage,
    onAuthInvalidated: () async {
      // Bumping this StateProvider re-triggers AuthNotifier.build (which
      // watches it), and build() flips the state to unauthenticated when
      // there is no token. Router redirect picks that up and navigates to
      // /login automatically.
      final current = ref.read(sessionInvalidatedProvider);
      ref.read(sessionInvalidatedProvider.notifier).state = current + 1;
    },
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

/// Why a login that was saved on the device did not open the app, so the login screen can
/// say so instead of silently asking for the password again.
enum SavedLoginDrop {
  /// The server no longer accepts it (expired, replaced or revoked).
  refusedByServer,

  /// It belongs to an account that is not staff (another app's login on the same web site).
  notStaffAccount,

  /// The web only: it is still in the browser but can't be read back.
  unreadable,
}

/// A dropped saved login: the reason, and a short technical line for support when the
/// network layer has one (which request, and what the server answered).
typedef DroppedLogin = ({SavedLoginDrop why, String? detail});

class AuthState {
  final AuthStatus status;
  final UserModel? user;
  final String? currentGymId;
  final String? staffRole;

  /// Why a saved login could not be reopened although it is still saved: the
  /// server could not be reached (or answered something unreadable) and no
  /// profile was kept for an offline start. The login screen shows it with a
  /// "try again" instead of silently asking for the password.
  final Object? restoreFailure;

  /// Set when a saved login was dropped at start-up or the server ended the session.
  final DroppedLogin? dropped;

  const AuthState({
    this.status = AuthStatus.unknown,
    this.user,
    this.currentGymId,
    this.staffRole,
    this.restoreFailure,
    this.dropped,
  });

  AuthState copyWith({
    AuthStatus? status,
    UserModel? user,
    String? currentGymId,
    String? staffRole,
  }) {
    return AuthState(
      status: (mutOn(13951) ? ((this.status)) : (status ?? this.status)),
      user: (mutOn(13952) ? ((this.user)) : (user ?? this.user)),
      currentGymId: (mutOn(13953) ? ((this.currentGymId)) : (currentGymId ?? this.currentGymId)),
      staffRole: (mutOn(13954) ? ((this.staffRole)) : (staffRole ?? this.staffRole)),
    );
  }

  /// Check if user has permission for a given action.
  bool hasPermission(StaffPermission permission) {
    if (staffRole == null) return (mutOn(13956) ? (true) : (false));
    return StaffPermissions.hasPermission(staffRole!, permission);
  }
}

/// What the device keeps beside the tokens: the gym the desk works in and the staff tier.
typedef _SavedDesk = ({String? gymId, String? role});

class AuthNotifier extends AsyncNotifier<AuthState> {
  /// This run has held a login: one found saved at start, or one made at the login screen.
  bool _hadLogin = false;

  /// Why this run's login was dropped. Kept while signed out: the login screen's own
  /// requests are refused too (nobody is signed in), and each refusal runs [build] again.
  /// Without this, a desk that never signed in was told to "sign in again", and a real
  /// reason was replaced by that refusal a few seconds later.
  DroppedLogin? _lastDrop;

  @override
  Future<AuthState> build() async {
    // Re-run when ApiClient signals refresh-token failure so we clear state
    // and the router redirects to /login.
    ref.watch(sessionInvalidatedProvider);
    final storage = ref.watch(secureStorageProvider);
    final token = await storage.getAccessToken();
    if (token == null) {
      return AuthState(status: AuthStatus.unauthenticated, dropped: await _dropToShow(storage));
    }
    _holdsLogin();

    final cachedUserJson = _keptProfileJson();
    final _SavedDesk saved = (gymId: await storage.getCurrentGymId(), role: await storage.getUserRole());

    // Always validate the token with the backend on startup. The AuthInterceptor
    // will transparently refresh on 401 — if refresh also fails, this throws
    // UnauthorizedException and we sign the user out.
    final UserModel user;
    try {
      user = await ref.read(apiClientProvider).get<UserModel>(
            ApiEndpoints.profile,
            parser: (data) => _withRoleClaim(UserModel.fromJson(data as Map<String, dynamic>)),
          );
    } on UnauthorizedException {
      // Backend rejected the token (and refresh). Force login.
      return _signedOut(SavedLoginDrop.refusedByServer);
    } catch (failure) {
      return _startWithoutServer(cachedUserJson, saved, failure);
    }

    // A saved login of another role (e.g. one another app left on the same web
    // site) never opens the staff app: drop it and ask for a sign-in.
    if (!_isStaff(user)) return _signedOut(SavedLoginDrop.notStaffAccount, foreign: user);

    // The profile just came from the server, so the login is good. Nothing below
    // may send the desk back to the login screen: on the web the kept profile is
    // emptied every time another of the three apps is opened in the same browser,
    // so a failed save or push set-up used to look like a sign-out.
    await _keepForOfflineStart(user);
    final opened = AuthState(
      status: AuthStatus.authenticated,
      user: user,
      currentGymId: await _gymFor(user, saved),
      staffRole: saved.role,
    );
    _startPush(opened);
    return opened;
  }

  /// Network / server unreachable: fall back to the kept profile so the desk can
  /// keep working. With none kept, stay on the login screen but say why, and keep
  /// the saved login for the next try.
  static AuthState _startWithoutServer(Object? cachedUserJson, _SavedDesk saved, Object failure) {
    final cached = _cachedStaff(cachedUserJson);
    if (cached == null) {
      return AuthState(status: AuthStatus.unauthenticated, restoreFailure: failure);
    }
    return AuthState(
      status: AuthStatus.authenticated,
      user: cached,
      currentGymId: saved.gymId,
      staffRole: saved.role,
    );
  }

  static Object? _keptProfileJson() {
    try {
      return Hive.box(StorageKeys.userBox).get(StorageKeys.cachedUser);
    } catch (_) {
      return null; // The browser's store is closed or blocked: start without a kept profile.
    }
  }

  static Future<void> _keepForOfflineStart(UserModel user) async {
    try {
      // Through JSON text, so only plain maps, lists and strings reach the box.
      final plain = jsonDecode(jsonEncode(user.toJson())) as Map<String, dynamic>;
      if (!mutOn(13965)) { await Hive.box(StorageKeys.userBox).put(StorageKeys.cachedUser, plain); }
    } catch (_) {
      // Not being able to keep a copy is no reason to refuse the login.
    }
  }

  Future<String?> _gymFor(UserModel user, _SavedDesk saved) async {
    final savedGymId = saved.gymId;
    if (savedGymId != null && (mutOn(13968) ? (savedGymId.isEmpty) : (savedGymId.isNotEmpty))) return savedGymId;
    try {
      return await _gymFromProfile(user);
    } catch (_) {
      return savedGymId;
    }
  }

  void _startPush(AuthState opened) {
    try {
      if (!mutOn(13969)) { _initializeFcm(opened.currentGymId); }
    } catch (_) {
      // Notifications are optional (and off on the web); the login is not.
    }
  }

  Future<AuthState> _signedOut(SavedLoginDrop reason, {UserModel? foreign}) async {
    final detail = foreign == null ? ref.read(apiClientProvider).lastSessionEnd : 'role ${foreign.role}';
    final DroppedLogin why = (why: reason, detail: detail);
    if (!mutOn(13971)) { _hadLogin = (mutOn(13972) ? (true) : (false)); }
    if (!mutOn(13973)) { _lastDrop = why; }
    try {
      if (!mutOn(13974)) { await ref.read(secureStorageProvider).clearAll(); }
      if (!mutOn(13975)) { await Hive.box(StorageKeys.userBox).clear(); }
    } catch (_) {
      // What could not be cleared is refused again at the next start.
    }
    return AuthState(status: AuthStatus.unauthenticated, dropped: why);
  }

  void _holdsLogin() {
    if (!mutOn(13976)) { _hadLogin = (mutOn(13977) ? (false) : (true)); }
    if (!mutOn(13978)) { _lastDrop = null; }
  }

  /// The reason to show on the login screen. A login this run held and lost is explained
  /// once and the reason stays; a desk that has not signed in yet is told nothing, however
  /// many of the login screen's own requests the server refuses.
  Future<DroppedLogin?> _dropToShow(SecureStorageService storage) async {
    if ((mutOn(13979) ? (!(_hadLogin)) : (_hadLogin))) {
      if (!mutOn(13980)) { _hadLogin = (mutOn(13981) ? (true) : (false)); }
      if (!mutOn(13982)) { _lastDrop = await _whyNoToken(storage); }
    } else if ((mutOn(13983) ? (_lastDrop == null || await storage.hasUnreadableLogin()) : (_lastDrop == null && await storage.hasUnreadableLogin()))) {
      if (!mutOn(13985)) { _lastDrop = (why: SavedLoginDrop.unreadable, detail: null); }
    }
    return _lastDrop;
  }

  /// A login this run held is gone: the server ended the session while the app was open
  /// (the tokens were cleared and [build] ran again), or the browser can't read what it
  /// saved.
  Future<DroppedLogin?> _whyNoToken(SecureStorageService storage) async {
    final ended = ref.read(apiClientProvider).lastSessionEnd;
    if ((mutOn(13986) ? (ended != null && ref.read(sessionInvalidatedProvider) > 0) : (ended != null || (mutOn(13988) ? (ref.read(sessionInvalidatedProvider) >= 0) : mutOn(13989) ? (ref.read(sessionInvalidatedProvider) <= 0) : (ref.read(sessionInvalidatedProvider) > 0))))) {
      return (why: SavedLoginDrop.refusedByServer, detail: ended);
    }
    return (mutOn(13990) ? (!(await storage.hasUnreadableLogin())) : (await storage.hasUnreadableLogin())) ? (why: SavedLoginDrop.unreadable, detail: null) : null;
  }

  /// If secure storage doesn't yet hold the active gym (first launch after
  /// a token-only restore, or storage was cleared), pick the first active
  /// membership from the profile so the rest of the app has a gym context.
  Future<String?> _gymFromProfile(UserModel user) async {
    final memberships = user.gymMemberships ?? const [];
    final active = (mutOn(13991) ? (memberships.lastWhere(
      (m) => m.isActive ?? true,
      orElse: () => memberships.isNotEmpty
          ? memberships.first
          : const GymMembershipModel(gymId: ''),
    )) : (memberships.firstWhere(
      (m) => m.isActive ?? (mutOn(13992) ? (false) : (true)),
      orElse: () => (mutOn(13993) ? (!(memberships.isNotEmpty)) : mutOn(13994) ? (memberships.isEmpty) : (memberships.isNotEmpty))
          ? (mutOn(13995) ? (memberships.last) : (memberships.first))
          : const GymMembershipModel(gymId: ''),
    )));
    if ((mutOn(13996) ? (!(active.gymId.isEmpty)) : mutOn(13997) ? (active.gymId.isNotEmpty) : (active.gymId.isEmpty))) return null;
    if (!mutOn(13998)) { await ref.read(secureStorageProvider).saveCurrentGymId(GymId(active.gymId)); }
    return active.gymId;
  }

  /// The cached profile, when there is one, it reads and it belongs to staff.
  static UserModel? _cachedStaff(Object? cachedUserJson) {
    if (cachedUserJson == null) return null;
    try {
      final user = UserModel.fromJson(
        Map<String, dynamic>.from(cachedUserJson as Map),
      );
      return (mutOn(14000) ? (!(_isStaff(user))) : (_isStaff(user))) ? user : null;
    } catch (_) {
      return null; // Corrupt cache.
    }
  }

  /// BE role claims admitted by the staff app (GymStaff, GymOwner).
  static const _allowedRoles = {'staff', 'owner'};

  static bool _isStaff(UserModel user) => _allowedRoles.contains(roleClaim(user.role));

  /// The profile endpoint names the role `GymStaff` / `GymOwner`; the rest of the app (and
  /// the sign-in answer) uses `staff` / `owner`. One spelling from here on, so a desk that
  /// reopens the app is the same user it was right after signing in.
  static UserModel _withRoleClaim(UserModel user) => user.copyWith(role: roleClaim(user.role));

  Future<void> login(AuthResponse response, {String? staffRole}) async {
    // App-gate: this is the gym staff app — only GymStaff (Receptionist /
    // Manager) and GymOwner principals are allowed. Reject trainees, trainers,
    // and platform admins at the door so they fail fast with a clear message
    // instead of cascading 403s when staff-only endpoints reject their JWT.
    // BE serializes roles via UserRoleExtensions.ToRoleClaim:
    // GymStaff → "staff", GymOwner → "owner".
    if ((mutOn(14001) ? (_allowedRoles.contains(roleClaim(response.user.role))) : (!_allowedRoles.contains(roleClaim(response.user.role))))) {
      throw const ApiException(
        message:
            'This app is for gym staff and owners only. Use the role-specific app for your account.',
        statusCode: 403,
        errorCode: 'WRONG_APP_FOR_ROLE',
      );
    }

    final storage = ref.read(secureStorageProvider);
    if (!mutOn(14003)) { await storage.saveTokens(
      accessToken: AccessToken(response.accessToken),
      refreshToken: RefreshToken(response.refreshToken),
    ); }
    if (!mutOn(14004)) { await storage.saveUserId(UserId(response.user.id)); }

    final userBox = Hive.box(StorageKeys.userBox);
    if (!mutOn(14005)) { await userBox.put(StorageKeys.cachedUser, response.user.toJson()); }

    // Backend login returns a scalar user.gymId for the active membership.
    // Fall back to the gymMemberships list when it's embedded in the response.
    final gymId = response.user.loginGymId;
    if (gymId != null && (mutOn(14008) ? (gymId.isEmpty) : (gymId.isNotEmpty))) {
      if (!mutOn(14009)) { await storage.saveCurrentGymId(GymId(gymId)); }
    }

    // The per-gym tier (owner / manager / receptionist) drives every
    // permission check in the app; read it from the token the BE just issued.
    final savedRole = staffRole ??
        StaffPermissions.roleFromAccessToken(
          response.accessToken,
          response.user.role,
        );
    if (!mutOn(14010)) { await storage.saveUserRole(savedRole); }

    if (!mutOn(14011)) { _holdsLogin(); }
    if (!mutOn(14012)) { state = AsyncData(AuthState(
      status: AuthStatus.authenticated,
      user: response.user,
      currentGymId: gymId,
      staffRole: savedRole,
    )); }

    // Initialize FCM
    if (!mutOn(14013)) { _initializeFcm(gymId); }
  }

  Future<void> updateUser(UserModel user) async {
    final currentState = state.valueOrNull;
    if (currentState == null) return;

    final userBox = Hive.box(StorageKeys.userBox);
    if (!mutOn(14015)) { await userBox.put(StorageKeys.cachedUser, user.toJson()); }

    if (!mutOn(14016)) { state = AsyncData(currentState.copyWith(user: user)); }
  }

  Future<void> switchGym(String gymId) async {
    final storage = ref.read(secureStorageProvider);
    if (!mutOn(14017)) { await storage.saveCurrentGymId(GymId(gymId)); }

    final currentState = state.valueOrNull;
    if (currentState != null) {
      if (!mutOn(14019)) { state = AsyncData(currentState.copyWith(currentGymId: gymId)); }
    }

    // Re-fetch plan features for new gym
    if (!mutOn(14020)) { ref.invalidate(gymPlanFeaturesProvider); }
    if (!mutOn(14021)) { ref.invalidate(activeGymProvider); }
  }

  Future<void> logout() async {
    // Signing out on purpose is not a dropped login: nothing to explain on the login screen.
    if (!mutOn(14022)) { _hadLogin = (mutOn(14023) ? (true) : (false)); }
    if (!mutOn(14024)) { _lastDrop = null; }
    final storage = ref.read(secureStorageProvider);
    if (!mutOn(14025)) { await storage.clearAll(); }

    final userBox = Hive.box(StorageKeys.userBox);
    if (!mutOn(14026)) { await userBox.clear(); }

    final gymBox = Hive.box(StorageKeys.gymBox);
    if (!mutOn(14027)) { await gymBox.clear(); }

    final planBox = Hive.box(StorageKeys.planFeaturesBox);
    if (!mutOn(14028)) { await planBox.clear(); }

    if (!mutOn(14029)) { state = const AsyncData(
      AuthState(status: AuthStatus.unauthenticated),
    ); }
  }

  void _initializeFcm(String? gymId) {
    final fcm = ref.read(fcmServiceProvider);
    if (!mutOn(14030)) { fcm.initialize(); }
    if (!mutOn(14031)) { fcm.subscribeToGlobal(); }
    if (gymId != null) {
      if (!mutOn(14033)) { fcm.subscribeToGym(gymId); }
    }

    // Listen for config refresh to invalidate plan features
    if (!mutOn(14034)) { fcm.onConfigRefresh.listen((_) {
      if (!mutOn(14035)) { ref.invalidate(gymPlanFeaturesProvider); }
    }); }

    // Listen for gym suspension
    if (!mutOn(14036)) { fcm.onGymSuspensionChanged.listen((suspended) {
      if (!mutOn(14037)) { ref.read(gymSuspendedProvider.notifier).state = suspended; }
    }); }
  }
}

final authProvider = AsyncNotifierProvider<AuthNotifier, AuthState>(
  AuthNotifier.new,
);

// ---------------------------------------------------------------------------
// Active Gym
// ---------------------------------------------------------------------------
/// BE GymModel response nests contact/address fields the Flutter GymModel
/// expects flat. Normalize so the existing fromJson can consume it.
Map<String, dynamic> _normalizeGymJson(Map<String, dynamic> json) {
  final normalized = Map<String, dynamic>.from(json);
  final contact = json['contact'];
  if (contact is Map<String, dynamic>) {
    if (!mutOn(14039)) { normalized['phone'] ??= contact['phone']; }
    if (!mutOn(14040)) { normalized['email'] ??= contact['email']; }
  }
  final address = json['address'];
  if (address is Map<String, dynamic>) {
    final addr = Map<String, dynamic>.from(address);
    if (!mutOn(14042)) { addr['governorate'] ??= addr['state']; }
    if (!mutOn(14043)) { addr['postalCode'] ??= addr['zipCode']; }
    if (!mutOn(14044)) { normalized['address'] = addr; }
  }
  return normalized;
}

final activeGymProvider = FutureProvider<GymModel?>((ref) async {
  final gymId = ref.watch(currentGymIdProvider);
  if (gymId.isEmpty) return null;

  // Try cache first
  final gymBox = Hive.box(StorageKeys.gymBox);
  final cachedJson = gymBox.get(StorageKeys.cachedGym);
  if (cachedJson != null) {
    try {
      return GymModel.fromJson(
        Map<String, dynamic>.from(cachedJson as Map),
      );
    } catch (_) {
      // Fall through
    }
  }

  try {
    final apiClient = ref.read(apiClientProvider);
    final gym = await apiClient.get<GymModel>(
      ApiEndpoints.gymById(GymId(gymId)),
      parser: (data) =>
          GymModel.fromJson(_normalizeGymJson(data as Map<String, dynamic>)),
    );
    // Cache write must not nullify the live response if Hive trips over a
    // nested non-primitive (freezed toJson does not always recurse).
    try {
      await gymBox.put(StorageKeys.cachedGym, gym.toJson());
    } catch (e) {
      debugPrint('[activeGym] cache write failed: $e');
    }
    return gym;
  } catch (e, st) {
    debugPrint('[activeGym] fetch failed: $e\n$st');
    return null;
  }
});

// ---------------------------------------------------------------------------
// Plan Features -- overrides the core placeholder
// ---------------------------------------------------------------------------
final gymPlanFeaturesProvider = FutureProvider<PlanFeaturesModel>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  final authState = ref.watch(authProvider);

  if (authState.valueOrNull?.status != AuthStatus.authenticated) {
    throw Exception('Not authenticated');
  }

  // Network first: an admin Deploy (FCM config_refresh) invalidates this
  // provider and must see the new plan, not the copy cached at login. The
  // cache only serves offline launches.
  final planBox = Hive.box(StorageKeys.planFeaturesBox);
  try {
    final features = await apiClient.get<PlanFeaturesModel>(
      ApiEndpoints.planFeatures,
      parser: (data) =>
          PlanFeaturesModel.fromJson(data as Map<String, dynamic>),
    );
    try {
      // toJson() leaves the nested feature items as objects, which Hive
      // cannot store; round-trip through JSON to get plain maps.
      await planBox.put(
        StorageKeys.cachedPlanFeatures,
        jsonDecode(jsonEncode(features.toJson())),
      );
    } catch (e) {
      debugPrint('[planFeatures] cache write failed: $e');
    }
    return features;
  } catch (_) {
    final cachedJson = planBox.get(StorageKeys.cachedPlanFeatures);
    if (cachedJson != null) {
      return PlanFeaturesModel.fromJson(
        jsonDecode(jsonEncode(cachedJson)) as Map<String, dynamic>,
      );
    }
    rethrow;
  }
});

// ---------------------------------------------------------------------------
// Gym Suspended State
// ---------------------------------------------------------------------------
final gymSuspendedProvider = StateProvider<bool>((ref) => (mutOn(14054) ? (true) : (false)));

// ---------------------------------------------------------------------------
// Gym Branding
// ---------------------------------------------------------------------------
final gymBrandingProvider = FutureProvider<GymBrandingModel?>((ref) async {
  final gymId = ref.watch(currentGymIdProvider);
  if ((mutOn(14055) ? (!(gymId.isEmpty)) : mutOn(14056) ? (gymId.isNotEmpty) : (gymId.isEmpty))) return null;

  final gymBox = Hive.box(StorageKeys.gymBox);
  final cachedJson = gymBox.get(StorageKeys.gymBranding);
  if (cachedJson != null) {
    try {
      return GymBrandingModel.fromJson(
        Map<String, dynamic>.from(cachedJson as Map),
      );
    } catch (_) {
      // Fall through
    }
  }

  try {
    final apiClient = ref.read(apiClientProvider);
    final branding = await apiClient.get<GymBrandingModel>(
      ApiEndpoints.gymBranding(GymId(gymId)),
      parser: (data) => GymBrandingModel.fromJson(data as Map<String, dynamic>),
    );
    if (!mutOn(14058)) { await gymBox.put(StorageKeys.gymBranding, branding.toJson()); }
    return branding;
  } catch (_) {
    return null;
  }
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

// ---------------------------------------------------------------------------
// Current Gym Id
// ---------------------------------------------------------------------------
/// Resolves the active gym id with a sensible fallback chain so screens never
/// fire requests against /gyms//... when secure storage hasn't been hydrated.
/// Order: AuthState.currentGymId → UserModel.gymId → first active membership
/// from /identity/profile.
final currentGymIdProvider = Provider<String>((ref) {
  final auth = ref.watch(authProvider).valueOrNull;
  if (auth == null) return '';
  final fromState = auth.currentGymId;
  if (fromState != null && (mutOn(14062) ? (fromState.isEmpty) : (fromState.isNotEmpty))) return fromState;
  final user = auth.user;
  if (user == null) return '';
  if (user.gymId != null && (mutOn(14066) ? (user.gymId!.isEmpty) : (user.gymId!.isNotEmpty))) return user.gymId!;
  final memberships = user.gymMemberships ?? const [];
  if ((mutOn(14068) ? (!(memberships.isEmpty)) : mutOn(14069) ? (memberships.isNotEmpty) : (memberships.isEmpty))) return '';
  final active = memberships.firstWhere(
    (m) => m.isActive ?? (mutOn(14072) ? (false) : (true)),
    orElse: () => (mutOn(14073) ? (memberships.last) : (memberships.first)),
  );
  return active.gymId;
});

// ---------------------------------------------------------------------------
// Staff Role convenience provider
// ---------------------------------------------------------------------------
final staffRoleProvider = Provider<String?>((ref) {
  final authState = ref.watch(authProvider);
  return authState.valueOrNull?.staffRole;
});

extension on UserModel {
  /// The scalar `gymId`, falling back to the first membership when blank.
  String? get loginGymId {
    final scalar = gymId;
    if (scalar != null && (mutOn(14076) ? (scalar.isEmpty) : (scalar.isNotEmpty))) return scalar;
    final memberships = gymMemberships;
    if (memberships == null || (mutOn(14079) ? (memberships.isNotEmpty) : (memberships.isEmpty))) return scalar;
    return memberships.first.gymId;
  }
}
