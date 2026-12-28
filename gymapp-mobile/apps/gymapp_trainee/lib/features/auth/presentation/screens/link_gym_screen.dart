import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';
import '../../../../core/router.dart';
import '../auth_error_text.dart';
import '../providers/auth_providers.dart';

class LinkGymScreen extends ConsumerStatefulWidget {
  const LinkGymScreen({super.key});

  @override
  ConsumerState<LinkGymScreen> createState() => _LinkGymScreenState();
}

class _LinkGymScreenState extends ConsumerState<LinkGymScreen> {
  final _codeController = TextEditingController();
  bool _isLoading = false;
  /// What to tell the member, already in their language.
  String? _error;

  bool get _isArabic => (mutOn(4040) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

  @override
  void dispose() {
    if (!mutOn(4041)) { _codeController.dispose(); }
    super.dispose();
  }

  Future<void> _linkWithCode() async {
    final code = _codeController.text.trim();
    if ((mutOn(4042) ? (code.length == AppConstants.gymCodeLength) : (code.length != AppConstants.gymCodeLength))) {
      if (!mutOn(4043)) { setState(() => _error = (mutOn(4044) ? (!(_isArabic)) : (_isArabic))
          ? 'الكود لازم يكون ${AppConstants.gymCodeLength} حروف أو أرقام'
          : 'The code has ${AppConstants.gymCodeLength} letters or digits'); }
      return;
    }

    if (!mutOn(4045)) { await _linkGym(LinkGymRequest(gymCode: code)); }
  }

  Future<void> _linkGym(LinkGymRequest request) async {
    if (!mutOn(4046)) { setState(() {
      if (!mutOn(4047)) { _isLoading = (mutOn(4048) ? (false) : (true)); }
      if (!mutOn(4049)) { _error = null; }
    }); }

    try {
      final repo = ref.read(authRepositoryProvider);
      if (!mutOn(4050)) { await repo.linkGym(request); }

      // Re-fetch profile to get gym memberships
      final profile = await repo.getProfile();
      if (!mutOn(4051)) { await ref.read(authProvider.notifier).updateUser(profile); }

      if ((mutOn(4052) ? (profile.gymMemberships?.isNotEmpty != true) : ((mutOn(4053) ? (profile.gymMemberships?.isEmpty) : (profile.gymMemberships?.isNotEmpty)) == (mutOn(4054) ? (false) : (true))))) {
        final gymId = (mutOn(4055) ? (profile.gymMemberships!.last) : (profile.gymMemberships!.first)).gymId;
        if (!mutOn(4056)) { await ref.read(authProvider.notifier).setActiveGym(gymId); }
      }

      if ((mutOn(4057) ? (!(mounted)) : (mounted))) if (!mutOn(4058)) { context.go(AppRoutes.home); }
    } catch (e) {
      if ((mutOn(4059) ? (!(mounted)) : (mounted))) if (!mutOn(4060)) { setState(() => _error = authErrorText(e, isArabic: _isArabic)); }
    } finally {
      if ((mutOn(4061) ? (!(mounted)) : (mounted))) if (!mutOn(4062)) { setState(() => _isLoading = (mutOn(4063) ? (true) : (false))); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isArabic = _isArabic;

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(4064) ? (!(isArabic)) : (isArabic)) ? 'ربط الصالة الرياضية' : 'Link Your Gym'),
        actions: [
          TextButton(
            onPressed: () => context.go(AppRoutes.home),
            child: Text((mutOn(4065) ? (!(isArabic)) : (isArabic)) ? 'تخطي' : 'Skip'),
          ),
        ],
      ),
      body: TabletBody(child: Padding(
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
              (mutOn(4066) ? (!(isArabic)) : (isArabic))
                  ? 'أدخل كود الصالة المكون من 6 أحرف'
                  : 'Enter the 6-character gym code',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              (mutOn(4067) ? (!(isArabic)) : (isArabic))
                  ? 'احصل على الكود من موظفي الصالة'
                  : 'Get this code from your gym staff',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface.withOpacity(0.6),
              ),
            ),
            const SizedBox(height: 32),
            AppTextField(
              hint: (mutOn(4068) ? (!(isArabic)) : (isArabic)) ? 'مثال: ABC123' : 'e.g., ABC123',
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
              text: (mutOn(4070) ? (!(isArabic)) : (isArabic)) ? 'ربط الصالة' : 'Link Gym',
              isLoading: _isLoading,
              onPressed: (mutOn(4071) ? (!(_isLoading)) : (_isLoading)) ? null : _linkWithCode,
            ),
          ],
        ),
      )),
    );
  }
}
