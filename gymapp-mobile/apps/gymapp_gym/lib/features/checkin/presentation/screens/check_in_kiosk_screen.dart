import 'dart:async';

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

const _noAnswerCodes = {'NETWORK_ERROR', 'TIMEOUT'};
const _noAnswerTypes = {
  DioExceptionType.connectionError,
  DioExceptionType.connectionTimeout,
  DioExceptionType.sendTimeout,
  DioExceptionType.receiveTimeout,
};

/// Returns true if the exception represents a no-connectivity failure.
bool _isConnectivityError(Object e) => switch (e) {
      UnreachableException() || DioException(error: UnreachableException()) => true,
      ApiException(:final errorCode, :final statusCode) => statusCode == null || _noAnswerCodes.contains(errorCode),
      DioException(:final type) => _noAnswerTypes.contains(type),
      _ => false,
    };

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
  ProviderSubscription<bool>? _reachable;

  /// Kept check-ins are being sent now: a second change of network must not send them twice.
  bool _syncing = false;

  /// The way to the server came back while they were being sent: some may have been tried too early.
  bool _syncAgain = false;

  // Kiosk PIN state (null hash + isSet=false ⇒ no exit lock)
  bool _kioskPinIsSet = true; // pessimistic until we learn otherwise
  String? _kioskPinHash;

  @override
  void initState() {
    super.initState();
    _enterKioskMode();
    _loadKioskPinState();

    _successAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _errorAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _scaleAnim = Tween<double>(begin: 0.5, end: 1.0).animate(
      CurvedAnimation(parent: _successAnimController, curve: Curves.elasticOut),
    );
    _errorScaleAnim = Tween<double>(begin: 0.5, end: 1.0).animate(
      CurvedAnimation(parent: _errorAnimController, curve: Curves.elasticOut),
    );

    _initOfflineQueue();
  }

  Future<void> _initOfflineQueue() async {
    _offlineQueue = OfflineQueueService();
    await _offlineQueue.initialize();
    if (!mounted) return;

    // Sync queued check-ins whenever connectivity is restored.
    _connectivitySub = ref.read(connectivityServiceProvider).onConnectivityChanged.listen(
      (isConnected) {
        if (isConnected) _syncOfflineCheckIns();
      },
    );
    // A Wi-Fi that leads nowhere says "connected" all along; the way to the server coming back is
    // what counts.
    _reachable = ref.listenManual(netMonitorProvider.select((net) => net.isOnline), (_, online) => online ? unawaited(_syncOfflineCheckIns(isWayBack: true)) : null);
    // Check-ins kept before the app or this screen was last closed: no change of network is
    // coming to send those.
    await _syncOfflineCheckIns();
  }

  @override
  void dispose() {
    _exitKioskMode();
    _resetTimer?.cancel();
    _successAnimController.dispose();
    _errorAnimController.dispose();
    _connectivitySub?.cancel();
    _reachable?.close();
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

  /// Nobody waits in front of the tablet for a request that has no way through: cut off, it is known
  /// at once and the check-in is kept.
  Future<CheckInResultModel> _checkIn(String gymId, Map<String, dynamic> who) {
    final staffId = ref.read(authProvider).valueOrNull?.user?.id;
    return ref.read(netMonitorProvider.notifier).unlessCutOff(
          () => ref.read(apiClientProvider).post<CheckInResultModel>(
                ApiEndpoints.checkIn(GymId(gymId)),
                data: {...who, if (staffId != null) 'staffId': staffId},
                parser: (data) => CheckInResultModel.fromJson(data as Map<String, dynamic>),
              ),
        );
  }

  // ---------------------------------------------------------------------------
  // QR Check-in
  // ---------------------------------------------------------------------------
  Future<void> _onQrDetected(String qrData) async {
    if (_qrProcessing || _kioskData.state != _KioskState.idle) return;
    _qrProcessing = true;
    setState(() => _kioskData = _KioskData(state: _KioskState.loading));

    final gymId =
        ref.read(currentGymIdProvider);

    try {
      final result = await _checkIn(gymId, {'method': 'QR', 'qrToken': qrData});
      _handleResult(result);
    } catch (e) {
      if (_isConnectivityError(e)) {
        await _queueCheckIn(
          gymId: gymId,
          identifier: qrData,
          identifierType: 'qr',
        );
        _handleOfflineSuccess();
      } else {
        _handleError(_refusalText(e));
      }
    } finally {
      _qrProcessing = false;
    }
  }

  // ---------------------------------------------------------------------------
  // Numpad Check-in
  // ---------------------------------------------------------------------------
  Future<void> _onNumpadSubmit(String number) async {
    if (_kioskData.state != _KioskState.idle) return;
    setState(() => _kioskData = _KioskData(state: _KioskState.loading));

    final gymId =
        ref.read(currentGymIdProvider);

    try {
      final result = await _checkIn(gymId, {'method': 'MemberNumber', 'memberNumber': number});
      _handleResult(result);
    } catch (e) {
      if (_isConnectivityError(e)) {
        await _queueCheckIn(
          gymId: gymId,
          identifier: number,
          identifierType: 'number',
        );
        _handleOfflineSuccess();
      } else {
        _handleError(_refusalText(e));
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
        'method': identifierType == 'qr' ? 'QR' : 'MemberNumber',
        if (identifierType == 'qr') 'qrToken': identifier,
        if (identifierType != 'qr') 'memberNumber': identifier,
        if (staffId != null) 'staffId': staffId,
      },
      timestamp: DateTime.now(),
      resourceType: 'check_in',
      resourceId: gymId,
    );
    await _offlineQueue.enqueue(op);
  }

  void _handleOfflineSuccess() {
    if (!mounted) return;
    setState(() => _kioskData = _KioskData(
          state: _KioskState.success,
          isOffline: true,
        ));
    _successAnimController.forward(from: 0);
    _scheduleReset(const Duration(seconds: 5));
  }

  Future<void> _syncOfflineCheckIns({bool isWayBack = false}) async {
    if (isWayBack) _syncAgain = _syncing;
    if (_syncing) return;
    _syncing = true;
    try {
      do {
        _syncAgain = false;
        await _sendKeptCheckIns();
      } while (_syncAgain && mounted);
    } finally {
      _syncing = false;
    }
  }

  Future<void> _sendKeptCheckIns() async {
    final pending = _offlineQueue
        .getPendingOperations()
        .where((op) => op.resourceType == 'check_in')
        .toList();

    if (pending.isEmpty) return;

    final apiClient = ref.read(apiClientProvider);

    for (final op in pending) {
      try {
        await apiClient.post<CheckInResultModel>(
          op.path,
          data: op.body,
          parser: (data) =>
              CheckInResultModel.fromJson(data as Map<String, dynamic>),
        );
        await _offlineQueue.removeOperation(op.id);
      } on ApiException catch (e) {
        // Refused for good (already checked in, unknown number): sent again tomorrow it
        // would count as a visit nobody made. Anything else stays for the next try.
        if (e.statusCode == 400 || e.statusCode == 409) {
          await _offlineQueue.removeOperation(op.id);
        }
      } catch (_) {
        // An answer nobody can read: kept for the next try.
      }
    }

    if (mounted) {
      ref.invalidate(checkInLogProvider);
    }
  }

  void _handleResult(CheckInResultModel result) {
    if (!mounted) return;
    if (result.success) {
      setState(() => _kioskData = _KioskData(
            state: _KioskState.success,
            memberName: result.memberName,
            memberPhotoUrl: result.memberPhotoUrl,
          ));
      _successAnimController.forward(from: 0);
      ref.invalidate(checkInLogProvider);
      _scheduleReset(const Duration(seconds: 5));
    } else {
      _handleError(result.errorMessage ?? '');
    }
  }

  void _handleError(String message) {
    if (!mounted) return;
    setState(() => _kioskData = _KioskData(
          state: _KioskState.failure,
          errorMessage: message,
        ));
    _errorAnimController.forward(from: 0);
    _scheduleReset(const Duration(seconds: 3));
  }

  void _scheduleReset(Duration delay) {
    _resetTimer?.cancel();
    _resetTimer = Timer(delay, () {
      if (mounted) {
        setState(() => _kioskData = _KioskData.idle);
      }
    });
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
      final isSet = data['isSet'] as bool? ?? false;
      final hash = data['hash'] as String?;
      if (isSet && hash != null) {
        await storage.write(cacheKey, hash);
      } else {
        await storage.deleteKey(cacheKey);
      }
      if (!mounted) return;
      setState(() {
        _kioskPinIsSet = isSet;
        _kioskPinHash = hash;
      });
    } catch (_) {
      // Offline / timeout / error: fall back to cached hash.
      final cached = await storage.read(cacheKey);
      if (!mounted) return;
      setState(() {
        _kioskPinIsSet = cached != null;
        _kioskPinHash = cached;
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
      return data['verified'] as bool? ?? false;
    } catch (e) {
      // Only fall back for connectivity / timeout errors. Anything else
      // (400/401/403 etc.) means the server answered — don't bypass it.
      if (!_isConnectivityError(e) || _kioskPinHash == null) rethrow;
      return BCrypt.checkpw(pin, _kioskPinHash!);
    }
  }

  /// Leaves the kiosk: at once when the gym has no PIN, else after the right one. With no PIN
  /// known it is read again first: it may have been set on another device since the kiosk
  /// opened, or not have loaded then.
  Future<void> _leave() async {
    if (_isLeaving) return;
    setState(() => _isLeaving = true);
    if (!_kioskPinIsSet) await _loadKioskPinState().timeout(const Duration(seconds: 3), onTimeout: () {});
    if (!mounted) return;
    setState(() => _isLeaving = false);
    if (_kioskPinIsSet) return _showExitPinDialog();
    _exitKioskMode();
    context.go(RoutePaths.dashboard);
  }

  /// Asking whether there is a PIN: "Exit" was pressed and is not pressed again meanwhile.
  bool _isLeaving = false;

  Future<void> _showExitPinDialog() async {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    final pinController = TextEditingController();
    String? error;
    bool verifying = false;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(isArabic ? 'تأكيد الخروج' : 'Exit Kiosk'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                isArabic
                    ? 'أدخل رقم PIN للخروج من وضع الكيوسك'
                    : 'Enter PIN to exit kiosk mode',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: pinController,
                obscureText: true,
                keyboardType: TextInputType.number,
                maxLength: 8,
                enabled: !verifying,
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
                  verifying ? null : () => Navigator.of(ctx).pop(),
              child: Text(isArabic ? 'إلغاء' : 'Cancel'),
            ),
            TextButton(
              onPressed: verifying
                  ? null
                  : () async {
                      setState(() {
                        verifying = true;
                        error = null;
                      });
                      try {
                        final ok = await _verifyPin(PackageNumbers.western(pinController.text));
                        if (ok) {
                          if (!ctx.mounted) return;
                          Navigator.of(ctx).pop();
                          _exitKioskMode();
                          if (mounted) context.go(RoutePaths.dashboard);
                          return;
                        }
                        setState(() {
                          verifying = false;
                          error = isArabic ? 'PIN غير صحيح' : 'Incorrect PIN';
                        });
                      } catch (_) {
                        setState(() {
                          verifying = false;
                          error = isArabic
                              ? 'تعذر التحقق. لا يوجد اتصال.'
                              : 'Verification failed. Check your connection.';
                        });
                      }
                    },
              child: verifying
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(isArabic ? 'خروج' : 'Exit'),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    // Overlay when in loading/success/failure state
    if (_kioskData.state != _KioskState.idle) {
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
        if (!didPop) _leave();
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

                if (!ref.watch(netMonitorProvider).isOnline) _KeptHereHint(isArabic: isArabic),

                // Content
                Expanded(
                  child: _tabIndex == 0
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

/// The line on top asks for a net, which is not the member's to bring: here they can go on.
class _KeptHereHint extends StatelessWidget {
  final bool isArabic;

  const _KeptHereHint({required this.isArabic});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: Text(
          isArabic ? 'سجّل عادي، الحضور بيتحفظ على الجهاز.' : 'Check in as usual, it is saved on this device.',
          style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600),
          textAlign: TextAlign.center,
        ),
      );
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
            isArabic ? 'تسجيل الحضور' : 'Check-In',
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
                mainAxisSize: MainAxisSize.min,
                children: [
                  isLeaving
                      ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white54))
                      : const Icon(Icons.exit_to_app, color: Colors.white54, size: 16),
                  const SizedBox(width: 4),
                  Text(
                    isArabic ? 'خروج' : 'Exit',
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
            label: isArabic ? 'QR Code' : 'QR Scan',
            selected: selectedIndex == 0,
            onTap: () => onTabChanged(0),
          ),
          _Tab(
            icon: Icons.dialpad,
            label: isArabic ? 'رقم العضو' : 'Member Number',
            selected: selectedIndex == 1,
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
                color: selected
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
                  color: selected ? Colors.white : Colors.white38, size: 20),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  color: selected ? Colors.white : Colors.white38,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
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
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        MobileScanner(
          controller: _controller,
          onDetect: (capture) {
            final barcode = capture.barcodes.firstOrNull;
            if (barcode?.rawValue != null) {
              widget.onQrDetected(barcode!.rawValue!);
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
              Localizations.localeOf(context).languageCode == 'ar'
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
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
    _animation = Tween<double>(begin: -100, end: 100).animate(_controller);
  }

  @override
  void dispose() {
    _controller.dispose();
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
    if (_input.length >= 8) return;
    setState(() => _input += key);
  }

  void _onDelete() {
    if (_input.isEmpty) return;
    setState(() => _input = _input.substring(0, _input.length - 1));
  }

  void _onClear() {
    setState(() => _input = '');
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
                  _input.isEmpty
                      ? (isArabic ? 'أدخل رقم العضو' : 'Enter member number')
                      : _input,
                  style: TextStyle(
                    color: _input.isEmpty ? Colors.white38 : Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 4,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              if (_input.isNotEmpty)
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
                        label: isArabic ? 'مسح' : 'Clear',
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
                        label: isArabic ? 'تسجيل' : 'Check\nIn',
                        isAction: true,
                        color: _input.isNotEmpty
                            ? const Color(0xFFC41E3A)
                            : Colors.white24,
                        onTap: _input.isNotEmpty
                            ? () {
                                final number = _input;
                                setState(() => _input = '');
                                widget.onSubmit(number);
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
                if (k != keys.last) const SizedBox(width: 12),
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
              fontSize: isAction ? 14 : 24,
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

  /// Kept on the device, nobody has looked the number up yet: no welcome that may have to be taken back.
  String get _successTitle {
    if (kioskData.isOffline) return isArabic ? 'حضورك اتسجّل على الجهاز' : 'Saved on this device';
    return isArabic ? 'أهلًا وسهلا' : 'Welcome!';
  }

  @override
  Widget build(BuildContext context) {
    if (kioskData.state == _KioskState.loading) {
      return const Scaffold(
        backgroundColor: Color(0xFF0D0D0D),
        body: Center(
          child: CircularProgressIndicator(color: Color(0xFFC41E3A)),
        ),
      );
    }

    final isSuccess = kioskData.state == _KioskState.success;
    final bgColor = isSuccess
        ? const Color(0xFF0A2E1A)
        : const Color(0xFF2E0A0A);
    final icon = isSuccess ? Icons.check_circle : Icons.cancel;
    final iconColor = isSuccess ? AppColors.success : AppColors.error;
    final title = isSuccess
        ? _successTitle
        : (isArabic ? 'تعذر تسجيل الحضور' : 'Check-in Failed');
    final anim = isSuccess ? successAnim : errorAnim;

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: Column(
          children: [
            // Amber offline banner shown only for offline-queued check-ins
            if (isSuccess && kioskData.isOffline)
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
                        color: Colors.black, size: 20),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        isArabic
                            ? 'هيتراجع ويتبعت أول ما الاتصال يرجع.'
                            : 'It will be checked and sent when the connection is back.',
                        style: const TextStyle(
                          color: Colors.black,
                          fontSize: 16,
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
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, size: 100, color: iconColor),
                      const SizedBox(height: 24),
                      Text(
                        title,
                        textAlign: TextAlign.center,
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
                      if (!isSuccess && kioskData.errorMessage != null) ...[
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
                        isArabic
                            ? (isSuccess
                                ? 'سيتم الاعادة خلال 5 ثواني...'
                                : 'سيتم الاعادة خلال 3 ثواني...')
                            : (isSuccess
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
  final text = error.toLowerCase();
  if (text.contains('frozen')) {
    return isArabic ? 'العضوية متجمدة، كلّم الاستقبال' : 'Membership is frozen. Please see the front desk.';
  }
  if (text.contains('not_member') || text.contains('not a member')) {
    return isArabic ? 'هذا الشخص ليس عضوا في الجيم' : 'This person is not a gym member';
  }
  if (text.contains('already') || text.contains('duplicate')) {
    return isArabic ? 'تم تسجيل الحضور مسبقا اليوم' : 'Already checked in today';
  }
  if (text.contains('expired') || text.contains('membership')) {
    return isArabic ? 'العضوية منتهية' : 'Membership expired';
  }
  if (isArabic) return 'رقم غير صحيح أو حدث خطأ';
  return error.isEmpty ? 'Wrong number, or something went wrong' : error;
}
