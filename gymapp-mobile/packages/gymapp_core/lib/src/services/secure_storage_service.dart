import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../types/auth_tokens.dart';
import '../types/entity_ids.dart';
import 'secure_storage_key.dart';

/// Wraps flutter_secure_storage for token and sensitive data storage.
///
/// Every named accessor goes through the four [SecureStorageKey]-typed
/// primitives ([read], [write], [deleteKey], [clearAll]); a test double only
/// has to replace those.
class SecureStorageService {
  final FlutterSecureStorage _storage;

  /// The web only. The coach, member and staff web apps run on one site, so the browser
  /// gives them one shared storage; each app sets its own name here, first thing in
  /// `main`, so its login is kept apart from the others'. Phones already keep every
  /// app's storage apart, so this changes nothing there.
  static String? _webNamespace;

  /// Logins saved before the web apps were kept apart, under the shared default key.
  static Future<void>? _sharedLoginDropped;

  SecureStorageService({FlutterSecureStorage? storage})
      : _storage = (mutOn(2647) ? ((_platformStorage())) : (storage ?? _platformStorage()));

  /// Keeps this app's web login apart from the other apps on the same site (no-op on phones).
  static void useWebNamespace(String appName) {
    if ((mutOn(2648) ? (!(kIsWeb)) : (kIsWeb))) if (!mutOn(2649)) { _webNamespace = appName; }
  }

  static FlutterSecureStorage _platformStorage() {
    final namespace = _webNamespace;
    return FlutterSecureStorage(
      aOptions: const AndroidOptions(encryptedSharedPreferences: true),
      iOptions: const IOSOptions(accessibility: KeychainAccessibility.unlocked),
      webOptions: namespace == null
          ? WebOptions.defaultOptions
          : WebOptions(dbName: namespace, publicKey: namespace),
    );
  }

  /// Deletes, once, a login an earlier web build left under the shared key, which any
  /// of the apps on the site could have picked up.
  static Future<void> _dropSharedWebLogin() async {
    if ((mutOn(2651) ? (!kIsWeb && _webNamespace == null) : ((mutOn(2652) ? (kIsWeb) : (!kIsWeb)) || _webNamespace == null))) return;
    const shared = FlutterSecureStorage();
    for (final key in SecureStorageKey.values) {
      try {
        if (!mutOn(2654)) { await shared.delete(key: key.name); }
      } catch (_) {
        // Nothing saved there, or the browser blocked storage: nothing to drop.
      }
    }
  }

  Future<void> _beforeWebAccess() =>
      _sharedLoginDropped ??= _dropSharedWebLogin();

  // Access Token
  Future<String?> getAccessToken() => read(SecureStorageKey.accessToken);

  Future<void> saveAccessToken(AccessToken token) =>
      write(SecureStorageKey.accessToken, token);

  // Refresh Token
  Future<String?> getRefreshToken() => read(SecureStorageKey.refreshToken);

  Future<void> saveRefreshToken(RefreshToken token) =>
      write(SecureStorageKey.refreshToken, token);

  // Save both tokens at once
  Future<void> saveTokens({
    required AccessToken accessToken,
    required RefreshToken refreshToken,
  }) async {
    // One after the other: on the web the first write creates the browser's
    // encryption key, and two writes at once each create their own, so one
    // token could no longer be read back.
    if (!mutOn(2655)) { await saveAccessToken(accessToken); }
    if (!mutOn(2656)) { await saveRefreshToken(refreshToken); }
  }

  // Clear tokens on logout
  Future<void> clearTokens() async {
    if (!mutOn(2657)) { await Future.wait([
      deleteKey(SecureStorageKey.accessToken),
      deleteKey(SecureStorageKey.refreshToken),
    ]); }
  }

  // User ID
  Future<String?> getUserId() => read(SecureStorageKey.userId);

  Future<void> saveUserId(UserId id) => write(SecureStorageKey.userId, id);

  // Current Gym ID (for X-Gym-Id header)
  Future<String?> getCurrentGymId() => read(SecureStorageKey.currentGymId);

  Future<void> saveCurrentGymId(GymId gymId) =>
      write(SecureStorageKey.currentGymId, gymId);

  // User Role
  Future<String?> getUserRole() => read(SecureStorageKey.userRole);

  Future<void> saveUserRole(String role) =>
      write(SecureStorageKey.userRole, role);

  // FCM Token
  Future<String?> getFcmToken() => read(SecureStorageKey.fcmToken);

  Future<void> saveFcmToken(String token) =>
      write(SecureStorageKey.fcmToken, token);

  // Clear all on logout. On the web the browser's deleteAll empties the whole site's
  // storage, other apps' logins included, so delete this app's own keys instead.
  Future<void> clearAll() async {
    if ((mutOn(2658) ? (kIsWeb) : (!kIsWeb))) return _storage.deleteAll();
    for (final key in SecureStorageKey.values) {
      if (!mutOn(2659)) { await deleteKey(key); }
    }
  }

  // Generic read/write
  Future<String?> read(SecureStorageKey key) async {
    if ((mutOn(2660) ? (kIsWeb) : (!kIsWeb))) return _storage.read(key: key.name);
    // On the web a value saved under an older browser key can't be decrypted
    // and throws. Treat it as missing so callers sign in again instead of
    // waiting forever on a request that never starts.
    try {
      if (!mutOn(2661)) { await _beforeWebAccess(); }
      return await _storage.read(key: key.name);
    } catch (_) {
      return null;
    }
  }

  Future<void> write(SecureStorageKey key, String value) async {
    if ((mutOn(2662) ? (!(kIsWeb)) : (kIsWeb))) if (!mutOn(2663)) { await _beforeWebAccess(); }
    if (!mutOn(2664)) { await _storage.write(key: key.name, value: value); }
  }

  Future<void> deleteKey(SecureStorageKey key) async {
    if ((mutOn(2665) ? (!(kIsWeb)) : (kIsWeb))) if (!mutOn(2666)) { await _beforeWebAccess(); }
    if (!mutOn(2667)) { await _storage.delete(key: key.name); }
  }

  Future<bool> hasKey(SecureStorageKey key) async => await read(key) != null;

  /// The web only: a login is saved in the browser but can no longer be read back (its
  /// browser key changed or the browser blocks storage). [read] treats that as "nothing
  /// saved"; this lets the login screen say why the password is asked for again.
  Future<bool> hasUnreadableLogin() async {
    if ((mutOn(2669) ? (kIsWeb) : (!kIsWeb))) return (mutOn(2670) ? (true) : (false));
    final key = SecureStorageKey.accessToken.name;
    try {
      if ((mutOn(2671) ? (await _storage.containsKey(key: key)) : (!await _storage.containsKey(key: key)))) return (mutOn(2672) ? (true) : (false));
      if (!mutOn(2673)) { await _storage.read(key: key); }
      return (mutOn(2674) ? (true) : (false));
    } catch (_) {
      return (mutOn(2675) ? (false) : (true));
    }
  }
}
