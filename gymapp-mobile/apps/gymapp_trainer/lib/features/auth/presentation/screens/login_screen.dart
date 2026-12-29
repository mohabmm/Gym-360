import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';
import '../../../../core/router.dart';

class _ForgotPasswordButton extends StatelessWidget {
  final bool isArabic;

  const _ForgotPasswordButton({required this.isArabic});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: TextButton(
          onPressed: () => _showForgotPasswordHelp(context, isArabic),
          child: Text(isArabic ? 'نسيت كلمة المرور؟' : 'Forgot your password?'),
        ),
      );
}

/// The desk makes a coach's new password from the coach's page in the staff app or site.
Future<void> _showForgotPasswordHelp(BuildContext context, bool isArabic) => showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(isArabic ? 'نسيت كلمة المرور؟' : 'Forgot your password?'),
        content: Text(isArabic
            ? 'اطلب من استقبال الجيم كلمة مرور جديدة، بيعملوها من صفحتك عندهم.'
            : 'Ask reception at your gym for a new password: they make one from your page.'),
        actions: [
          FilledButton(onPressed: () => Navigator.pop(dialog), child: Text(isArabic ? 'تمام' : 'OK')),
        ],
      ),
    );

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validateInView()) return;

    final isArabic =
        Localizations.localeOf(context).languageCode == 'ar';

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final password = _passwordController.text;
      final auth = ref.read(authProvider.notifier);
      await signInKeepingPassword(ref, password, () => auth.login(_emailController.text.trim(), password));
    } on ApiException catch (e) {
      if (mounted) setState(() => _errorMessage = _localizeApiError(e, isArabic));
    } catch (e) {
      if (mounted) setState(() => _errorMessage = _failed(e, isArabic));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _localizeApiError(ApiException e, bool isArabic) {
    // A 401 from /login only ever means wrong email/password; the BE message
    // is English-only, so localize it here.
    if (e is UnauthorizedException) {
      return isArabic
          ? 'البريد الإلكتروني أو كلمة المرور غير صحيحة.'
          : 'Incorrect email or password.';
    }
    if (SignInRefusal.of(e, isArabic: isArabic) case final reason?) return reason;
    switch (e.errorCode) {
      case 'ROLE_TRAINEE_NOT_ALLOWED':
        return isArabic
            ? 'هذا الحساب حساب متدرب. الرجاء تسجيل الدخول من تطبيق المتدرب.'
            : 'This is a trainee account. Please sign in from the Trainee app.';
      case 'ROLE_NOT_ALLOWED':
        return isArabic
            ? 'هذا التطبيق مخصص للمدربين فقط. الحساب المستخدم ليس حساب مدرب.'
            : 'This app is for trainers only. The account you used is not a trainer account.';
      default:
        return _failed(e, isArabic);
    }
  }

  /// Slow or unreachable server, or anything unexpected: short, in the coach's language, with
  /// no host name, exception text or English server line on an Arabic screen.
  static String _failed(Object e, bool isArabic) =>
      failureText(e, isArabic: isArabic, ar: 'ما قدرناش نسجّل دخولك. جرّب تاني.', en: 'Could not sign you in. Try again.');

  static String _signedOutNotice(bool isArabic) =>
      isArabic ? 'تم تسجيل خروجك. سجّل دخولك تاني.' : 'You were signed out. Please sign in again.';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isArabic =
        Localizations.localeOf(context).languageCode == 'ar';
    // Sent here by the server ending the session: say so, the coach did not sign out.
    final notice = _errorMessage ?? (ref.watch(authProvider).sessionEnded ? _signedOutNotice(isArabic) : null);

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Center(
            // Same width limit as the member and reception logins: on a tablet the
            // fields stay a phone-wide column.
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 60),
                // Logo and title
                Image.asset(
                  'assets/images/logo.png',
                  width: MediaQuery.of(context).size.shortestSide * 0.22,
                  height: MediaQuery.of(context).size.shortestSide * 0.22,
                  fit: BoxFit.contain,
                ),
                const SizedBox(height: 16),
                Text(
                  isArabic ? 'تطبيق المدرب' : 'Trainer App',
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  isArabic
                      ? 'سجّل دخولك لإدارة عملائك وحصصهم'
                      : 'Sign in to manage your clients and sessions',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurface.withOpacity(0.6),
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 48),

                // Error message
                if (notice != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.error.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline,
                            color: AppColors.error, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            notice,
                            style: const TextStyle(color: AppColors.error),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // Email field
                AppTextField(
                  label: isArabic ? 'البريد الإلكتروني' : 'Email',
                  hint: isArabic ? 'أدخل بريدك الإلكتروني' : 'Enter your email',
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  prefixIcon: const Icon(Icons.email_outlined),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return isArabic
                          ? 'البريد الإلكتروني مطلوب'
                          : 'Email is required';
                    }
                    if (Validators.email(value) != null) {
                      return isArabic
                          ? 'بريد إلكتروني غير صالح'
                          : 'Invalid email address';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // Password field
                AppPasswordField(
                  label: isArabic ? 'كلمة المرور' : 'Password',
                  hint: isArabic ? 'أدخل كلمة المرور' : 'Enter your password',
                  controller: _passwordController,
                  textInputAction: TextInputAction.done,
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return isArabic
                          ? 'كلمة المرور مطلوبة'
                          : 'Password is required';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 24),

                // Login button
                AppButton(
                  text: isArabic ? 'تسجيل الدخول' : 'Sign In',
                  onPressed: _isLoading ? null : _login,
                  isLoading: _isLoading,
                ),
                _ForgotPasswordButton(isArabic: isArabic),

                // Register link
                // Wrap: with large text on a narrow phone the question and the link do not fit
                // one line.
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      isArabic ? 'ليس لديك حساب؟' : "Don't have an account?",
                      style: theme.textTheme.bodyMedium,
                    ),
                    TextButton(
                      onPressed: () => context.push(AppRoutes.register),
                      child: Text(
                        isArabic ? 'سجّل الآن' : 'Register',
                      ),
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
