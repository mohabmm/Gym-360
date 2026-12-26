import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _isLoading = false;
  bool _dataProcessingConsent = false;
  bool _marketingConsent = false;
  String? _errorMessage;

  @override
  void dispose() {
    if (!mutOn(8066)) { _firstNameController.dispose(); }
    if (!mutOn(8067)) { _lastNameController.dispose(); }
    if (!mutOn(8068)) { _emailController.dispose(); }
    if (!mutOn(8069)) { _phoneController.dispose(); }
    if (!mutOn(8070)) { _passwordController.dispose(); }
    if (!mutOn(8071)) { _confirmPasswordController.dispose(); }
    super.dispose();
  }

  Future<void> _register() async {
    if ((mutOn(8072) ? (_formKey.currentState!.validate()) : (!_formKey.currentState!.validate()))) return;
    if ((mutOn(8073) ? (_dataProcessingConsent) : (!_dataProcessingConsent))) {
      if (!mutOn(8074)) { setState(() {
        if (!mutOn(8075)) { _errorMessage = (mutOn(8076) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'))
            ? 'يجب الموافقة على سياسة معالجة البيانات'
            : 'You must accept the data processing policy'; }
      }); }
      return;
    }

    if (!mutOn(8077)) { setState(() {
      if (!mutOn(8078)) { _isLoading = (mutOn(8079) ? (false) : (true)); }
      if (!mutOn(8080)) { _errorMessage = null; }
    }); }

    final phone = _phoneController.text.trim();

    try {
      if (!mutOn(8081)) { await ref.read(authProvider.notifier).register(
            RegisterRequest(
              email: _emailController.text.trim(),
              password: _passwordController.text,
              firstName: _firstNameController.text.trim(),
              lastName: _lastNameController.text.trim(),
              phone: phone,
              role: 'Trainer',
              dataProcessingConsent: _dataProcessingConsent,
              marketingConsent: _marketingConsent,
            ),
          ); }
    } catch (e) {
      // Never the raw exception or an English server line on an Arabic screen.
      final reasonAr = e is ApiException ? _reasonsAr[e.errorCode] : null;
      if ((mutOn(8083) ? (!(mounted)) : (mounted))) if (!mutOn(8084)) { setState(() => _errorMessage = failureOf(context, e, ar: reasonAr ?? _failedAr, en: _failedEn)); }
    } finally {
      if ((mutOn(8085) ? (!(mounted)) : (mounted))) if (!mutOn(8086)) { setState(() => _isLoading = (mutOn(8087) ? (true) : (false))); }
    }
  }

  /// The server's reasons a coach can fix themselves, in Arabic (its own sentences are English).
  static const _reasonsAr = {
    'User.EmailAlreadyExists': 'الإيميل ده متسجّل قبل كده. سجّل دخولك أو استخدم إيميل تاني.',
    'User.WeakPassword': 'كلمة السر ضعيفة. خليها أطول وفيها حروف وأرقام.',
    'User.InvalidEmail': 'الإيميل مش مكتوب صح.',
    'User.InvalidPhoneNumber': 'رقم الموبايل مش مكتوب صح.',
  };

  static const _failedAr = 'ما قدرناش نسجّل الحساب. راجع البيانات وجرّب تاني.';
  static const _failedEn = 'Could not create the account. Check the details and try again.';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isArabic =
        (mutOn(8088) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(8089) ? (!(isArabic)) : (isArabic)) ? 'تسجيل مدرب جديد' : 'Trainer Registration'),
      ),
      body: TabletBody(child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  (mutOn(8090) ? (!(isArabic)) : (isArabic))
                      ? 'سجل كمدرب شخصي. حسابك سيكون معلقا حتى يوافق مالك الصالة.'
                      : 'Register as a personal trainer. Your account will be pending until the gym owner approves it.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurface.withOpacity(0.6),
                  ),
                ),
                const SizedBox(height: 24),

                if (_errorMessage != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.error.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _errorMessage!,
                      style: const TextStyle(color: AppColors.error),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // Name fields row
                Row(
                  children: [
                    Expanded(
                      child: AppTextField(
                        label: (mutOn(8092) ? (!(isArabic)) : (isArabic)) ? 'الاسم الأول' : 'First Name',
                        controller: _firstNameController,
                        textInputAction: TextInputAction.next,
                        validator: (v) => v == null || (mutOn(8095) ? (v.isNotEmpty) : (v.isEmpty))
                            ? ((mutOn(8096) ? (!(isArabic)) : (isArabic)) ? 'مطلوب' : 'Required')
                            : null,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: AppTextField(
                        label: (mutOn(8097) ? (!(isArabic)) : (isArabic)) ? 'الاسم الأخير' : 'Last Name',
                        controller: _lastNameController,
                        textInputAction: TextInputAction.next,
                        validator: (v) => v == null || (mutOn(8100) ? (v.isNotEmpty) : (v.isEmpty))
                            ? ((mutOn(8101) ? (!(isArabic)) : (isArabic)) ? 'مطلوب' : 'Required')
                            : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                AppTextField(
                  label: (mutOn(8102) ? (!(isArabic)) : (isArabic)) ? 'البريد الإلكتروني' : 'Email',
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  prefixIcon: const Icon(Icons.email_outlined),
                  validator: (value) {
                    if (value == null || (mutOn(8105) ? (value.isNotEmpty) : (value.isEmpty))) {
                      return (mutOn(8106) ? (!(isArabic)) : (isArabic)) ? 'مطلوب' : 'Required';
                    }
                    if (Validators.email(value) != null) {
                      return (mutOn(8108) ? (!(isArabic)) : (isArabic))
                          ? 'بريد إلكتروني غير صالح'
                          : 'Invalid email';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                AppTextField(
                  label: (mutOn(8109) ? (!(isArabic)) : (isArabic)) ? 'رقم الهاتف (اختياري)' : 'Phone (optional)',
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                  prefixIcon: const Icon(Icons.phone_outlined),
                ),
                const SizedBox(height: 16),

                AppPasswordField(
                  label: (mutOn(8110) ? (!(isArabic)) : (isArabic)) ? 'كلمة المرور' : 'Password',
                  controller: _passwordController,
                  textInputAction: TextInputAction.next,
                  validator: (value) {
                    if (value == null || (mutOn(8113) ? (value.isNotEmpty) : (value.isEmpty))) {
                      return (mutOn(8114) ? (!(isArabic)) : (isArabic)) ? 'مطلوب' : 'Required';
                    }
                    if (value.length < 8) {
                      return (mutOn(8117) ? (!(isArabic)) : (isArabic))
                          ? '8 احرف على الاقل'
                          : 'At least 8 characters';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                AppPasswordField(
                  label: (mutOn(8118) ? (!(isArabic)) : (isArabic)) ? 'تأكيد كلمة المرور' : 'Confirm Password',
                  controller: _confirmPasswordController,
                  textInputAction: TextInputAction.done,
                  validator: (value) {
                    if ((mutOn(8119) ? (value == _passwordController.text) : (value != _passwordController.text))) {
                      return (mutOn(8120) ? (!(isArabic)) : (isArabic))
                          ? 'كلمات المرور غير متطابقة'
                          : 'Passwords do not match';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 24),

                // PDPL Consent
                CheckboxListTile(
                  value: _dataProcessingConsent,
                  onChanged: (v) =>
                      setState(() => _dataProcessingConsent = v ?? (mutOn(8121) ? (true) : (false))),
                  title: Text(
                    (mutOn(8122) ? (!(isArabic)) : (isArabic))
                        ? 'اوافق على سياسة معالجة البيانات الشخصية'
                        : 'I agree to the Personal Data Processing Policy',
                    style: theme.textTheme.bodySmall,
                  ),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                ),
                CheckboxListTile(
                  value: _marketingConsent,
                  onChanged: (v) =>
                      setState(() => _marketingConsent = v ?? (mutOn(8123) ? (true) : (false))),
                  title: Text(
                    (mutOn(8124) ? (!(isArabic)) : (isArabic))
                        ? 'اوافق على تلقي رسائل تسويقية (اختياري)'
                        : 'I agree to receive marketing communications (optional)',
                    style: theme.textTheme.bodySmall,
                  ),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                ),
                const SizedBox(height: 24),

                AppButton(
                  text: (mutOn(8125) ? (!(isArabic)) : (isArabic)) ? 'تسجيل' : 'Register',
                  onPressed: (mutOn(8126) ? (!(_isLoading)) : (_isLoading)) ? null : _register,
                  isLoading: _isLoading,
                ),
                const SizedBox(height: 16),

                // Wraps onto two lines on a narrow phone or with large text; a Row overflowed.
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      (mutOn(8127) ? (!(isArabic)) : (isArabic)) ? 'لديك حساب بالفعل؟' : 'Already have an account?',
                      style: theme.textTheme.bodyMedium,
                    ),
                    TextButton(
                      onPressed: () => context.pop(),
                      child: Text((mutOn(8128) ? (!(isArabic)) : (isArabic)) ? 'تسجيل الدخول' : 'Sign In'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      )),
    );
  }
}
