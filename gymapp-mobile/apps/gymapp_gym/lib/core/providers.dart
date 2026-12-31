import 'dart:async';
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
// Network changes
// ---------------------------------------------------------------------------
/// One for the whole run of the app, never disposed: the service keeps listening to the
/// phone after its dispose, so the kiosk's own copy threw at every change of network once
/// the kiosk was closed.
final connectivityServiceProvider = Provider<ConnectivityService>((ref) {
  final service = ConnectivityService();
  unawaited(service.initialize());
  return service;
});

// ---------------------------------------------------------------------------
// Session-invalidated pulse — incremented by ApiClient when refresh-token
// fails so the AuthNotifier can clear state and route the user to /login.
// ---------------------------------------------------------------------------
final sessionInvalidatedProvider = StateProvider<int>((ref) => 0);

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
    net: ref.watch(netMonitorProvider.notifier),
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

  /// Check if user has permission for a given action.
  bool hasPermission(StaffPermission permission) {
    if (staffRole == null) return false;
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
    final opened = await _open();
    if (opened.status == AuthStatus.unauthenticated) unawaited(ref.read(fcmServiceProvider).nobodySignedIn());
    return opened;
  }

  Future<AuthState> _open() async {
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
    final kept = _cachedStaff(cachedUserJson);
    final UserModel user;
    try {
      Future<UserModel> ask() => ref.read(apiClientProvider).get<UserModel>(
            ApiEndpoints.profile,
            parser: (data) => _withRoleClaim(UserModel.fromJson(data as Map<String, dynamic>)),
          );
      // With a profile kept on the device there is no reason to wait for a request that a dead
      // Wi-Fi holds for twenty seconds.
      user = await (kept == null ? ask() : ref.read(netMonitorProvider.notifier).unlessCutOff(ask));
    } on UnauthorizedException {
      // Backend rejected the token (and refresh). Force login.
      return _signedOut(SavedLoginDrop.refusedByServer);
    } catch (failure) {
      return _startWithoutServer(kept, saved, failure);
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
  static AuthState _startWithoutServer(UserModel? cached, _SavedDesk saved, Object failure) {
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
      await Hive.box(StorageKeys.userBox).put(StorageKeys.cachedUser, plain);
    } catch (_) {
      // Not being able to keep a copy is no reason to refuse the login.
    }
  }

  Future<String?> _gymFor(UserModel user, _SavedDesk saved) async {
    final savedGymId = saved.gymId;
    if (savedGymId != null && savedGymId.isNotEmpty) return savedGymId;
    try {
      return await _gymFromProfile(user);
    } catch (_) {
      return savedGymId;
    }
  }

  void _startPush(AuthState opened) {
    try {
      _initializeFcm(opened.currentGymId);
    } catch (_) {
      // Notifications are optional (and off on the web); the login is not.
    }
  }

  Future<AuthState> _signedOut(SavedLoginDrop reason, {UserModel? foreign}) async {
    final detail = foreign == null ? ref.read(apiClientProvider).lastSessionEnd : 'role ${foreign.role}';
    final DroppedLogin why = (why: reason, detail: detail);
    _hadLogin = false;
    _lastDrop = why;
    try {
      await ref.read(secureStorageProvider).clearAll();
      await Hive.box(StorageKeys.userBox).clear();
    } catch (_) {
      // What could not be cleared is refused again at the next start.
    }
    return AuthState(status: AuthStatus.unauthenticated, dropped: why);
  }

  void _holdsLogin() {
    _hadLogin = true;
    _lastDrop = null;
  }

  /// The reason to show on the login screen. A login this run held and lost is explained
  /// once and the reason stays; a desk that has not signed in yet is told nothing, however
  /// many of the login screen's own requests the server refuses.
  Future<DroppedLogin?> _dropToShow(SecureStorageService storage) async {
    if (_hadLogin) {
      _hadLogin = false;
      _lastDrop = await _whyNoToken(storage);
    } else if (_lastDrop == null && await storage.hasUnreadableLogin()) {
      _lastDrop = (why: SavedLoginDrop.unreadable, detail: null);
    }
    return _lastDrop;
  }

  /// A login this run held is gone: the server ended the session while the app was open
  /// (the tokens were cleared and [build] ran again), or the browser can't read what it
  /// saved.
  Future<DroppedLogin?> _whyNoToken(SecureStorageService storage) async {
    final ended = ref.read(apiClientProvider).lastSessionEnd;
    if (ended != null || ref.read(sessionInvalidatedProvider) > 0) {
      return (why: SavedLoginDrop.refusedByServer, detail: ended);
    }
    return await storage.hasUnreadableLogin() ? (why: SavedLoginDrop.unreadable, detail: null) : null;
  }

  /// If secure storage doesn't yet hold the active gym (first launch after
  /// a token-only restore, or storage was cleared), pick the first active
  /// membership from the profile so the rest of the app has a gym context.
  Future<String?> _gymFromProfile(UserModel user) async {
    final memberships = user.gymMemberships ?? const [];
    final active = memberships.firstWhere(
      (m) => m.isActive ?? true,
      orElse: () => memberships.isNotEmpty
          ? memberships.first
          : const GymMembershipModel(gymId: ''),
    );
    if (active.gymId.isEmpty) return null;
    await ref.read(secureStorageProvider).saveCurrentGymId(GymId(active.gymId));
    return active.gymId;
  }

  /// The cached profile, when there is one, it reads and it belongs to staff.
  static UserModel? _cachedStaff(Object? cachedUserJson) {
    if (cachedUserJson == null) return null;
    try {
      final user = UserModel.fromJson(
        Map<String, dynamic>.from(cachedUserJson as Map),
      );
      return _isStaff(user) ? user : null;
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
    if (!_allowedRoles.contains(roleClaim(response.user.role))) {
      throw const ApiException(
        message:
            'This app is for gym staff and owners only. Use the role-specific app for your account.',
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

    await _forgetLastDesk();
    await Hive.box(StorageKeys.userBox).put(StorageKeys.cachedUser, response.user.toJson());

    // Backend login returns a scalar user.gymId for the active membership.
    // Fall back to the gymMemberships list when it's embedded in the response.
    final gymId = response.user.loginGymId;
    if (gymId != null && gymId.isNotEmpty) {
      await storage.saveCurrentGymId(GymId(gymId));
    }

    // The per-gym tier (owner / manager / receptionist) drives every
    // permission check in the app; read it from the token the BE just issued.
    final savedRole = staffRole ??
        StaffPermissions.roleFromAccessToken(
          response.accessToken,
          response.user.role,
        );
    await storage.saveUserRole(savedRole);

    _holdsLogin();
    state = AsyncData(AuthState(
      status: AuthStatus.authenticated,
      user: response.user,
      currentGymId: gymId,
      staffRole: savedRole,
    ));

    // Initialize FCM
    _initializeFcm(gymId);
  }

  /// The signed-in person chose a password of their own right after signing in: this phone stays
  /// signed in, and the app opens.
  Future<void> chooseOwnPassword(PasswordChange change) async {
    await ref.read(apiClientProvider).changePassword(change);
    final now = state.valueOrNull;
    final user = now?.user;
    if (now == null || user == null) return;
    final settled = user.copyWith(onFirstPassword: false);
    await _keepForOfflineStart(settled);
    state = AsyncData(AuthState(status: now.status, user: settled, currentGymId: now.currentGymId, staffRole: now.staffRole));
  }

  Future<void> logout() async {
    // Signing out on purpose is not a dropped login: nothing to explain on the login screen.
    _hadLogin = false;
    _lastDrop = null;
    // First, while the login is still on the phone: the server only takes this from its owner.
    await ref.read(fcmServiceProvider).unregister();
    final storage = ref.read(secureStorageProvider);
    await storage.clearAll();

    await _forgetLastDesk();

    state = const AsyncData(
      AuthState(status: AuthStatus.unauthenticated),
    );
  }

  /// Empties what the phone keeps of a person and their gym. Also before a sign-in: when the
  /// server ends a session nobody presses "sign out", and the next person's gym page showed
  /// the last person's gym.
  Future<void> _forgetLastDesk() async {
    ref.read(gymSuspendedProvider.notifier).state = false;
    AuthImage.clearCache();
    for (final box in const [StorageKeys.userBox, StorageKeys.gymBox, StorageKeys.planFeaturesBox]) {
      await Hive.box(box).clear();
    }
  }

  void _initializeFcm(String? gymId) {
    final fcm = ref.read(fcmServiceProvider);
    fcm.initialize();
    fcm.subscribeToGlobal();
    if (gymId != null) {
      fcm.subscribeToGym(gymId);
    }

    // Listen for config refresh to invalidate plan features
    fcm.onConfigRefresh.listen((_) {
      ref.invalidate(gymPlanFeaturesProvider);
    });

    // Listen for gym suspension
    fcm.onGymSuspensionChanged.listen((suspended) {
      ref.read(gymSuspendedProvider.notifier).state = suspended;
    });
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
    normalized['phone'] ??= contact['phone'];
    normalized['email'] ??= contact['email'];
  }
  final address = json['address'];
  if (address is Map<String, dynamic>) {
    final addr = Map<String, dynamic>.from(address);
    addr['governorate'] ??= addr['state'];
    addr['postalCode'] ??= addr['zipCode'];
    normalized['address'] = addr;
  }
  return normalized;
}

/// The gym as it is now, so a name or a phone changed on the web reaches the desk; the copy
/// kept on the phone only with no network. Null when there is neither.
final activeGymProvider = FutureProvider<GymModel?>((ref) async {
  final gymId = ref.watch(currentGymIdProvider);
  if (gymId.isEmpty) return null;
  final gymBox = Hive.box(StorageKeys.gymBox);
  try {
    final json = await ref.read(apiClientProvider).get<Map<String, dynamic>>(
          ApiEndpoints.gymById(GymId(gymId)),
          parser: (data) => _normalizeGymJson(data as Map<String, dynamic>),
        );
    final gym = GymModel.fromJson(json);
    await gymBox.put(StorageKeys.cachedGym, json);
    return gym;
  } catch (e, st) {
    debugPrint('[activeGym] fetch failed: $e\n$st');
    return _keptGym(gymBox.get(StorageKeys.cachedGym));
  }
});

GymModel? _keptGym(Object? kept) {
  if (kept == null) return null;
  try {
    // Through JSON text: the box hands back untyped maps, and the model wants typed ones.
    return GymModel.fromJson(jsonDecode(jsonEncode(kept)) as Map<String, dynamic>);
  } catch (_) {
    return null; // Kept by an older version of the app.
  }
}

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
final gymSuspendedProvider = StateProvider<bool>((ref) => false);

// ---------------------------------------------------------------------------
// Gym Branding
// ---------------------------------------------------------------------------
/// The gym's logo and colours: the copy kept on the phone at once, so the app opens in the
/// gym's own colours, then what the server has now. With only the kept copy, a logo changed
/// on the web never reached the desk. Null for a gym that never set any (404).
final gymBrandingProvider = StreamProvider<GymBrandingModel?>((ref) async* {
  final gymId = ref.watch(currentGymIdProvider);
  if (gymId.isEmpty) {
    yield null;
    return;
  }
  final kept = _keptBranding();
  if (kept != null) yield kept;
  try {
    final branding = await ref.read(apiClientProvider).get<GymBrandingModel>(
          ApiEndpoints.gymBranding(GymId(gymId)),
          parser: (data) => GymBrandingModel.fromJson(data as Map<String, dynamic>),
        );
    await Hive.box(StorageKeys.gymBox).put(StorageKeys.gymBranding, branding.toJson());
    yield branding;
  } catch (e) {
    if (e is NotFoundException) {
      yield null;
    } else if (kept == null) {
      rethrow;
    }
  }
});

GymBrandingModel? _keptBranding() {
  try {
    final kept = Hive.box(StorageKeys.gymBox).get(StorageKeys.gymBranding);
    return kept == null ? null : GymBrandingModel.fromJson(Map<String, dynamic>.from(kept as Map));
  } catch (_) {
    return null;
  }
}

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
  if (fromState != null && fromState.isNotEmpty) return fromState;
  final user = auth.user;
  if (user == null) return '';
  if (user.gymId != null && user.gymId!.isNotEmpty) return user.gymId!;
  final memberships = user.gymMemberships ?? const [];
  if (memberships.isEmpty) return '';
  final active = memberships.firstWhere(
    (m) => m.isActive ?? true,
    orElse: () => memberships.first,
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
    if (scalar != null && scalar.isNotEmpty) return scalar;
    final memberships = gymMemberships;
    if (memberships == null || memberships.isEmpty) return scalar;
    return memberships.first.gymId;
  }
}
