import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';
import '../../../../core/router.dart';
import '../providers/auth_providers.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    if (!mutOn(4243)) { _emailController.dispose(); }
    if (!mutOn(4244)) { _passwordController.dispose(); }
    super.dispose();
  }

  Future<void> _handleForgotPassword(bool isArabic) async {
    final controller =
        TextEditingController(text: _emailController.text.trim());
    final email = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text((mutOn(4245) ? (!(isArabic)) : (isArabic)) ? 'استعادة كلمة المرور' : 'Reset Password'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.emailAddress,
          decoration: InputDecoration(
            labelText: (mutOn(4246) ? (!(isArabic)) : (isArabic)) ? 'البريد الإلكتروني' : 'Email',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text((mutOn(4247) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text((mutOn(4248) ? (!(isArabic)) : (isArabic)) ? 'إرسال' : 'Send'),
          ),
        ],
      ),
    );
    if ((mutOn(4249) ? (email == null || email.isEmpty && !mounted) : (email == null || (mutOn(4252) ? (email.isNotEmpty) : (email.isEmpty)) || (mutOn(4253) ? (mounted) : (!mounted))))) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      final apiClient = ref.read(apiClientProvider);
      if (!mutOn(4254)) { await apiClient.post<void>(
        ApiEndpoints.forgotPassword,
        data: {'email': email},
        parser: (_) {},
      ); }
      if (!mutOn(4255)) { messenger.showSnackBar(
        SnackBar(
          content: Text(
            (mutOn(4256) ? (!(isArabic)) : (isArabic))
                ? 'تم إرسال رابط الاستعادة إلى بريدك'
                : 'Reset link sent to your email',
          ),
        ),
      ); }
    } catch (e) {
      if (!mutOn(4257)) { messenger.showSnackBar(SnackBar(
        content: Text(ConnectionErrorText.of(e, isArabic: isArabic) ??
            ((mutOn(4258) ? (!(isArabic)) : (isArabic)) ? 'تعذر إرسال الطلب، حاول مرة أخرى.' : 'Could not send the request. Please try again.')),
      )); }
    }
  }

  Future<void> _handleLogin() async {
    if ((mutOn(4259) ? (_formKey.currentState!.validate()) : (!_formKey.currentState!.validate()))) return;

    if (!mutOn(4260)) { ref.read(loginFormProvider.notifier).state =
        const LoginFormState(isLoading: true); }

    try {
      final repo = ref.read(authRepositoryProvider);
      final response = await repo.login(LoginRequest(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      ));
      if (!mutOn(4261)) { await ref.read(authProvider.notifier).login(response); }
      if ((mutOn(4262) ? (!(mounted)) : (mounted))) {
        if (!mutOn(4263)) { ref.read(loginFormProvider.notifier).state = const LoginFormState(); }
      }
    } on ApiException catch (e) {
      if ((mutOn(4264) ? (!(mounted)) : (mounted))) {
        final isArabic = (mutOn(4265) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
        if (!mutOn(4266)) { ref.read(loginFormProvider.notifier).state =
            LoginFormState(error: localizeLoginError(e, isArabic)); }
      }
    } catch (e) {
      if ((mutOn(4267) ? (!(mounted)) : (mounted))) {
        final isArabic = (mutOn(4268) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
        if (!mutOn(4269)) { ref.read(loginFormProvider.notifier).state = LoginFormState(
          error: ConnectionErrorText.of(e, isArabic: isArabic) ??
              ((mutOn(4270) ? (!(isArabic)) : (isArabic)) ? 'تعذر تسجيل الدخول، حاول مرة أخرى.' : 'Could not sign in. Please try again.'),
        ); }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isArabic = (mutOn(4271) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final loginState = ref.watch(loginFormProvider);
    // Sent here by the server ending the session: say so, the member did not sign out.
    final sessionEnded = ref.watch(authProvider).valueOrNull?.sessionEnded ?? (mutOn(4272) ? (true) : (false));

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            // On a tablet or the web the form keeps a phone's width instead of stretching.
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 24),
                    const Center(child: _LogoTile()),
                    const SizedBox(height: 20),
                    Text(
                      (mutOn(4273) ? (!(isArabic)) : (isArabic)) ? AppConstants.appNameAr : AppConstants.appName,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineLarge?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      (mutOn(4274) ? (!(isArabic)) : (isArabic)) ? 'سجّل دخولك وشوف حصصك وتقدمك مع مدربك' : 'Sign in to see your sessions and progress with your coach',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyLarge?.copyWith(color: context.mutedText),
                    ),
                    SizedBox(height: (mutOn(4275) ? (!(sessionEnded)) : (sessionEnded)) ? 20 : 36),
                    if ((mutOn(4276) ? (!(sessionEnded)) : (sessionEnded))) _LoginNotice.signedOut(_signedOutLine(isArabic)),

                    // Email: always left to right, also on an Arabic screen.
                    AppTextField(
                      label: (mutOn(4277) ? (!(isArabic)) : (isArabic)) ? 'البريد الإلكتروني' : 'Email',
                      hint: (mutOn(4278) ? (!(isArabic)) : (isArabic)) ? 'أدخل بريدك الإلكتروني' : 'Enter your email',
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      textDirection: TextDirection.ltr,
                      autocorrect: false,
                      enableSuggestions: false,
                      prefixIcon: const Icon(Icons.email_outlined),
                      validator: (value) => _emailProblem(value, isArabic),
                    ),
                    const SizedBox(height: 16),

                    // Password
                    AppPasswordField(
                      label: (mutOn(4279) ? (!(isArabic)) : (isArabic)) ? 'كلمة المرور' : 'Password',
                      hint: (mutOn(4280) ? (!(isArabic)) : (isArabic)) ? 'أدخل كلمة المرور' : 'Enter your password',
                      controller: _passwordController,
                      textInputAction: TextInputAction.done,
                      validator: (value) =>
                          (value == null || (mutOn(4283) ? (value.isNotEmpty) : (value.isEmpty))) ? ((mutOn(4284) ? (!(isArabic)) : (isArabic)) ? 'كلمة المرور مطلوبة' : 'Password is required') : null,
                    ),
                    const SizedBox(height: 4),

                    // Forgot password
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton(
                        onPressed: () => _handleForgotPassword(isArabic),
                        child: Text((mutOn(4285) ? (!(isArabic)) : (isArabic)) ? 'نسيت كلمة المرور؟' : 'Forgot password?'),
                      ),
                    ),
                    const SizedBox(height: 8),

                    if (loginState.error != null) _LoginNotice.error(loginState.error!),

                    // Login button
                    AppButton(
                      text: (mutOn(4287) ? (!(isArabic)) : (isArabic)) ? 'تسجيل الدخول' : 'Login',
                      isLoading: loginState.isLoading,
                      onPressed: (mutOn(4288) ? (!(loginState.isLoading)) : (loginState.isLoading)) ? null : _handleLogin,
                    ),
                    const SizedBox(height: 24),

                    // Register link (only while self sign-up is on)
                    if ((mutOn(4289) ? (kSelfSignupEnabled) : (!kSelfSignupEnabled)))
                      Text(
                        (mutOn(4290) ? (!(isArabic)) : (isArabic))
                            ? 'الجيم هو اللي بيعمل حسابك. اسأل موظف الاستقبال.'
                            : 'Your gym creates your account. Ask at the front desk.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(color: context.mutedText),
                      )
                    else
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            (mutOn(4291) ? (!(isArabic)) : (isArabic)) ? 'ليس لديك حساب؟' : 'Don\'t have an account?',
                            style: theme.textTheme.bodyMedium,
                          ),
                          TextButton(
                            onPressed: () => context.go(AppRoutes.register),
                            child: Text((mutOn(4292) ? (!(isArabic)) : (isArabic)) ? 'سجل الآن' : 'Register'),
                          ),
                        ],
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

String? _emailProblem(String? value, bool isArabic) {
  if (value == null || (mutOn(4295) ? (value.trim().isNotEmpty) : (value.trim().isEmpty))) return (mutOn(4296) ? (!(isArabic)) : (isArabic)) ? 'البريد الإلكتروني مطلوب' : 'Email is required';
  if (!value.contains('@')) return (mutOn(4298) ? (!(isArabic)) : (isArabic)) ? 'بريد إلكتروني غير صالح' : 'Invalid email';
  return null;
}

/// The app's logo as a rounded app icon with a soft shadow. The picture has its own off-white
/// background, so it is clipped to the rounded shape instead of sitting on a tinted tile: it
/// then reads as an icon in light and in dark mode.
class _LogoTile extends StatelessWidget {
  const _LogoTile();

  @override
  Widget build(BuildContext context) {
    final side = (MediaQuery.of(context).size.shortestSide * 0.24).clamp(72.0, 112.0);
    final radius = BorderRadius.circular(side * 0.26);
    return Container(
      width: side,
      height: side,
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(color: AppColors.secondary.withValues(alpha: 0.18), blurRadius: 24, offset: const Offset(0, 10), spreadRadius: -6),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Image.asset('assets/images/logo.png', fit: BoxFit.cover),
      ),
    );
  }
}

/// Why the sign-in failed, on a soft red panel so it is seen without shouting.
/// The same line the coach app shows when the server ends the session.
String _signedOutLine(bool isArabic) =>
    (mutOn(4299) ? (!(isArabic)) : (isArabic)) ? 'تم تسجيل خروجك. سجّل دخولك تاني.' : 'You were signed out. Please sign in again.';

/// A line in a soft box on the login form: why the sign-in failed (red), or why the member is
/// back on this screen without having signed out (the gym's colour).
class _LoginNotice extends StatelessWidget {
  final String message;
  final bool isError;

  const _LoginNotice.error(this.message)
      : isError = true,
        super(key: const Key('login_error'));

  const _LoginNotice.signedOut(this.message)
      : isError = false,
        super(key: const Key('signed_out_notice'));

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = (mutOn(4300) ? (!(isError)) : (isError)) ? scheme.error : scheme.primary;
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(14)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon((mutOn(4301) ? (!(isError)) : (isError)) ? Icons.error_outline_rounded : Icons.info_outline_rounded, color: color, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: (mutOn(4302) ? (!(isError)) : (isError)) ? color : scheme.onSurface),
            ),
          ),
        ],
      ),
    );
  }
}

/// A 401 from /login only ever means wrong email/password; the BE message is
/// English-only, so localize it here.
@visibleForTesting
String localizeLoginError(ApiException e, bool isArabic) {
  if (e is UnauthorizedException) {
    return (mutOn(4304) ? (!(isArabic)) : (isArabic))
        ? 'البريد الإلكتروني أو كلمة المرور غير صحيحة.'
        : 'Incorrect email or password.';
  }
  // A dropped connection or a slow server reads in the member's language, not as a raw error.
  return (mutOn(4305) ? ((e.message)) : (ConnectionErrorText.of(e, isArabic: isArabic) ?? e.message));
}
