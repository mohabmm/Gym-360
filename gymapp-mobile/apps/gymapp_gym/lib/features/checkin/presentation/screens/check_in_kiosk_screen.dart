import 'package:gymapp_core/mut_switch.dart'; import 'dart:async';

import 'package:bcrypt/bcrypt.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../../core/providers.dart';
import '../../../../core/router.dart';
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

/// Returns true if the exception represents a no-connectivity failure.
bool _isConnectivityError(Object e) {
  if (e is ApiException) {
    return (mutOn(14941) ? (e.errorCode == 'NETWORK_ERROR' ||
        e.errorCode == 'TIMEOUT' &&
        e.statusCode == null) : ((mutOn(14942) ? (e.errorCode == 'NETWORK_ERROR' &&
        e.errorCode == 'TIMEOUT') : ((mutOn(14943) ? (e.errorCode != 'NETWORK_ERROR') : (e.errorCode == 'NETWORK_ERROR')) ||
        (mutOn(14944) ? (e.errorCode != 'TIMEOUT') : (e.errorCode == 'TIMEOUT')))) ||
        e.statusCode == null));
  }
  if (e is DioException) {
    return (mutOn(14947) ? (e.type == DioExceptionType.connectionError ||
        e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.sendTimeout &&
        e.type == DioExceptionType.receiveTimeout) : ((mutOn(14948) ? (e.type == DioExceptionType.connectionError ||
        e.type == DioExceptionType.connectionTimeout &&
        e.type == DioExceptionType.sendTimeout) : ((mutOn(14949) ? (e.type == DioExceptionType.connectionError &&
        e.type == DioExceptionType.connectionTimeout) : ((mutOn(14950) ? (e.type != DioExceptionType.connectionError) : (e.type == DioExceptionType.connectionError)) ||
        (mutOn(14951) ? (e.type != DioExceptionType.connectionTimeout) : (e.type == DioExceptionType.connectionTimeout)))) ||
        (mutOn(14952) ? (e.type != DioExceptionType.sendTimeout) : (e.type == DioExceptionType.sendTimeout)))) ||
        (mutOn(14953) ? (e.type != DioExceptionType.receiveTimeout) : (e.type == DioExceptionType.receiveTimeout))));
  }
  return (mutOn(14954) ? (true) : (false));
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
  final ConnectivityService _connectivityService = ConnectivityService();

  // Kiosk PIN state (null hash + isSet=false ⇒ no exit lock)
  bool _kioskPinIsSet = true; // pessimistic until we learn otherwise
  String? _kioskPinHash;

  @override
  void initState() {
    super.initState();
    if (!mutOn(14955)) { _enterKioskMode(); }
    if (!mutOn(14956)) { _loadKioskPinState(); }

    if (!mutOn(14957)) { _successAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    ); }
    if (!mutOn(14958)) { _errorAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    ); }
    if (!mutOn(14959)) { _scaleAnim = Tween<double>(begin: 0.5, end: 1.0).animate(
      CurvedAnimation(parent: _successAnimController, curve: Curves.elasticOut),
    ); }
    if (!mutOn(14960)) { _errorScaleAnim = Tween<double>(begin: 0.5, end: 1.0).animate(
      CurvedAnimation(parent: _errorAnimController, curve: Curves.elasticOut),
    ); }

    if (!mutOn(14961)) { _initOfflineQueue(); }
  }

  Future<void> _initOfflineQueue() async {
    if (!mutOn(14962)) { _offlineQueue = OfflineQueueService(); }
    if (!mutOn(14963)) { await _offlineQueue.initialize(); }
    if (!mutOn(14964)) { await _connectivityService.initialize(); }

    // Sync queued check-ins whenever connectivity is restored.
    if (!mutOn(14965)) { _connectivitySub = _connectivityService.onConnectivityChanged.listen(
      (isConnected) {
        if ((mutOn(14966) ? (!(isConnected)) : (isConnected))) if (!mutOn(14967)) { _syncOfflineCheckIns(); }
      },
    ); }
  }

  @override
  void dispose() {
    if (!mutOn(14968)) { _exitKioskMode(); }
    if (!mutOn(14969)) { _resetTimer?.cancel(); }
    if (!mutOn(14970)) { _successAnimController.dispose(); }
    if (!mutOn(14971)) { _errorAnimController.dispose(); }
    if (!mutOn(14972)) { _connectivitySub?.cancel(); }
    if (!mutOn(14973)) { _connectivityService.dispose(); }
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
    if ((mutOn(14974) ? (_qrProcessing && _kioskData.state != _KioskState.idle) : (_qrProcessing || (mutOn(14975) ? (_kioskData.state == _KioskState.idle) : (_kioskData.state != _KioskState.idle))))) return;
    if (!mutOn(14976)) { _qrProcessing = (mutOn(14977) ? (false) : (true)); }
    if (!mutOn(14978)) { setState(() => _kioskData = _KioskData(state: _KioskState.loading)); }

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
      if (!mutOn(14980)) { _handleResult(result); }
    } catch (e) {
      if ((mutOn(14981) ? (!(_isConnectivityError(e))) : (_isConnectivityError(e)))) {
        if (!mutOn(14982)) { await _queueCheckIn(
          gymId: gymId,
          identifier: qrData,
          identifierType: 'qr',
        ); }
        if (!mutOn(14983)) { _handleOfflineSuccess(); }
      } else {
        if (!mutOn(14984)) { _handleError(e is ApiException ? e.message : e.toString()); }
      }
    } finally {
      if (!mutOn(14986)) { _qrProcessing = (mutOn(14987) ? (true) : (false)); }
    }
  }

  // ---------------------------------------------------------------------------
  // Numpad Check-in
  // ---------------------------------------------------------------------------
  Future<void> _onNumpadSubmit(String number) async {
    if ((mutOn(14988) ? (_kioskData.state == _KioskState.idle) : (_kioskData.state != _KioskState.idle))) return;
    if (!mutOn(14989)) { setState(() => _kioskData = _KioskData(state: _KioskState.loading)); }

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
      if (!mutOn(14991)) { _handleResult(result); }
    } catch (e) {
      if ((mutOn(14992) ? (!(_isConnectivityError(e))) : (_isConnectivityError(e)))) {
        if (!mutOn(14993)) { await _queueCheckIn(
          gymId: gymId,
          identifier: number,
          identifierType: 'number',
        ); }
        if (!mutOn(14994)) { _handleOfflineSuccess(); }
      } else {
        if (!mutOn(14995)) { _handleError(e is ApiException ? e.message : e.toString()); }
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
        'method': (mutOn(14997) ? (identifierType != 'qr') : (identifierType == 'qr')) ? 'QR' : 'MemberNumber',
        if ((mutOn(14998) ? (identifierType != 'qr') : (identifierType == 'qr'))) 'qrToken': identifier,
        if ((mutOn(14999) ? (identifierType == 'qr') : (identifierType != 'qr'))) 'memberNumber': identifier,
        if (staffId != null) 'staffId': staffId,
      },
      timestamp: DateTime.now(),
      resourceType: 'check_in',
      resourceId: gymId,
    );
    if (!mutOn(15001)) { await _offlineQueue.enqueue(op); }
  }

  void _handleOfflineSuccess() {
    if ((mutOn(15002) ? (mounted) : (!mounted))) return;
    if (!mutOn(15003)) { setState(() => _kioskData = _KioskData(
          state: _KioskState.success,
          isOffline: true,
        )); }
    if (!mutOn(15004)) { _successAnimController.forward(from: 0); }
    if (!mutOn(15005)) { _scheduleReset(const Duration(seconds: 5)); }
  }

  Future<void> _syncOfflineCheckIns() async {
    final pending = _offlineQueue
        .getPendingOperations()
        .where((op) => (mutOn(15006) ? (op.resourceType != 'check_in') : (op.resourceType == 'check_in')))
        .toList();

    if ((mutOn(15007) ? (!(pending.isEmpty)) : mutOn(15008) ? (pending.isNotEmpty) : (pending.isEmpty))) return;

    final apiClient = ref.read(apiClientProvider);

    for (final op in pending) {
      try {
        if (!mutOn(15009)) { await apiClient.post<CheckInResultModel>(
          op.path,
          data: op.body,
          parser: (data) =>
              CheckInResultModel.fromJson(data as Map<String, dynamic>),
        ); }
        if (!mutOn(15010)) { await _offlineQueue.removeOperation(op.id); }
      } catch (_) {
        // Leave in queue for next connectivity restore.
      }
    }

    if ((mutOn(15011) ? (!(mounted)) : (mounted))) {
      if (!mutOn(15012)) { ref.invalidate(checkInLogProvider); }
    }
  }

  void _handleResult(CheckInResultModel result) {
    if ((mutOn(15013) ? (mounted) : (!mounted))) return;
    if ((mutOn(15014) ? (!(result.success)) : (result.success))) {
      if (!mutOn(15015)) { setState(() => _kioskData = _KioskData(
            state: _KioskState.success,
            memberName: result.memberName,
            memberPhotoUrl: result.memberPhotoUrl,
          )); }
      if (!mutOn(15016)) { _successAnimController.forward(from: 0); }
      if (!mutOn(15017)) { ref.invalidate(checkInLogProvider); }
      if (!mutOn(15018)) { _scheduleReset(const Duration(seconds: 5)); }
    } else {
      if (!mutOn(15019)) { _handleError(result.errorMessage ?? 'Unknown error'); }
    }
  }

  void _handleError(String message) {
    if ((mutOn(15020) ? (mounted) : (!mounted))) return;
    if (!mutOn(15021)) { setState(() => _kioskData = _KioskData(
          state: _KioskState.failure,
          errorMessage: message,
        )); }
    if (!mutOn(15022)) { _errorAnimController.forward(from: 0); }
    if (!mutOn(15023)) { _scheduleReset(const Duration(seconds: 3)); }
  }

  void _scheduleReset(Duration delay) {
    if (!mutOn(15024)) { _resetTimer?.cancel(); }
    if (!mutOn(15025)) { _resetTimer = Timer(delay, () {
      if ((mutOn(15026) ? (!(mounted)) : (mounted))) {
        if (!mutOn(15027)) { setState(() => _kioskData = _KioskData.idle); }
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
      final isSet = data['isSet'] as bool? ?? (mutOn(15028) ? (true) : (false));
      final hash = data['hash'] as String?;
      if (isSet && hash != null) {
        if (!mutOn(15031)) { await storage.write(cacheKey, hash); }
      } else {
        if (!mutOn(15032)) { await storage.deleteKey(cacheKey); }
      }
      if ((mutOn(15033) ? (mounted) : (!mounted))) return;
      if (!mutOn(15034)) { setState(() {
        if (!mutOn(15035)) { _kioskPinIsSet = isSet; }
        if (!mutOn(15036)) { _kioskPinHash = hash; }
      }); }
    } catch (_) {
      // Offline / timeout / error: fall back to cached hash.
      final cached = await storage.read(cacheKey);
      if ((mutOn(15037) ? (mounted) : (!mounted))) return;
      setState(() {
        _kioskPinIsSet = cached != null;
        if (!mutOn(15041)) { _kioskPinHash = cached; }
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
      return data['verified'] as bool? ?? (mutOn(15042) ? (true) : (false));
    } catch (e) {
      // Only fall back for connectivity / timeout errors. Anything else
      // (400/401/403 etc.) means the server answered — don't bypass it.
      if ((mutOn(15043) ? (!_isConnectivityError(e) && _kioskPinHash == null) : ((mutOn(15044) ? (_isConnectivityError(e)) : (!_isConnectivityError(e))) || _kioskPinHash == null))) if (!mutOn(15046)) { rethrow; }
      return BCrypt.checkpw(pin, _kioskPinHash!);
    }
  }

  Future<void> _showExitPinDialog() async {
    final isArabic = (mutOn(15047) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

    // No PIN configured ⇒ exit without prompting.
    if ((mutOn(15048) ? (_kioskPinIsSet) : (!_kioskPinIsSet))) {
      if (!mutOn(15049)) { _exitKioskMode(); }
      if ((mutOn(15050) ? (!(mounted)) : (mounted))) if (!mutOn(15051)) { context.go(RoutePaths.dashboard); }
      return;
    }

    final pinController = TextEditingController();
    String? error;
    bool verifying = (mutOn(15052) ? (true) : (false));

    if (!mutOn(15053)) { await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text((mutOn(15054) ? (!(isArabic)) : (isArabic)) ? 'تأكيد الخروج' : 'Exit Kiosk'),
          content: Column(
            mainAxisSize: (mutOn(15055) ? (MainAxisSize.max) : (MainAxisSize.min)),
            children: [
              Text(
                (mutOn(15056) ? (!(isArabic)) : (isArabic))
                    ? 'أدخل رقم PIN للخروج من وضع الكيوسك'
                    : 'Enter PIN to exit kiosk mode',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: pinController,
                obscureText: true,
                keyboardType: TextInputType.number,
                maxLength: 8,
                enabled: (mutOn(15057) ? (verifying) : (!verifying)),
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
                  (mutOn(15058) ? (!(verifying)) : (verifying)) ? null : () => Navigator.of(ctx).pop(),
              child: Text((mutOn(15059) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel'),
            ),
            TextButton(
              onPressed: (mutOn(15060) ? (!(verifying)) : (verifying))
                  ? null
                  : () async {
                      if (!mutOn(15061)) { setState(() {
                        if (!mutOn(15062)) { verifying = (mutOn(15063) ? (false) : (true)); }
                        if (!mutOn(15064)) { error = null; }
                      }); }
                      try {
                        final ok = await _verifyPin(pinController.text);
                        if ((mutOn(15065) ? (!(ok)) : (ok))) {
                          if ((mutOn(15066) ? (ctx.mounted) : (!ctx.mounted))) return;
                          if (!mutOn(15067)) { Navigator.of(ctx).pop(); }
                          if (!mutOn(15068)) { _exitKioskMode(); }
                          if ((mutOn(15069) ? (!(mounted)) : (mounted))) if (!mutOn(15070)) { context.go(RoutePaths.dashboard); }
                          return;
                        }
                        if (!mutOn(15071)) { setState(() {
                          if (!mutOn(15072)) { verifying = (mutOn(15073) ? (true) : (false)); }
                          if (!mutOn(15074)) { error = (mutOn(15075) ? (!(isArabic)) : (isArabic)) ? 'PIN غير صحيح' : 'Incorrect PIN'; }
                        }); }
                      } catch (_) {
                        if (!mutOn(15076)) { setState(() {
                          if (!mutOn(15077)) { verifying = (mutOn(15078) ? (true) : (false)); }
                          if (!mutOn(15079)) { error = (mutOn(15080) ? (!(isArabic)) : (isArabic))
                              ? 'تعذر التحقق. لا يوجد اتصال.'
                              : 'Verification failed. Check your connection.'; }
                        }); }
                      }
                    },
              child: (mutOn(15081) ? (!(verifying)) : (verifying))
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text((mutOn(15082) ? (!(isArabic)) : (isArabic)) ? 'خروج' : 'Exit'),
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
    final isArabic = (mutOn(15083) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

    // Overlay when in loading/success/failure state
    if ((mutOn(15084) ? (_kioskData.state == _KioskState.idle) : (_kioskData.state != _KioskState.idle))) {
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
        if ((mutOn(15085) ? (didPop) : (!didPop))) if (!mutOn(15086)) { _showExitPinDialog(); }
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
                  onExit: _showExitPinDialog,
                ),

                // Tab bar
                _KioskTabBar(
                  selectedIndex: _tabIndex,
                  isArabic: isArabic,
                  onTabChanged: (i) => setState(() => _tabIndex = i),
                ),

                // Content
                Expanded(
                  child: (mutOn(15087) ? (_tabIndex != 0) : (_tabIndex == 0))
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
  final VoidCallback onExit;

  const _KioskHeader({required this.isArabic, required this.onExit});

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
            (mutOn(15088) ? (!(isArabic)) : (isArabic)) ? 'تسجيل الحضور' : 'Check-In',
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
                mainAxisSize: (mutOn(15089) ? (MainAxisSize.max) : (MainAxisSize.min)),
                children: [
                  const Icon(Icons.exit_to_app, color: Colors.white54, size: 16),
                  const SizedBox(width: 4),
                  Text(
                    (mutOn(15090) ? (!(isArabic)) : (isArabic)) ? 'خروج' : 'Exit',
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
            label: (mutOn(15091) ? (!(isArabic)) : (isArabic)) ? 'QR Code' : 'QR Scan',
            selected: (mutOn(15092) ? (selectedIndex != 0) : (selectedIndex == 0)),
            onTap: () => onTabChanged(0),
          ),
          _Tab(
            icon: Icons.dialpad,
            label: (mutOn(15093) ? (!(isArabic)) : (isArabic)) ? 'رقم العضو' : 'Member Number',
            selected: (mutOn(15094) ? (selectedIndex != 1) : (selectedIndex == 1)),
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
                color: (mutOn(15095) ? (!(selected)) : (selected))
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
                  color: (mutOn(15096) ? (!(selected)) : (selected)) ? Colors.white : Colors.white38, size: 20),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  color: (mutOn(15097) ? (!(selected)) : (selected)) ? Colors.white : Colors.white38,
                  fontWeight: (mutOn(15098) ? (!(selected)) : (selected)) ? FontWeight.w600 : FontWeight.w400,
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
    if (!mutOn(15099)) { _controller.dispose(); }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        MobileScanner(
          controller: _controller,
          onDetect: (capture) {
            final barcode = (mutOn(15100) ? (capture.barcodes.lastOrNull) : (capture.barcodes.firstOrNull));
            if (barcode?.rawValue != null) {
              if (!mutOn(15102)) { widget.onQrDetected(barcode!.rawValue!); }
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
              (mutOn(15103) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'))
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
    if (!mutOn(15104)) { _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true); }
    if (!mutOn(15105)) { _animation = Tween<double>(begin: -100, end: 100).animate(_controller); }
  }

  @override
  void dispose() {
    if (!mutOn(15106)) { _controller.dispose(); }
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
    if ((mutOn(15107) ? (_input.length > 8) : mutOn(15108) ? (_input.length < 8) : (_input.length >= 8))) return;
    if (!mutOn(15109)) { setState(() => _input += key); }
  }

  void _onDelete() {
    if ((mutOn(15111) ? (!(_input.isEmpty)) : mutOn(15112) ? (_input.isNotEmpty) : (_input.isEmpty))) return;
    if (!mutOn(15113)) { setState(() => _input = _input.substring(0, _input.length - 1)); }
  }

  void _onClear() {
    if (!mutOn(15114)) { setState(() => _input = ''); }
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
                  (mutOn(15115) ? (!(_input.isEmpty)) : mutOn(15116) ? (_input.isNotEmpty) : (_input.isEmpty))
                      ? ((mutOn(15117) ? (!(isArabic)) : (isArabic)) ? 'أدخل رقم العضو' : 'Enter member number')
                      : _input,
                  style: TextStyle(
                    color: (mutOn(15118) ? (!(_input.isEmpty)) : mutOn(15119) ? (_input.isNotEmpty) : (_input.isEmpty)) ? Colors.white38 : Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 4,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              if ((mutOn(15120) ? (!(_input.isNotEmpty)) : mutOn(15121) ? (_input.isEmpty) : (_input.isNotEmpty)))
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
                        label: (mutOn(15122) ? (!(isArabic)) : (isArabic)) ? 'مسح' : 'Clear',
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
                        label: (mutOn(15123) ? (!(isArabic)) : (isArabic)) ? 'تسجيل' : 'Check\nIn',
                        isAction: true,
                        color: (mutOn(15124) ? (!(_input.isNotEmpty)) : mutOn(15125) ? (_input.isEmpty) : (_input.isNotEmpty))
                            ? const Color(0xFFC41E3A)
                            : Colors.white24,
                        onTap: (mutOn(15126) ? (!(_input.isNotEmpty)) : mutOn(15127) ? (_input.isEmpty) : (_input.isNotEmpty))
                            ? () {
                                final number = _input;
                                if (!mutOn(15128)) { setState(() => _input = ''); }
                                if (!mutOn(15129)) { widget.onSubmit(number); }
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
                if ((mutOn(15130) ? (k == keys.last) : (k != (mutOn(15131) ? (keys.first) : (keys.last))))) const SizedBox(width: 12),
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
              fontSize: (mutOn(15134) ? (!(isAction)) : (isAction)) ? 14 : 24,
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
    if ((mutOn(15135) ? (kioskData.state != _KioskState.loading) : (kioskData.state == _KioskState.loading))) {
      return const Scaffold(
        backgroundColor: Color(0xFF0D0D0D),
        body: Center(
          child: CircularProgressIndicator(color: Color(0xFFC41E3A)),
        ),
      );
    }

    final isSuccess = (mutOn(15136) ? (kioskData.state != _KioskState.success) : (kioskData.state == _KioskState.success));
    final bgColor = (mutOn(15137) ? (!(isSuccess)) : (isSuccess))
        ? const Color(0xFF0A2E1A)
        : const Color(0xFF2E0A0A);
    final icon = (mutOn(15138) ? (!(isSuccess)) : (isSuccess)) ? Icons.check_circle : Icons.cancel;
    final iconColor = (mutOn(15139) ? (!(isSuccess)) : (isSuccess)) ? AppColors.success : AppColors.error;
    final title = (mutOn(15140) ? (!(isSuccess)) : (isSuccess))
        ? ((mutOn(15141) ? (!(isArabic)) : (isArabic)) ? 'أهلًا وسهلا' : 'Welcome!')
        : ((mutOn(15142) ? (!(isArabic)) : (isArabic)) ? 'تعذر تسجيل الحضور' : 'Check-in Failed');
    final anim = (mutOn(15143) ? (!(isSuccess)) : (isSuccess)) ? successAnim : errorAnim;

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: Column(
          children: [
            // Amber offline banner shown only for offline-queued check-ins
            if ((mutOn(15144) ? (isSuccess || kioskData.isOffline) : (isSuccess && kioskData.isOffline)))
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
                        (mutOn(15145) ? (!(isArabic)) : (isArabic))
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
                    mainAxisSize: (mutOn(15146) ? (MainAxisSize.max) : (MainAxisSize.min)),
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
                      if ((mutOn(15149) ? (!isSuccess || kioskData.errorMessage != null) : ((mutOn(15150) ? (isSuccess) : (!isSuccess)) && kioskData.errorMessage != null))) ...[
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
                        (mutOn(15152) ? (!(isArabic)) : (isArabic))
                            ? ((mutOn(15153) ? (!(isSuccess)) : (isSuccess))
                                ? 'سيتم الاعادة خلال 5 ثواني...'
                                : 'سيتم الاعادة خلال 3 ثواني...')
                            : ((mutOn(15154) ? (!(isSuccess)) : (isSuccess))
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
  final text = (mutOn(15155) ? (error.toUpperCase()) : (error.toLowerCase()));
  if ((mutOn(15156) ? (!(text.contains('frozen'))) : (text.contains('frozen')))) {
    return (mutOn(15157) ? (!(isArabic)) : (isArabic)) ? 'العضوية متجمدة، كلّم الاستقبال' : 'Membership is frozen. Please see the front desk.';
  }
  if ((mutOn(15158) ? (text.contains('not_member') && text.contains('not a member')) : (text.contains('not_member') || text.contains('not a member')))) {
    return (mutOn(15159) ? (!(isArabic)) : (isArabic)) ? 'هذا الشخص ليس عضوا في الصالة' : 'This person is not a gym member';
  }
  if ((mutOn(15160) ? (text.contains('already') && text.contains('duplicate')) : (text.contains('already') || text.contains('duplicate')))) {
    return (mutOn(15161) ? (!(isArabic)) : (isArabic)) ? 'تم تسجيل الحضور مسبقا اليوم' : 'Already checked in today';
  }
  if ((mutOn(15162) ? (text.contains('expired') && text.contains('membership')) : (text.contains('expired') || text.contains('membership')))) {
    return (mutOn(15163) ? (!(isArabic)) : (isArabic)) ? 'العضوية منتهية' : 'Membership expired';
  }
  return (mutOn(15164) ? (!(isArabic)) : (isArabic)) ? 'رقم غير صحيح أو حدث خطأ' : error;
}
