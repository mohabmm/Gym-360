import 'package:flutter/material.dart';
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

  bool get _isArabic => Localizations.localeOf(context).languageCode == 'ar';

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _linkWithCode() async {
    final code = _codeController.text.trim();
    if (code.length != AppConstants.gymCodeLength) {
      setState(() => _error = _isArabic
          ? 'الكود لازم يكون ${AppConstants.gymCodeLength} حروف أو أرقام'
          : 'The code has ${AppConstants.gymCodeLength} letters or digits');
      return;
    }

    await _linkGym(LinkGymRequest(gymCode: code));
  }

  Future<void> _linkGym(LinkGymRequest request) async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final repo = ref.read(authRepositoryProvider);
      await repo.linkGym(request);

      // Re-fetch profile to get gym memberships
      final profile = await repo.getProfile();
      await ref.read(authProvider.notifier).updateUser(profile);

      if (profile.gymMemberships?.isNotEmpty == true) {
        final gymId = profile.gymMemberships!.first.gymId;
        await ref.read(authProvider.notifier).setActiveGym(gymId);
      }

      if (mounted) context.go(AppRoutes.home);
    } catch (e) {
      if (mounted) setState(() => _error = authErrorText(e, isArabic: _isArabic));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isArabic = _isArabic;

    return Scaffold(
      appBar: AppBar(
        title: Text(isArabic ? 'ربط الصالة الرياضية' : 'Link Your Gym'),
        actions: [
          TextButton(
            onPressed: () => context.go(AppRoutes.home),
            child: Text(isArabic ? 'تخطي' : 'Skip'),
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
              isArabic
                  ? 'أدخل كود الصالة المكون من 6 أحرف'
                  : 'Enter the 6-character gym code',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              isArabic
                  ? 'احصل على الكود من موظفي الصالة'
                  : 'Get this code from your gym staff',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface.withOpacity(0.6),
              ),
            ),
            const SizedBox(height: 32),
            AppTextField(
              hint: isArabic ? 'مثال: ABC123' : 'e.g., ABC123',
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
              text: isArabic ? 'ربط الصالة' : 'Link Gym',
              isLoading: _isLoading,
              onPressed: _isLoading ? null : _linkWithCode,
            ),
          ],
        ),
      )),
    );
  }
}
