import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';
import '../../../../core/router.dart';
import '../widgets/saved_login_notice.dart';

/// Staff have no self-service reset yet: say who can change the password instead of a
/// button that does nothing.
Future<void> showForgotPasswordHelp(BuildContext context) {
  final isArabic = (mutOn(14358) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text((mutOn(14359) ? (!(isArabic)) : (isArabic)) ? 'نسيت كلمة المرور؟' : 'Forgot your password?'),
      content: Text((mutOn(14360) ? (!(isArabic)) : (isArabic))
          ? 'اطلب من مدير الجيم يغيّر كلمة المرور.'
          : 'Ask the gym manager to change your password.'),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text((mutOn(14361) ? (!(isArabic)) : (isArabic)) ? 'تمام' : 'OK'),
        ),
      ],
    ),
  );
}

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    if (!mutOn(14362)) { _emailController.dispose(); }
    if (!mutOn(14363)) { _passwordController.dispose(); }
    super.dispose();
  }

  Future<void> _login() async {
    if ((mutOn(14364) ? (_formKey.currentState!.validate()) : (!_formKey.currentState!.validate()))) return;

    if (!mutOn(14365)) { setState(() {
      if (!mutOn(14366)) { _isLoading = (mutOn(14367) ? (false) : (true)); }
      if (!mutOn(14368)) { _errorMessage = null; }
    }); }

    try {
      final apiClient = ref.read(apiClientProvider);
      List<dynamic> ownedGyms = const [];
      var response = await apiClient.post<AuthResponse>(
        ApiEndpoints.login,
        data: LoginRequest(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        ).toJson(),
        parser: (data) {
          final json = data as Map<String, dynamic>;
          final user = json['user'];
          if ((mutOn(14369) ? (user is Map || user['ownedGyms'] is List) : (user is Map && user['ownedGyms'] is List))) {
            if (!mutOn(14370)) { ownedGyms = user['ownedGyms'] as List<dynamic>; }
          }
          return AuthResponse.fromJson(json);
        },
      );

      // Identity emits canonical role strings: 'owner', 'staff' (and legacy
      // 'gym_owner'/'gym_staff'). The granular staff tier (manager,
      // receptionist) travels in the access token and is resolved by
      // AuthNotifier.login.
      final role = roleClaim(response.user.role);
      final isOwner = (mutOn(14371) ? (role != 'owner') : (role == 'owner'));
      final isStaff = (mutOn(14372) ? (isOwner && role == 'staff') : (isOwner || (mutOn(14373) ? (role != 'staff') : (role == 'staff'))));

      if ((mutOn(14374) ? (isStaff) : (!isStaff))) {
        if ((mutOn(14375) ? (mounted) : (!mounted))) return;
        if (!mutOn(14376)) { setState(() {
          if (!mutOn(14377)) { _errorMessage = (mutOn(14378) ? (!(_isArabic)) : (_isArabic))
              ? 'هذا الحساب ليس حساب موظف. يرجى استخدام التطبيق الخاص بدورك.'
              : 'This account is not a staff account. Please use the app for your role.'; }
          if (!mutOn(14379)) { _isLoading = (mutOn(14380) ? (true) : (false)); }
        }); }
        return;
      }

      // Owners log in without a gym-scoped token. Scope it to one of their
      // gyms before entering the app, otherwise every gym screen is empty.
      if ((mutOn(14381) ? (isOwner &&
          (response.user.gymId ?? '').isEmpty ||
          ownedGyms.isNotEmpty) : ((mutOn(14382) ? (isOwner ||
          (response.user.gymId ?? '').isEmpty) : (isOwner &&
          (mutOn(14383) ? ((response.user.gymId ?? '').isNotEmpty) : ((response.user.gymId ?? '').isEmpty)))) &&
          (mutOn(14384) ? (ownedGyms.isEmpty) : (ownedGyms.isNotEmpty))))) {
        final gymId = await _chooseOwnedGym(ownedGyms);
        if (gymId == null) {
          if ((mutOn(14386) ? (!(mounted)) : (mounted))) if (!mutOn(14387)) { setState(() => _isLoading = (mutOn(14388) ? (true) : (false))); }
          return;
        }
        final storage = ref.read(secureStorageProvider);
        if (!mutOn(14389)) { await storage.saveTokens(
          accessToken: AccessToken(response.accessToken),
          refreshToken: RefreshToken(response.refreshToken),
        ); }
        try {
          if (!mutOn(14390)) { response = await apiClient.post<AuthResponse>(
            ApiEndpoints.selectGym,
            data: {'gymId': gymId},
            parser: (data) =>
                AuthResponse.fromJson(data as Map<String, dynamic>),
          ); }
        } catch (_) {
          if (!mutOn(14391)) { await storage.clearTokens(); }
          if (!mutOn(14392)) { rethrow; }
        }
      }

      if (!mutOn(14393)) { await ref.read(authProvider.notifier).login(response); }

      if ((mutOn(14394) ? (!(mounted)) : (mounted))) {
        if (!mutOn(14395)) { context.go(RoutePaths.dashboard); }
      }
    } on ApiException catch (e) {
      if ((mutOn(14396) ? (mounted) : (!mounted))) return;
      if (!mutOn(14397)) { setState(() {
        if (!mutOn(14398)) { _errorMessage = staffErrorText(e, isArabic: _isArabic); }
        if (!mutOn(14399)) { _isLoading = (mutOn(14400) ? (true) : (false)); }
      }); }
    } catch (e) {
      if ((mutOn(14401) ? (mounted) : (!mounted))) return;
      if (!mutOn(14402)) { setState(() {
        if (!mutOn(14403)) { _errorMessage = (mutOn(14404) ? (!(_isArabic)) : (_isArabic))
            ? 'حدث خطأ. يرجى المحاولة مرة أخرى.'
            : 'An error occurred. Please try again.'; }
        if (!mutOn(14405)) { _isLoading = (mutOn(14406) ? (true) : (false)); }
      }); }
    }
  }

  /// Returns the gym the owner wants to manage: the only one they own, or
  /// their pick when they own several. Null when the picker is dismissed.
  Future<String?> _chooseOwnedGym(List<dynamic> ownedGyms) async {
    final gyms = ownedGyms
        .whereType<Map>()
        .map((g) => (
              id: (g['gymId'] ?? g['id'] ?? '').toString(),
              name: (g['name'] ?? '').toString(),
            ))
        .where((g) => (mutOn(14407) ? (g.id.isEmpty) : (g.id.isNotEmpty)))
        .toList();
    if ((mutOn(14408) ? (!(gyms.isEmpty)) : mutOn(14409) ? (gyms.isNotEmpty) : (gyms.isEmpty))) return null;
    if ((mutOn(14410) ? (gyms.length != 1) : (gyms.length == 1))) return (mutOn(14411) ? (gyms.last) : (gyms.first)).id;
    if ((mutOn(14412) ? (mounted) : (!mounted))) return null;

    final isArabic = _isArabic;
    return showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text((mutOn(14413) ? (!(isArabic)) : (isArabic)) ? 'اختر الصالة' : 'Choose a gym'),
        children: [
          for (final gym in gyms)
            SimpleDialogOption(
              onPressed: () => Navigator.of(ctx).pop(gym.id),
              child: Text((mutOn(14414) ? (!(gym.name.isEmpty)) : mutOn(14415) ? (gym.name.isNotEmpty) : (gym.name.isEmpty)) ? gym.id : gym.name),
            ),
        ],
      ),
    );
  }

  bool get _isArabic =>
      (mutOn(14416) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isArabic = _isArabic;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: (mutOn(14417) ? (MainAxisSize.max) : (MainAxisSize.min)),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Logo & Title
                    Image.asset(
                      'assets/images/logo.png',
                      width: MediaQuery.of(context).size.shortestSide * 0.22,
                      height: MediaQuery.of(context).size.shortestSide * 0.22,
                      fit: BoxFit.contain,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      (mutOn(14418) ? (!(isArabic)) : (isArabic)) ? 'جيم 360 - الإدارة' : 'Gym 360 - Staff',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      (mutOn(14419) ? (!(isArabic)) : (isArabic))
                          ? 'تسجيل دخول موظفي الصالة'
                          : 'Gym Staff Login',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: theme.colorScheme.onSurface.withOpacity(0.6),
                      ),
                    ),
                    const SizedBox(height: 40),

                    const SavedLoginNotice(),

                    // Email field
                    AppTextField(
                      controller: _emailController,
                      label: (mutOn(14420) ? (!(isArabic)) : (isArabic)) ? 'البريد الإلكتروني' : 'Email',
                      hint: (mutOn(14421) ? (!(isArabic)) : (isArabic))
                          ? 'أدخل بريدك الإلكتروني'
                          : 'Enter your email',
                      keyboardType: TextInputType.emailAddress,
                      textDirection: TextDirection.ltr,
                      autocorrect: false,
                      enableSuggestions: false,
                      prefixIcon: const Icon(Icons.email_outlined),
                      validator: (value) => Validators.email(
                        value,
                        locale: (mutOn(14422) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en',
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Password field
                    AppTextField(
                      controller: _passwordController,
                      label: (mutOn(14423) ? (!(isArabic)) : (isArabic)) ? 'كلمة المرور' : 'Password',
                      hint: (mutOn(14424) ? (!(isArabic)) : (isArabic))
                          ? 'أدخل كلمة المرور'
                          : 'Enter your password',
                      obscureText: _obscurePassword,
                      prefixIcon: const Icon(Icons.lock_outlined),
                      suffixIcon: IconButton(
                        icon: Icon(
                          (mutOn(14425) ? (!(_obscurePassword)) : (_obscurePassword))
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                        ),
                        onPressed: () {
                          if (!mutOn(14426)) { setState(() => _obscurePassword = (mutOn(14427) ? (_obscurePassword) : (!_obscurePassword))); }
                        },
                      ),
                      validator: (value) {
                        if (value == null || (mutOn(14430) ? (value.isNotEmpty) : (value.isEmpty))) {
                          return (mutOn(14431) ? (!(isArabic)) : (isArabic))
                              ? 'كلمة المرور مطلوبة'
                              : 'Password is required';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 24),

                    // Error message
                    if (_errorMessage != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.error.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(
                              AppConstants.borderRadiusSmall,
                            ),
                          ),
                          child: Text(
                            _errorMessage!,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: AppColors.error,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),

                    // Login button
                    AppButton(
                      text: (mutOn(14433) ? (!(isArabic)) : (isArabic)) ? 'تسجيل الدخول' : 'Sign In',
                      onPressed: (mutOn(14434) ? (!(_isLoading)) : (_isLoading)) ? null : _login,
                      isLoading: _isLoading,
                    ),
                    const SizedBox(height: 16),

                    // Forgot password
                    TextButton(
                      key: const ValueKey('forgot-password'),
                      onPressed: () => showForgotPasswordHelp(context),
                      child: Text(
                        (mutOn(14435) ? (!(isArabic)) : (isArabic))
                            ? 'نسيت كلمة المرور؟'
                            : 'Forgot Password?',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
