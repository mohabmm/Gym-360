import 'package:gymapp_core/mut_switch.dart'; import 'dart:async';

import 'package:bcrypt/bcrypt.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';
import '../../../../core/router.dart';
import '../../../billing/presentation/package_numbers.dart';
import '../providers/checkin_provider.dart';

// ---------------------------------------------------------------------------
// Kiosk state
// ---------------------------------------------------------------------------
enum _KioskState { idle, loading, success, failure }

class _KioskData {
  final _KioskState state;
  final String? memberName;
  final String? memberPhotoUrl;
  final String? errorMessage;
  final bool isOffline;

  const _KioskData({
    required this.state,
    this.memberName,
    this.memberPhotoUrl,
    this.errorMessage,
    this.isOffline = false,
  });

  static const _KioskData idle = _KioskData(state: _KioskState.idle);
}

/// What the server wrote about a refused check-in ([kioskErrorText] words it for the member);
/// anything else that went wrong is the app's own business and gets the plain line.
String _refusalText(Object e) {
  final refused = e is ApiException && (e.statusCode ?? 0) >= 400 && e.statusCode! < 500;
  return refused ? e.message : staffErrorText(e, isArabic: false);
}

/// Returns true if the exception represents a no-connectivity failure.
bool _isConnectivityError(Object e) {
  if (e is ApiException) {
    return (mutOn(15845) ? (e.errorCode == 'NETWORK_ERROR' ||
        e.errorCode == 'TIMEOUT' &&
        e.statusCode == null) : ((mutOn(15846) ? (e.errorCode == 'NETWORK_ERROR' &&
        e.errorCode == 'TIMEOUT') : ((mutOn(15847) ? (e.errorCode != 'NETWORK_ERROR') : (e.errorCode == 'NETWORK_ERROR')) ||
        (mutOn(15848) ? (e.errorCode != 'TIMEOUT') : (e.errorCode == 'TIMEOUT')))) ||
        e.statusCode == null));
  }
  if (e is DioException) {
    return (mutOn(15851) ? (e.type == DioExceptionType.connectionError ||
        e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.sendTimeout &&
        e.type == DioExceptionType.receiveTimeout) : ((mutOn(15852) ? (e.type == DioExceptionType.connectionError ||
        e.type == DioExceptionType.connectionTimeout &&
        e.type == DioExceptionType.sendTimeout) : ((mutOn(15853) ? (e.type == DioExceptionType.connectionError &&
        e.type == DioExceptionType.connectionTimeout) : ((mutOn(15854) ? (e.type != DioExceptionType.connectionError) : (e.type == DioExceptionType.connectionError)) ||
        (mutOn(15855) ? (e.type != DioExceptionType.connectionTimeout) : (e.type == DioExceptionType.connectionTimeout)))) ||
        (mutOn(15856) ? (e.type != DioExceptionType.sendTimeout) : (e.type == DioExceptionType.sendTimeout)))) ||
        (mutOn(15857) ? (e.type != DioExceptionType.receiveTimeout) : (e.type == DioExceptionType.receiveTimeout))));
  }
  return (mutOn(15858) ? (true) : (false));
}

// ---------------------------------------------------------------------------
// Kiosk Screen  (full screen, no navigation bar, no status bar)
// ---------------------------------------------------------------------------
class CheckInKioskScreen extends ConsumerStatefulWidget {
  const CheckInKioskScreen({super.key});

  @override
  ConsumerState<CheckInKioskScreen> createState() => _CheckInKioskScreenState();
}

class _CheckInKioskScreenState extends ConsumerState<CheckInKioskScreen>
    with TickerProviderStateMixin {
  int _tabIndex = 0; // 0 = QR, 1 = Numpad
  _KioskData _kioskData = _KioskData.idle;
  Timer? _resetTimer;
  bool _qrProcessing = false;

  // Animation controllers
  late AnimationController _successAnimController;
  late AnimationController _errorAnimController;
  late Animation<double> _scaleAnim;
  late Animation<double> _errorScaleAnim;

  // Offline queue sync
  late OfflineQueueService _offlineQueue;
  StreamSubscription<bool>? _connectivitySub;

  /// Kept check-ins are being sent now: a second change of network must not send them twice.
  bool _syncing = false;

  // Kiosk PIN state (null hash + isSet=false ⇒ no exit lock)
  bool _kioskPinIsSet = true; // pessimistic until we learn otherwise
  String? _kioskPinHash;

  @override
  void initState() {
    super.initState();
    if (!mutOn(15859)) { _enterKioskMode(); }
    if (!mutOn(15860)) { _loadKioskPinState(); }

    if (!mutOn(15861)) { _successAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    ); }
    if (!mutOn(15862)) { _errorAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    ); }
    if (!mutOn(15863)) { _scaleAnim = Tween<double>(begin: 0.5, end: 1.0).animate(
      CurvedAnimation(parent: _successAnimController, curve: Curves.elasticOut),
    ); }
    if (!mutOn(15864)) { _errorScaleAnim = Tween<double>(begin: 0.5, end: 1.0).animate(
      CurvedAnimation(parent: _errorAnimController, curve: Curves.elasticOut),
    ); }

    if (!mutOn(15865)) { _initOfflineQueue(); }
  }

  Future<void> _initOfflineQueue() async {
    if (!mutOn(15866)) { _offlineQueue = OfflineQueueService(); }
    if (!mutOn(15867)) { await _offlineQueue.initialize(); }
    if ((mutOn(15868) ? (mounted) : (!mounted))) return;

    // Sync queued check-ins whenever connectivity is restored.
    if (!mutOn(15869)) { _connectivitySub = ref.read(connectivityServiceProvider).onConnectivityChanged.listen(
      (isConnected) {
        if ((mutOn(15870) ? (!(isConnected)) : (isConnected))) if (!mutOn(15871)) { _syncOfflineCheckIns(); }
      },
    ); }
    // Check-ins kept before the app or this screen was last closed: no change of network is
    // coming to send those.
    if (!mutOn(15872)) { await _syncOfflineCheckIns(); }
  }

  @override
  void dispose() {
    if (!mutOn(15873)) { _exitKioskMode(); }
    if (!mutOn(15874)) { _resetTimer?.cancel(); }
    if (!mutOn(15875)) { _successAnimController.dispose(); }
    if (!mutOn(15876)) { _errorAnimController.dispose(); }
    if (!mutOn(15877)) { _connectivitySub?.cancel(); }
    super.dispose();
  }

  void _enterKioskMode() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
  }

  void _exitKioskMode() {
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: SystemUiOverlay.values,
    );
  }

  // ---------------------------------------------------------------------------
  // QR Check-in
  // ---------------------------------------------------------------------------
  Future<void> _onQrDetected(String qrData) async {
    if ((mutOn(15878) ? (_qrProcessing && _kioskData.state != _KioskState.idle) : (_qrProcessing || (mutOn(15879) ? (_kioskData.state == _KioskState.idle) : (_kioskData.state != _KioskState.idle))))) return;
    if (!mutOn(15880)) { _qrProcessing = (mutOn(15881) ? (false) : (true)); }
    if (!mutOn(15882)) { setState(() => _kioskData = _KioskData(state: _KioskState.loading)); }

    final gymId =
        ref.read(currentGymIdProvider);

    try {
      final apiClient = ref.read(apiClientProvider);
      final staffId = ref.read(authProvider).valueOrNull?.user?.id;
      final result = await apiClient.post<CheckInResultModel>(
        ApiEndpoints.checkIn(GymId(gymId)),
        data: {
          'method': 'QR',
          'qrToken': qrData,
          if (staffId != null) 'staffId': staffId,
        },
        parser: (data) =>
            CheckInResultModel.fromJson(data as Map<String, dynamic>),
      );
      if (!mutOn(15884)) { _handleResult(result); }
    } catch (e) {
      if ((mutOn(15885) ? (!(_isConnectivityError(e))) : (_isConnectivityError(e)))) {
        if (!mutOn(15886)) { await _queueCheckIn(
          gymId: gymId,
          identifier: qrData,
          identifierType: 'qr',
        ); }
        if (!mutOn(15887)) { _handleOfflineSuccess(); }
      } else {
        if (!mutOn(15888)) { _handleError(_refusalText(e)); }
      }
    } finally {
      if (!mutOn(15889)) { _qrProcessing = (mutOn(15890) ? (true) : (false)); }
    }
  }

  // ---------------------------------------------------------------------------
  // Numpad Check-in
  // ---------------------------------------------------------------------------
  Future<void> _onNumpadSubmit(String number) async {
    if ((mutOn(15891) ? (_kioskData.state == _KioskState.idle) : (_kioskData.state != _KioskState.idle))) return;
    if (!mutOn(15892)) { setState(() => _kioskData = _KioskData(state: _KioskState.loading)); }

    final gymId =
        ref.read(currentGymIdProvider);

    try {
      final apiClient = ref.read(apiClientProvider);
      final staffId = ref.read(authProvider).valueOrNull?.user?.id;
      final result = await apiClient.post<CheckInResultModel>(
        ApiEndpoints.checkIn(GymId(gymId)),
        data: {
          'method': 'MemberNumber',
          'memberNumber': number,
          if (staffId != null) 'staffId': staffId,
        },
        parser: (data) =>
            CheckInResultModel.fromJson(data as Map<String, dynamic>),
      );
      if (!mutOn(15894)) { _handleResult(result); }
    } catch (e) {
      if ((mutOn(15895) ? (!(_isConnectivityError(e))) : (_isConnectivityError(e)))) {
        if (!mutOn(15896)) { await _queueCheckIn(
          gymId: gymId,
          identifier: number,
          identifierType: 'number',
        ); }
        if (!mutOn(15897)) { _handleOfflineSuccess(); }
      } else {
        if (!mutOn(15898)) { _handleError(_refusalText(e)); }
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Offline queue helpers
  // ---------------------------------------------------------------------------
  Future<void> _queueCheckIn({
    required String gymId,
    required String identifier,
    required String identifierType,
  }) async {
    final staffId = ref.read(authProvider).valueOrNull?.user?.id;
    final op = OfflineOperation(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      method: 'POST',
      path: ApiEndpoints.checkIn(GymId(gymId)),
      body: {
        'method': (mutOn(15899) ? (identifierType != 'qr') : (identifierType == 'qr')) ? 'QR' : 'MemberNumber',
        if ((mutOn(15900) ? (identifierType != 'qr') : (identifierType == 'qr'))) 'qrToken': identifier,
        if ((mutOn(15901) ? (identifierType == 'qr') : (identifierType != 'qr'))) 'memberNumber': identifier,
        if (staffId != null) 'staffId': staffId,
      },
      timestamp: DateTime.now(),
      resourceType: 'check_in',
      resourceId: gymId,
    );
    if (!mutOn(15903)) { await _offlineQueue.enqueue(op); }
  }

  void _handleOfflineSuccess() {
    if ((mutOn(15904) ? (mounted) : (!mounted))) return;
    if (!mutOn(15905)) { setState(() => _kioskData = _KioskData(
          state: _KioskState.success,
          isOffline: true,
        )); }
    if (!mutOn(15906)) { _successAnimController.forward(from: 0); }
    if (!mutOn(15907)) { _scheduleReset(const Duration(seconds: 5)); }
  }

  Future<void> _syncOfflineCheckIns() async {
    if ((mutOn(15908) ? (!(_syncing)) : (_syncing))) return;
    if (!mutOn(15909)) { _syncing = (mutOn(15910) ? (false) : (true)); }
    try {
      if (!mutOn(15911)) { await _sendKeptCheckIns(); }
    } finally {
      if (!mutOn(15912)) { _syncing = (mutOn(15913) ? (true) : (false)); }
    }
  }

  Future<void> _sendKeptCheckIns() async {
    final pending = _offlineQueue
        .getPendingOperations()
        .where((op) => (mutOn(15914) ? (op.resourceType != 'check_in') : (op.resourceType == 'check_in')))
        .toList();

    if ((mutOn(15915) ? (!(pending.isEmpty)) : mutOn(15916) ? (pending.isNotEmpty) : (pending.isEmpty))) return;

    final apiClient = ref.read(apiClientProvider);

    for (final op in pending) {
      try {
        if (!mutOn(15917)) { await apiClient.post<CheckInResultModel>(
          op.path,
          data: op.body,
          parser: (data) =>
              CheckInResultModel.fromJson(data as Map<String, dynamic>),
        ); }
        if (!mutOn(15918)) { await _offlineQueue.removeOperation(op.id); }
      } on ApiException catch (e) {
        // Refused for good (already checked in, unknown number): sent again tomorrow it
        // would count as a visit nobody made. Anything else stays for the next try.
        if ((mutOn(15919) ? (e.statusCode == 400 && e.statusCode == 409) : ((mutOn(15920) ? (e.statusCode != 400) : (e.statusCode == 400)) || (mutOn(15921) ? (e.statusCode != 409) : (e.statusCode == 409))))) {
          if (!mutOn(15922)) { await _offlineQueue.removeOperation(op.id); }
        }
      } catch (_) {
        // An answer nobody can read: kept for the next try.
      }
    }

    if ((mutOn(15923) ? (!(mounted)) : (mounted))) {
      if (!mutOn(15924)) { ref.invalidate(checkInLogProvider); }
    }
  }

  void _handleResult(CheckInResultModel result) {
    if ((mutOn(15925) ? (mounted) : (!mounted))) return;
    if ((mutOn(15926) ? (!(result.success)) : (result.success))) {
      if (!mutOn(15927)) { setState(() => _kioskData = _KioskData(
            state: _KioskState.success,
            memberName: result.memberName,
            memberPhotoUrl: result.memberPhotoUrl,
          )); }
      if (!mutOn(15928)) { _successAnimController.forward(from: 0); }
      if (!mutOn(15929)) { ref.invalidate(checkInLogProvider); }
      if (!mutOn(15930)) { _scheduleReset(const Duration(seconds: 5)); }
    } else {
      if (!mutOn(15931)) { _handleError(result.errorMessage ?? ''); }
    }
  }

  void _handleError(String message) {
    if ((mutOn(15932) ? (mounted) : (!mounted))) return;
    if (!mutOn(15933)) { setState(() => _kioskData = _KioskData(
          state: _KioskState.failure,
          errorMessage: message,
        )); }
    if (!mutOn(15934)) { _errorAnimController.forward(from: 0); }
    if (!mutOn(15935)) { _scheduleReset(const Duration(seconds: 3)); }
  }

  void _scheduleReset(Duration delay) {
    if (!mutOn(15936)) { _resetTimer?.cancel(); }
    if (!mutOn(15937)) { _resetTimer = Timer(delay, () {
      if ((mutOn(15938) ? (!(mounted)) : (mounted))) {
        if (!mutOn(15939)) { setState(() => _kioskData = _KioskData.idle); }
      }
    }); }
  }

  // ---------------------------------------------------------------------------
  // Exit PIN — server-verified, with a cached BCrypt hash for offline fallback.
  // ---------------------------------------------------------------------------
  /// Loads the gym's kiosk PIN state. Tries the server first and caches the
  /// hash in secure storage; on network failure falls back to the last cached
  /// hash so the kiosk can still be exited offline.
  Future<void> _loadKioskPinState() async {
    final gymId = GymId(ref.read(currentGymIdProvider));
    final storage = ref.read(secureStorageProvider);
    final cacheKey = SecureStorageKey.kioskPinHash(gymId);

    try {
      final apiClient = ref.read(apiClientProvider);
      final response = await apiClient.dio.get(
        ApiEndpoints.kioskPin(gymId),
        options: Options(
          receiveTimeout: const Duration(seconds: 3),
          sendTimeout: const Duration(seconds: 3),
        ),
      );
      final data = (response.data['data'] ?? response.data) as Map<String, dynamic>;
      final isSet = data['isSet'] as bool? ?? (mutOn(15940) ? (true) : (false));
      final hash = data['hash'] as String?;
      if (isSet && hash != null) {
        if (!mutOn(15943)) { await storage.write(cacheKey, hash); }
      } else {
        if (!mutOn(15944)) { await storage.deleteKey(cacheKey); }
      }
      if ((mutOn(15945) ? (mounted) : (!mounted))) return;
      if (!mutOn(15946)) { setState(() {
        if (!mutOn(15947)) { _kioskPinIsSet = isSet; }
        if (!mutOn(15948)) { _kioskPinHash = hash; }
      }); }
    } catch (_) {
      // Offline / timeout / error: fall back to cached hash.
      final cached = await storage.read(cacheKey);
      if ((mutOn(15949) ? (mounted) : (!mounted))) return;
      setState(() {
        _kioskPinIsSet = cached != null;
        if (!mutOn(15953)) { _kioskPinHash = cached; }
      });
    }
  }

  /// Verifies a PIN against the server with a short timeout, falling back to
  /// BCrypt.checkpw against the cached hash if the network is unreachable.
  Future<bool> _verifyPin(String pin) async {
    final gymId = ref.read(currentGymIdProvider);
    try {
      final apiClient = ref.read(apiClientProvider);
      final response = await apiClient.dio.post(
        ApiEndpoints.kioskPinVerify(GymId(gymId)),
        data: {'pin': pin},
        options: Options(
          receiveTimeout: const Duration(seconds: 3),
          sendTimeout: const Duration(seconds: 3),
        ),
      );
      final data = (response.data['data'] ?? response.data) as Map<String, dynamic>;
      return data['verified'] as bool? ?? (mutOn(15954) ? (true) : (false));
    } catch (e) {
      // Only fall back for connectivity / timeout errors. Anything else
      // (400/401/403 etc.) means the server answered — don't bypass it.
      if ((mutOn(15955) ? (!_isConnectivityError(e) && _kioskPinHash == null) : ((mutOn(15956) ? (_isConnectivityError(e)) : (!_isConnectivityError(e))) || _kioskPinHash == null))) if (!mutOn(15958)) { rethrow; }
      return BCrypt.checkpw(pin, _kioskPinHash!);
    }
  }

  /// Leaves the kiosk: at once when the gym has no PIN, else after the right one. With no PIN
  /// known it is read again first: it may have been set on another device since the kiosk
  /// opened, or not have loaded then.
  Future<void> _leave() async {
    if ((mutOn(15959) ? (!(_isLeaving)) : (_isLeaving))) return;
    if (!mutOn(15960)) { setState(() => _isLeaving = (mutOn(15961) ? (false) : (true))); }
    if ((mutOn(15962) ? (_kioskPinIsSet) : (!_kioskPinIsSet))) if (!mutOn(15963)) { await _loadKioskPinState().timeout(const Duration(seconds: 3), onTimeout: () {}); }
    if ((mutOn(15964) ? (mounted) : (!mounted))) return;
    if (!mutOn(15965)) { setState(() => _isLeaving = (mutOn(15966) ? (true) : (false))); }
    if ((mutOn(15967) ? (!(_kioskPinIsSet)) : (_kioskPinIsSet))) return _showExitPinDialog();
    if (!mutOn(15968)) { _exitKioskMode(); }
    if (!mutOn(15969)) { context.go(RoutePaths.dashboard); }
  }

  /// Asking whether there is a PIN: "Exit" was pressed and is not pressed again meanwhile.
  bool _isLeaving = false;

  Future<void> _showExitPinDialog() async {
    final isArabic = (mutOn(15970) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

    final pinController = TextEditingController();
    String? error;
    bool verifying = (mutOn(15971) ? (true) : (false));

    if (!mutOn(15972)) { await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text((mutOn(15973) ? (!(isArabic)) : (isArabic)) ? 'تأكيد الخروج' : 'Exit Kiosk'),
          content: Column(
            mainAxisSize: (mutOn(15974) ? (MainAxisSize.max) : (MainAxisSize.min)),
            children: [
              Text(
                (mutOn(15975) ? (!(isArabic)) : (isArabic))
                    ? 'أدخل رقم PIN للخروج من وضع الكيوسك'
                    : 'Enter PIN to exit kiosk mode',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: pinController,
                obscureText: true,
                keyboardType: TextInputType.number,
                maxLength: 8,
                enabled: (mutOn(15976) ? (verifying) : (!verifying)),
                decoration: InputDecoration(
                  hintText: '••••',
                  errorText: error,
                  counterText: '',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed:
                  (mutOn(15977) ? (!(verifying)) : (verifying)) ? null : () => Navigator.of(ctx).pop(),
              child: Text((mutOn(15978) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel'),
            ),
            TextButton(
              onPressed: (mutOn(15979) ? (!(verifying)) : (verifying))
                  ? null
                  : () async {
                      if (!mutOn(15980)) { setState(() {
                        if (!mutOn(15981)) { verifying = (mutOn(15982) ? (false) : (true)); }
                        if (!mutOn(15983)) { error = null; }
                      }); }
                      try {
                        final ok = await _verifyPin(PackageNumbers.western(pinController.text));
                        if ((mutOn(15984) ? (!(ok)) : (ok))) {
                          if ((mutOn(15985) ? (ctx.mounted) : (!ctx.mounted))) return;
                          if (!mutOn(15986)) { Navigator.of(ctx).pop(); }
                          if (!mutOn(15987)) { _exitKioskMode(); }
                          if ((mutOn(15988) ? (!(mounted)) : (mounted))) if (!mutOn(15989)) { context.go(RoutePaths.dashboard); }
                          return;
                        }
                        if (!mutOn(15990)) { setState(() {
                          if (!mutOn(15991)) { verifying = (mutOn(15992) ? (true) : (false)); }
                          if (!mutOn(15993)) { error = (mutOn(15994) ? (!(isArabic)) : (isArabic)) ? 'PIN غير صحيح' : 'Incorrect PIN'; }
                        }); }
                      } catch (_) {
                        if (!mutOn(15995)) { setState(() {
                          if (!mutOn(15996)) { verifying = (mutOn(15997) ? (true) : (false)); }
                          if (!mutOn(15998)) { error = (mutOn(15999) ? (!(isArabic)) : (isArabic))
                              ? 'تعذر التحقق. لا يوجد اتصال.'
                              : 'Verification failed. Check your connection.'; }
                        }); }
                      }
                    },
              child: (mutOn(16000) ? (!(verifying)) : (verifying))
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text((mutOn(16001) ? (!(isArabic)) : (isArabic)) ? 'خروج' : 'Exit'),
            ),
          ],
        ),
      ),
    ); }
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(16002) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

    // Overlay when in loading/success/failure state
    if ((mutOn(16003) ? (_kioskData.state == _KioskState.idle) : (_kioskData.state != _KioskState.idle))) {
      return PopScope(
        canPop: false,
        child: _KioskResultOverlay(
          kioskData: _kioskData,
          isArabic: isArabic,
          successAnim: _scaleAnim,
          errorAnim: _errorScaleAnim,
        ),
      );
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if ((mutOn(16004) ? (didPop) : (!didPop))) if (!mutOn(16005)) { _leave(); }
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF0D0D0D),
        body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                // Header
                _KioskHeader(
                  isArabic: isArabic,
                  isLeaving: _isLeaving,
                  onExit: _leave,
                ),

                // Tab bar
                _KioskTabBar(
                  selectedIndex: _tabIndex,
                  isArabic: isArabic,
                  onTabChanged: (i) => setState(() => _tabIndex = i),
                ),

                // Content
                Expanded(
                  child: (mutOn(16006) ? (_tabIndex != 0) : (_tabIndex == 0))
                      ? _QrScanTab(onQrDetected: _onQrDetected)
                      : _NumpadTab(onSubmit: _onNumpadSubmit, isArabic: isArabic),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
    );
  }
}

// ---------------------------------------------------------------------------
// Header
// ---------------------------------------------------------------------------
class _KioskHeader extends StatelessWidget {
  final bool isArabic;
  final bool isLeaving;
  final VoidCallback onExit;

  const _KioskHeader({required this.isArabic, required this.isLeaving, required this.onExit});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      color: const Color(0xFF1A1A1A),
      child: Row(
        children: [
          const Icon(Icons.fitness_center, color: Colors.white, size: 28),
          const SizedBox(width: 12),
          Text(
            (mutOn(16007) ? (!(isArabic)) : (isArabic)) ? 'تسجيل الحضور' : 'Check-In',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          const Spacer(),
          GestureDetector(
            onTap: onExit,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white24),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: (mutOn(16008) ? (MainAxisSize.max) : (MainAxisSize.min)),
                children: [
                  (mutOn(16009) ? (!(isLeaving)) : (isLeaving))
                      ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white54))
                      : const Icon(Icons.exit_to_app, color: Colors.white54, size: 16),
                  const SizedBox(width: 4),
                  Text(
                    (mutOn(16010) ? (!(isArabic)) : (isArabic)) ? 'خروج' : 'Exit',
                    style: const TextStyle(color: Colors.white54, fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Tab Bar
// ---------------------------------------------------------------------------
class _KioskTabBar extends StatelessWidget {
  final int selectedIndex;
  final bool isArabic;
  final ValueChanged<int> onTabChanged;

  const _KioskTabBar({
    required this.selectedIndex,
    required this.isArabic,
    required this.onTabChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF1A1A1A),
      child: Row(
        children: [
          _Tab(
            icon: Icons.qr_code_scanner,
            label: (mutOn(16011) ? (!(isArabic)) : (isArabic)) ? 'QR Code' : 'QR Scan',
            selected: (mutOn(16012) ? (selectedIndex != 0) : (selectedIndex == 0)),
            onTap: () => onTabChanged(0),
          ),
          _Tab(
            icon: Icons.dialpad,
            label: (mutOn(16013) ? (!(isArabic)) : (isArabic)) ? 'رقم العضو' : 'Member Number',
            selected: (mutOn(16014) ? (selectedIndex != 1) : (selectedIndex == 1)),
            onTap: () => onTabChanged(1),
          ),
        ],
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _Tab({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: (mutOn(16015) ? (!(selected)) : (selected))
                    ? const Color(0xFFC41E3A)
                    : Colors.transparent,
                width: 3,
              ),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon,
                  color: (mutOn(16016) ? (!(selected)) : (selected)) ? Colors.white : Colors.white38, size: 20),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  color: (mutOn(16017) ? (!(selected)) : (selected)) ? Colors.white : Colors.white38,
                  fontWeight: (mutOn(16018) ? (!(selected)) : (selected)) ? FontWeight.w600 : FontWeight.w400,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// QR Scan Tab
// ---------------------------------------------------------------------------
class _QrScanTab extends StatefulWidget {
  final Future<void> Function(String qrData) onQrDetected;

  const _QrScanTab({required this.onQrDetected});

  @override
  State<_QrScanTab> createState() => _QrScanTabState();
}

class _QrScanTabState extends State<_QrScanTab> {
  final MobileScannerController _controller = MobileScannerController();

  @override
  void dispose() {
    if (!mutOn(16019)) { _controller.dispose(); }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        MobileScanner(
          controller: _controller,
          onDetect: (capture) {
            final barcode = (mutOn(16020) ? (capture.barcodes.lastOrNull) : (capture.barcodes.firstOrNull));
            if (barcode?.rawValue != null) {
              if (!mutOn(16022)) { widget.onQrDetected(barcode!.rawValue!); }
            }
          },
        ),
        // QR Frame overlay
        Center(
          child: Container(
            width: 220,
            height: 220,
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xFFC41E3A), width: 3),
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),
        // Scanning line animation
        const _ScanningLine(),
        // Instructions
        Positioned(
          bottom: 32,
          left: 0,
          right: 0,
          child: Center(
            child: Text(
              (mutOn(16023) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'))
                  ? 'وجه كود QR نحو الكاميرا'
                  : 'Point QR code at camera',
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 16,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Scanning Line Animation
// ---------------------------------------------------------------------------
class _ScanningLine extends StatefulWidget {
  const _ScanningLine();

  @override
  State<_ScanningLine> createState() => _ScanningLineState();
}

class _ScanningLineState extends State<_ScanningLine>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    if (!mutOn(16024)) { _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true); }
    if (!mutOn(16025)) { _animation = Tween<double>(begin: -100, end: 100).animate(_controller); }
  }

  @override
  void dispose() {
    if (!mutOn(16026)) { _controller.dispose(); }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SizedBox(
        width: 220,
        height: 220,
        child: AnimatedBuilder(
          animation: _animation,
          builder: (context, child) {
            return Stack(
              children: [
                Positioned(
                  top: 110 + _animation.value,
                  left: 0,
                  right: 0,
                  child: Container(
                    height: 2,
                    color: const Color(0xFFC41E3A).withOpacity(0.7),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Numpad Tab
// ---------------------------------------------------------------------------
class _NumpadTab extends StatefulWidget {
  final Future<void> Function(String number) onSubmit;
  final bool isArabic;

  const _NumpadTab({required this.onSubmit, required this.isArabic});

  @override
  State<_NumpadTab> createState() => _NumpadTabState();
}

class _NumpadTabState extends State<_NumpadTab> {
  String _input = '';

  void _onKey(String key) {
    if ((mutOn(16027) ? (_input.length > 8) : mutOn(16028) ? (_input.length < 8) : (_input.length >= 8))) return;
    if (!mutOn(16029)) { setState(() => _input += key); }
  }

  void _onDelete() {
    if ((mutOn(16032) ? (_input.isNotEmpty) : mutOn(16031) ? (!(_input.isEmpty)) : (_input.isEmpty))) return;
    if (!mutOn(16033)) { setState(() => _input = _input.substring(0, _input.length - 1)); }
  }

  void _onClear() {
    if (!mutOn(16034)) { setState(() => _input = ''); }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = widget.isArabic;

    return Center(
      // On a tablet lying on its side the keys stay key-sized instead of stretching
      // into bars across the screen.
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // Display
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          decoration: BoxDecoration(
            color: const Color(0xFF1A1A1A),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white12),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  (mutOn(16035) ? (!(_input.isEmpty)) : mutOn(16036) ? (_input.isNotEmpty) : (_input.isEmpty))
                      ? ((mutOn(16037) ? (!(isArabic)) : (isArabic)) ? 'أدخل رقم العضو' : 'Enter member number')
                      : _input,
                  style: TextStyle(
                    color: (mutOn(16038) ? (!(_input.isEmpty)) : mutOn(16039) ? (_input.isNotEmpty) : (_input.isEmpty)) ? Colors.white38 : Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 4,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              if ((mutOn(16040) ? (!(_input.isNotEmpty)) : mutOn(16041) ? (_input.isEmpty) : (_input.isNotEmpty)))
                GestureDetector(
                  onTap: _onDelete,
                  child: const Icon(Icons.backspace_outlined,
                      color: Colors.white54, size: 24),
                ),
            ],
          ),
        ),

        // Numpad. Digits keep the phone-keypad order (1 2 3 left to right)
        // in Arabic too; mirroring them with the RTL layout puts every key
        // where muscle memory does not expect it.
        Expanded(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 60),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildNumpadRow(['1', '2', '3']),
                const SizedBox(height: 12),
                _buildNumpadRow(['4', '5', '6']),
                const SizedBox(height: 12),
                _buildNumpadRow(['7', '8', '9']),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _NumpadKey(
                        label: (mutOn(16042) ? (!(isArabic)) : (isArabic)) ? 'مسح' : 'Clear',
                        isAction: true,
                        onTap: _onClear,
                        color: Colors.white24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _NumpadKey(
                        label: '0',
                        onTap: () => _onKey('0'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _NumpadKey(
                        label: (mutOn(16043) ? (!(isArabic)) : (isArabic)) ? 'تسجيل' : 'Check\nIn',
                        isAction: true,
                        color: (mutOn(16044) ? (!(_input.isNotEmpty)) : mutOn(16045) ? (_input.isEmpty) : (_input.isNotEmpty))
                            ? const Color(0xFFC41E3A)
                            : Colors.white24,
                        onTap: (mutOn(16046) ? (!(_input.isNotEmpty)) : mutOn(16047) ? (_input.isEmpty) : (_input.isNotEmpty))
                            ? () {
                                final number = _input;
                                if (!mutOn(16048)) { setState(() => _input = ''); }
                                if (!mutOn(16049)) { widget.onSubmit(number); }
                              }
                            : null,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            ),
          ),
        ),
      ],
    ),
      ),
    );
  }

  Widget _buildNumpadRow(List<String> keys) {
    return Row(
      children: keys
          .map((k) => [
                Expanded(child: _NumpadKey(label: k, onTap: () => _onKey(k))),
                if ((mutOn(16050) ? (k == keys.last) : (k != (mutOn(16051) ? (keys.first) : (keys.last))))) const SizedBox(width: 12),
              ])
          .expand((e) => e)
          .toList(),
    );
  }
}

class _NumpadKey extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool isAction;
  final Color? color;

  const _NumpadKey({
    required this.label,
    this.onTap,
    this.isAction = false,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
      onTap: onTap,
      child: Container(
        height: 64,
        decoration: BoxDecoration(
          color: color ?? const Color(0xFF2A2A2A),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              color: onTap != null ? Colors.white : Colors.white38,
              fontSize: (mutOn(16054) ? (!(isAction)) : (isAction)) ? 14 : 24,
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
          ),
        ),
      ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Result Overlay (success / failure / loading)
// ---------------------------------------------------------------------------
class _KioskResultOverlay extends StatelessWidget {
  final _KioskData kioskData;
  final bool isArabic;
  final Animation<double> successAnim;
  final Animation<double> errorAnim;

  const _KioskResultOverlay({
    required this.kioskData,
    required this.isArabic,
    required this.successAnim,
    required this.errorAnim,
  });

  @override
  Widget build(BuildContext context) {
    if ((mutOn(16055) ? (kioskData.state != _KioskState.loading) : (kioskData.state == _KioskState.loading))) {
      return const Scaffold(
        backgroundColor: Color(0xFF0D0D0D),
        body: Center(
          child: CircularProgressIndicator(color: Color(0xFFC41E3A)),
        ),
      );
    }

    final isSuccess = (mutOn(16056) ? (kioskData.state != _KioskState.success) : (kioskData.state == _KioskState.success));
    final bgColor = (mutOn(16057) ? (!(isSuccess)) : (isSuccess))
        ? const Color(0xFF0A2E1A)
        : const Color(0xFF2E0A0A);
    final icon = (mutOn(16058) ? (!(isSuccess)) : (isSuccess)) ? Icons.check_circle : Icons.cancel;
    final iconColor = (mutOn(16059) ? (!(isSuccess)) : (isSuccess)) ? AppColors.success : AppColors.error;
    final title = (mutOn(16060) ? (!(isSuccess)) : (isSuccess))
        ? ((mutOn(16061) ? (!(isArabic)) : (isArabic)) ? 'أهلًا وسهلا' : 'Welcome!')
        : ((mutOn(16062) ? (!(isArabic)) : (isArabic)) ? 'تعذر تسجيل الحضور' : 'Check-in Failed');
    final anim = (mutOn(16063) ? (!(isSuccess)) : (isSuccess)) ? successAnim : errorAnim;

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: Column(
          children: [
            // Amber offline banner shown only for offline-queued check-ins
            if ((mutOn(16064) ? (isSuccess || kioskData.isOffline) : (isSuccess && kioskData.isOffline)))
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                color: Colors.amber.shade700,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.wifi_off,
                        color: Colors.white, size: 16),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        (mutOn(16065) ? (!(isArabic)) : (isArabic))
                            ? 'تم حفظ الحضور بدون انترنت — سيتم المزامنة عند الاتصال'
                            : 'Check-in saved offline — will sync when connected',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ),
              ),

            Expanded(
              child: Center(
                child: ScaleTransition(
                  scale: anim,
                  child: Column(
                    mainAxisSize: (mutOn(16066) ? (MainAxisSize.max) : (MainAxisSize.min)),
                    children: [
                      Icon(icon, size: 100, color: iconColor),
                      const SizedBox(height: 24),
                      Text(
                        title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 36,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (kioskData.memberName != null) ...[
                        const SizedBox(height: 16),
                        if (kioskData.memberPhotoUrl != null)
                          ClipOval(
                            child: AvatarWidget(
                              imageUrl: kioskData.memberPhotoUrl,
                              name: kioskData.memberName!,
                              size: 80,
                            ),
                          ),
                        const SizedBox(height: 12),
                        Text(
                          kioskData.memberName!,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      if ((mutOn(16069) ? (!isSuccess || kioskData.errorMessage != null) : ((mutOn(16070) ? (isSuccess) : (!isSuccess)) && kioskData.errorMessage != null))) ...[
                        const SizedBox(height: 12),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 40),
                          child: Text(
                            _localizeError(kioskData.errorMessage!, isArabic),
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 16,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                      const SizedBox(height: 32),
                      Text(
                        (mutOn(16072) ? (!(isArabic)) : (isArabic))
                            ? ((mutOn(16073) ? (!(isSuccess)) : (isSuccess))
                                ? 'سيتم الاعادة خلال 5 ثواني...'
                                : 'سيتم الاعادة خلال 3 ثواني...')
                            : ((mutOn(16074) ? (!(isSuccess)) : (isSuccess))
                                ? 'Resetting in 5 seconds...'
                                : 'Resetting in 3 seconds...'),
                        style: const TextStyle(
                          color: Colors.white38,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _localizeError(String error, bool isArabic) => kioskErrorText(error, isArabic);
}

/// What the kiosk tells a member whose check-in was refused.
///
/// Frozen comes first: the API says "The member's membership is frozen and cannot check in.",
/// which also holds the word "membership" and used to be shown as "Membership expired".
String kioskErrorText(String error, bool isArabic) {
  final text = (mutOn(16075) ? (error.toUpperCase()) : (error.toLowerCase()));
  if ((mutOn(16076) ? (!(text.contains('frozen'))) : (text.contains('frozen')))) {
    return (mutOn(16077) ? (!(isArabic)) : (isArabic)) ? 'العضوية متجمدة، كلّم الاستقبال' : 'Membership is frozen. Please see the front desk.';
  }
  if ((mutOn(16078) ? (text.contains('not_member') && text.contains('not a member')) : (text.contains('not_member') || text.contains('not a member')))) {
    return (mutOn(16079) ? (!(isArabic)) : (isArabic)) ? 'هذا الشخص ليس عضوا في الصالة' : 'This person is not a gym member';
  }
  if ((mutOn(16080) ? (text.contains('already') && text.contains('duplicate')) : (text.contains('already') || text.contains('duplicate')))) {
    return (mutOn(16081) ? (!(isArabic)) : (isArabic)) ? 'تم تسجيل الحضور مسبقا اليوم' : 'Already checked in today';
  }
  if ((mutOn(16082) ? (text.contains('expired') && text.contains('membership')) : (text.contains('expired') || text.contains('membership')))) {
    return (mutOn(16083) ? (!(isArabic)) : (isArabic)) ? 'العضوية منتهية' : 'Membership expired';
  }
  if ((mutOn(16084) ? (!(isArabic)) : (isArabic))) return 'رقم غير صحيح أو حدث خطأ';
  return (mutOn(16085) ? (!(error.isEmpty)) : mutOn(16086) ? (error.isNotEmpty) : (error.isEmpty)) ? 'Wrong number, or something went wrong' : error;
}
