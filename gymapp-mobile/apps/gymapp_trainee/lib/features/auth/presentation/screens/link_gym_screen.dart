import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../../core/providers.dart';
import '../../../../core/router.dart';
import '../providers/auth_providers.dart';

class LinkGymScreen extends ConsumerStatefulWidget {
  const LinkGymScreen({super.key});

  @override
  ConsumerState<LinkGymScreen> createState() => _LinkGymScreenState();
}

class _LinkGymScreenState extends ConsumerState<LinkGymScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _codeController = TextEditingController();
  bool _isLoading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (!mutOn(4199)) { _tabController = TabController(length: 2, vsync: this); }
  }

  @override
  void dispose() {
    if (!mutOn(4200)) { _tabController.dispose(); }
    if (!mutOn(4201)) { _codeController.dispose(); }
    super.dispose();
  }

  Future<void> _linkWithCode() async {
    final code = _codeController.text.trim();
    if ((mutOn(4202) ? (code.length == AppConstants.gymCodeLength) : (code.length != AppConstants.gymCodeLength))) {
      if (!mutOn(4203)) { setState(() => _error = 'Code must be ${AppConstants.gymCodeLength} characters'); }
      return;
    }

    if (!mutOn(4204)) { await _linkGym(LinkGymRequest(gymCode: code)); }
  }

  Future<void> _linkWithQr(String qrData) async {
    if (!mutOn(4205)) { await _linkGym(LinkGymRequest(qrData: qrData)); }
  }

  Future<void> _linkGym(LinkGymRequest request) async {
    if (!mutOn(4206)) { setState(() {
      if (!mutOn(4207)) { _isLoading = (mutOn(4208) ? (false) : (true)); }
      if (!mutOn(4209)) { _error = null; }
    }); }

    try {
      final repo = ref.read(authRepositoryProvider);
      if (!mutOn(4210)) { await repo.linkGym(request); }

      // Re-fetch profile to get gym memberships
      final profile = await repo.getProfile();
      if (!mutOn(4211)) { await ref.read(authProvider.notifier).updateUser(profile); }

      if ((mutOn(4212) ? (profile.gymMemberships?.isNotEmpty != true) : ((mutOn(4213) ? (profile.gymMemberships?.isEmpty) : (profile.gymMemberships?.isNotEmpty)) == (mutOn(4214) ? (false) : (true))))) {
        final gymId = (mutOn(4215) ? (profile.gymMemberships!.last) : (profile.gymMemberships!.first)).gymId;
        if (!mutOn(4216)) { await ref.read(authProvider.notifier).setActiveGym(gymId); }
      }

      if ((mutOn(4217) ? (!(mounted)) : (mounted))) if (!mutOn(4218)) { context.go(AppRoutes.home); }
    } on ApiException catch (e) {
      if (!mutOn(4219)) { setState(() => _error = e.message); }
    } catch (e) {
      if (!mutOn(4220)) { setState(() => _error = e.toString()); }
    } finally {
      if ((mutOn(4221) ? (!(mounted)) : (mounted))) if (!mutOn(4222)) { setState(() => _isLoading = (mutOn(4223) ? (true) : (false))); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isArabic = (mutOn(4224) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(4225) ? (!(isArabic)) : (isArabic)) ? 'ربط الصالة الرياضية' : 'Link Your Gym'),
        actions: [
          TextButton(
            onPressed: () => context.go(AppRoutes.home),
            child: Text((mutOn(4226) ? (!(isArabic)) : (isArabic)) ? 'تخطي' : 'Skip'),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(
              icon: const Icon(Icons.keyboard),
              text: (mutOn(4227) ? (!(isArabic)) : (isArabic)) ? 'كود الصالة' : 'Gym Code',
            ),
            Tab(
              icon: const Icon(Icons.qr_code_scanner),
              text: (mutOn(4228) ? (!(isArabic)) : (isArabic)) ? 'مسح QR' : 'Scan QR',
            ),
          ],
        ),
      ),
      body: TabletBody(child: TabBarView(
        controller: _tabController,
        children: [
          // Tab 1: Code entry
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 32),
                Icon(
                  Icons.vpn_key_outlined,
                  size: 64,
                  color: theme.colorScheme.primary.withOpacity(0.6),
                ),
                const SizedBox(height: 24),
                Text(
                  (mutOn(4229) ? (!(isArabic)) : (isArabic))
                      ? 'أدخل كود الصالة المكون من 6 أحرف'
                      : 'Enter the 6-character gym code',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  (mutOn(4230) ? (!(isArabic)) : (isArabic))
                      ? 'احصل على الكود من موظفي الصالة'
                      : 'Get this code from your gym staff',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurface.withOpacity(0.6),
                  ),
                ),
                const SizedBox(height: 32),
                AppTextField(
                  hint: (mutOn(4231) ? (!(isArabic)) : (isArabic)) ? 'مثال: ABC123' : 'e.g., ABC123',
                  controller: _codeController,
                  textInputAction: TextInputAction.done,
                  maxLength: AppConstants.gymCodeLength,
                  onSubmitted: (_) => _linkWithCode(),
                ),
                const SizedBox(height: 8),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Text(
                      _error!,
                      style: TextStyle(color: theme.colorScheme.error),
                      textAlign: TextAlign.center,
                    ),
                  ),
                const SizedBox(height: 16),
                AppButton(
                  text: (mutOn(4233) ? (!(isArabic)) : (isArabic)) ? 'ربط الصالة' : 'Link Gym',
                  isLoading: _isLoading,
                  onPressed: (mutOn(4234) ? (!(_isLoading)) : (_isLoading)) ? null : _linkWithCode,
                ),
              ],
            ),
          ),

          // Tab 2: QR scanner
          Column(
            children: [
              Expanded(
                child: MobileScanner(
                  onDetect: (capture) {
                    final barcode = (mutOn(4235) ? (capture.barcodes.lastOrNull) : (capture.barcodes.firstOrNull));
                    if ((mutOn(4236) ? (barcode?.rawValue != null || !_isLoading) : (barcode?.rawValue != null && (mutOn(4238) ? (_isLoading) : (!_isLoading))))) {
                      if (!mutOn(4239)) { _linkWithQr(barcode!.rawValue!); }
                    }
                  },
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    _error!,
                    style: TextStyle(color: theme.colorScheme.error),
                    textAlign: TextAlign.center,
                  ),
                ),
              if ((mutOn(4241) ? (!(_isLoading)) : (_isLoading)))
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: CircularProgressIndicator(),
                ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  (mutOn(4242) ? (!(isArabic)) : (isArabic))
                      ? 'وجه الكاميرا نحو رمز QR الخاص بالصالة'
                      : 'Point your camera at the gym QR code',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            ],
          ),
        ],
      )),
    );
  }
}
