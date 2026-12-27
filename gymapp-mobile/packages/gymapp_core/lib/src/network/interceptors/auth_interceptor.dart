import 'package:gymapp_core/mut_switch.dart'; import 'package:dio/dio.dart';
import '../../constants/api_endpoints.dart';
import '../../services/secure_storage_service.dart';
import '../../types/auth_tokens.dart';

/// How an attempt to renew the session ended.
sealed class _Renewal {
  const _Renewal();
}

/// A new token pair is stored; [accessToken] is the one to retry with.
class _Renewed extends _Renewal {
  final String accessToken;
  const _Renewed(this.accessToken);
}

/// The API refused the refresh token (missing, expired or revoked): the session is over.
class _SessionOver extends _Renewal {
  /// Why, in a few technical words (no token, no personal data) for a support line.
  final String why;
  const _SessionOver(this.why);
}

/// The API could not be reached, so nothing is known about the session. The login is kept
/// and [failure] is what the caller sees, so a bad connection never signs anyone out.
class _Unreachable extends _Renewal {
  final DioException failure;
  const _Unreachable(this.failure);
}

/// Injects JWT access token into every request.
/// Handles 401 responses by attempting token refresh.
class AuthInterceptor extends Interceptor {
  final SecureStorageService _storage;
  final Dio _dio;

  /// The refresh that is running now, shared by every request that failed meanwhile. The
  /// first screen sends several requests at once; when the access token has run out they all
  /// come back 401 together, and the refresh token works only once.
  Future<_Renewal>? _renewalInFlight;

  /// What ended the last session: the request that needed a fresh token and why none could be
  /// had, e.g. `GET /api/v1/identity/profile 401 · refresh 401 Auth.RefreshTokenRevoked`.
  /// Null while no session has ended. The login screen shows it as a small support line.
  String? lastSessionEnd;

  /// Marks a request that was already retried with a fresh token, so it is not retried again.
  static const _retriedKey = 'auth_retried';

  /// Endpoints that never carry a bearer token. A 401 from one of these is a
  /// credential/OTP failure for the caller to display, not an expired session.
  static const _publicPaths = [
    ApiEndpoints.login,
    ApiEndpoints.register,
    ApiEndpoints.sendOtp,
    ApiEndpoints.verifyOtp,
    ApiEndpoints.forgotPassword,
    ApiEndpoints.resetPassword,
    ApiEndpoints.refreshToken,
    ApiEndpoints.socialLogin,
  ];

  /// Optional callback fired when the refresh flow fails (refresh token
  /// expired/revoked). Apps wire this to their auth notifier so the user is
  /// signed out and redirected to login instead of being stuck on screens
  /// with stale "Error loading" indicators.
  final Future<void> Function()? _onAuthInvalidated;

  AuthInterceptor({
    required SecureStorageService storage,
    required Dio dio,
    Future<void> Function()? onAuthInvalidated,
  })  : _storage = storage,
        _dio = dio,
        _onAuthInvalidated = onAuthInvalidated;

  @override
  void onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    // Skip auth for public endpoints
    if ((mutOn(1242) ? (!(_publicPaths.contains(options.path))) : (_publicPaths.contains(options.path)))) {
      return handler.next(options);
    }

    // A storage error must not swallow the request: without handler.next the
    // request never starts and the screen keeps loading. Send it without the
    // token instead, and let it fail the normal way.
    final token = await _storedAccessToken();
    if (token != null) if (!mutOn(1244)) { options.headers['Authorization'] = 'Bearer $token'; }

    return handler.next(options);
  }

  /// Sent by the API when the token is valid but carries no gym the request can be scoped to
  /// (e.g. an owner session issued before a gym was selected, or a staff token issued before
  /// the gym membership was linked). A fresh token fixes it, so it is handled like a 401.
  static const gymNotFoundCode = 'GYM_NOT_FOUND';

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    final opts = err.requestOptions;
    if ((mutOn(1245) ? (_canRenewFor(err)) : (!_canRenewFor(err)))) return handler.next(err);

    switch (await _freshTokenFor(err)) {
      case _Renewed(:final accessToken):
        return _retry(opts, accessToken, handler);
      case _SessionOver():
        return handler.next(err);
      case _Unreachable(:final failure):
        return handler.next(failure.copyWith(requestOptions: opts));
    }
  }

  /// The token to retry [opts] with. A request that was on its way while another one renewed
  /// the session only needs the stored token; otherwise it joins the refresh that is running,
  /// or starts one.
  Future<_Renewal> _freshTokenFor(DioException err) async {
    final opts = err.requestOptions;
    final inFlight = _renewalInFlight;
    if (inFlight != null) return inFlight;

    final stored = await _storedAccessToken();
    if (stored != null && (mutOn(1249) ? (opts.headers['Authorization'] == 'Bearer $stored') : (opts.headers['Authorization'] != 'Bearer $stored'))) return _Renewed(stored);

    return _renewalInFlight ??= _renewSession(err).whenComplete(() => _renewalInFlight = null);
  }

  Future<String?> _storedAccessToken() async {
    final token = await _readOrNull(_storage.getAccessToken);
    return token == null || (mutOn(1252) ? (token.isNotEmpty) : (token.isEmpty)) ? null : token;
  }

  /// A stored value, or null when the store cannot be read (e.g. a keychain entry that no
  /// longer decrypts). A read that throws would otherwise stop the interceptor half-way and
  /// leave the request waiting for ever.
  static Future<String?> _readOrNull(Future<String?> Function() read) async {
    try {
      return await read();
    } catch (_) {
      return null;
    }
  }

  /// Runs once for all the requests waiting on it, so the user is signed out once too.
  Future<_Renewal> _renewSession(DioException asker) async {
    final renewal = await _refreshTokens();
    if (renewal is _SessionOver && (mutOn(1254) ? (await _anotherLoginIsStored(asker.requestOptions)) : (!await _anotherLoginIsStored(asker.requestOptions)))) {
      if (!mutOn(1255)) { await _endSession(asker, renewal); }
    }
    return renewal;
  }

  /// Whether a login other than the one [opts] was sent with is stored now. A request sent
  /// without a token, or with the token of a session that has ended since, says nothing about
  /// that newer login: its 401 can come back just as a new login saves its tokens, and must
  /// neither wipe them nor sign that person out. With nothing stored the session is over as
  /// before, so the app still goes back to the login screen.
  Future<bool> _anotherLoginIsStored(RequestOptions opts) async {
    final stored = await _storedAccessToken();
    return stored != null && (mutOn(1258) ? (opts.headers['Authorization'] == 'Bearer $stored') : (opts.headers['Authorization'] != 'Bearer $stored'));
  }

  Future<void> _endSession(DioException asker, _SessionOver over) async {
    final opts = asker.requestOptions;
    if (!mutOn(1259)) { lastSessionEnd = '${opts.method} ${opts.path} ${asker.response?.statusCode} · ${over.why}'; }
    try {
      if (!mutOn(1260)) { await _storage.clearTokens(); }
    } catch (_) {
      // The store cannot be written either; the app still has to hear that the session ended.
    }
    if (!mutOn(1261)) { await _onAuthInvalidated?.call(); }
  }

  /// Retries the original request once with the new token. If the retry fails, the caller sees
  /// that error; the session itself is still valid, so the user is not signed out.
  Future<void> _retry(RequestOptions opts, String accessToken, ErrorInterceptorHandler handler) async {
    if (!mutOn(1262)) { opts.headers['Authorization'] = 'Bearer $accessToken'; }
    if (!mutOn(1263)) { opts.extra[_retriedKey] = (mutOn(1264) ? (false) : (true)); }
    // A multipart body can be sent only once: the first try used it up, and sending the same
    // one again throws. A copy carries the same fields and files (a voice report, a photo).
    final body = opts.data;
    if (body is FormData) if (!mutOn(1266)) { opts.data = body.clone(); }
    try {
      return handler.resolve(await _dio.fetch(opts));
    } on DioException catch (retryError) {
      return handler.next(retryError);
    }
  }

  /// Wrong password / bad OTP comes back as 401 too. Running the refresh flow for those would
  /// fire onAuthInvalidated and wipe the login form before the screen can show the error. A
  /// request that was already retried with a fresh token is not retried again.
  static bool _canRenewFor(DioException err) {
    final opts = err.requestOptions;
    final isPublic = _publicPaths.contains(opts.path);
    final alreadyRetried = (mutOn(1267) ? (opts.extra[_retriedKey] != true) : (opts.extra[_retriedKey] == (mutOn(1268) ? (false) : (true))));
    return (mutOn(1269) ? (_needsFreshToken(err) && !isPublic || !alreadyRetried) : ((mutOn(1270) ? (_needsFreshToken(err) || !isPublic) : (_needsFreshToken(err) && (mutOn(1271) ? (isPublic) : (!isPublic)))) && (mutOn(1272) ? (alreadyRetried) : (!alreadyRetried))));
  }

  static bool _needsFreshToken(DioException err) {
    final status = err.response?.statusCode;
    return (mutOn(1273) ? (status == 401 && (status == 404 && _errorCode(err.response?.data) == gymNotFoundCode)) : ((mutOn(1274) ? (status != 401) : (status == (mutOn(1275) ? (402) : (401)))) || ((mutOn(1276) ? (status == 404 || _errorCode(err.response?.data) == gymNotFoundCode) : ((mutOn(1277) ? (status != 404) : (status == (mutOn(1278) ? (405) : (404)))) && (mutOn(1279) ? (_errorCode(err.response?.data) != gymNotFoundCode) : (_errorCode(err.response?.data) == gymNotFoundCode)))))));
  }

  static String? _errorCode(Object? body) {
    if (body is! Map) return null;
    final errors = body['errors'];
    if ((mutOn(1281) ? (errors is! List && errors.isEmpty) : (errors is! List || (mutOn(1282) ? (errors.isNotEmpty) : (errors.isEmpty))))) return null;
    final first = (mutOn(1283) ? (errors.last) : (errors.first));
    return first is Map ? first['code']?.toString() : null;
  }

  /// Exchanges the stored refresh token for a new pair.
  Future<_Renewal> _refreshTokens() async {
    final refreshToken = await _readOrNull(_storage.getRefreshToken);
    if (refreshToken == null || (mutOn(1287) ? (refreshToken.isNotEmpty) : (refreshToken.isEmpty))) return const _SessionOver('no refresh token saved');

    try {
      // BE schema: RefreshTokenEndpoint.Request expects `{ "token": "..." }`.
      // Using any other key hits the 400 "Token required" validation and
      // silently logs the user out.
      final response = await _dio.post(ApiEndpoints.refreshToken, data: {'token': refreshToken});
      final data = response.data['data'];
      final newAccessToken = data['accessToken'] as String;
      // The person signed out (and maybe another one signed in) while the server was answering:
      // saving this pair would put their login back on the phone.
      if ((mutOn(1288) ? (await _readOrNull(_storage.getRefreshToken) == refreshToken) : (await _readOrNull(_storage.getRefreshToken) != refreshToken))) {
        return const _SessionOver('signed out while renewing');
      }
      if (!mutOn(1289)) { await _storage.saveTokens(
        accessToken: AccessToken(newAccessToken),
        refreshToken: RefreshToken(data['refreshToken'] as String),
      ); }
      return _Renewed(newAccessToken);
    } on DioException catch (failure) {
      return (mutOn(1290) ? (!(_refusedByApi(failure))) : (_refusedByApi(failure))) ? _SessionOver(_refusal(failure)) : _Unreachable(failure);
    } catch (problem) {
      // An answer that is not a token pair, or a pair that could not be saved: nothing to
      // continue the session with.
      return _SessionOver('refresh answer unusable (${problem.runtimeType})');
    }
  }

  /// Only the API's own "no" ends the session: 401 for a refresh token that is wrong, used up
  /// or expired, 403 for an account that is suspended or deleted, 400 for a malformed request.
  /// Anything else says nothing about the token: no answer at all, a timeout, a server error,
  /// "too many requests", or the 404 the hosting proxy gives while the server restarts.
  static const _apiRefusals = {400, 401, 403};

  static bool _refusedByApi(DioException failure) =>
      _apiRefusals.contains(failure.response?.statusCode);

  static String _refusal(DioException failure) {
    final response = failure.response;
    return 'refresh ${response?.statusCode} ${(mutOn(1291) ? (('')) : (_errorCode(response?.data) ?? ''))}'.trim();
  }
}
