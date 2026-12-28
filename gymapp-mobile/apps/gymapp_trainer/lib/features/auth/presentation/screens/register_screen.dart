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
    if (!mutOn(7900)) { _firstNameController.dispose(); }
    if (!mutOn(7901)) { _lastNameController.dispose(); }
    if (!mutOn(7902)) { _emailController.dispose(); }
    if (!mutOn(7903)) { _phoneController.dispose(); }
    if (!mutOn(7904)) { _passwordController.dispose(); }
    if (!mutOn(7905)) { _confirmPasswordController.dispose(); }
    super.dispose();
  }

  Future<void> _register() async {
    if ((mutOn(7906) ? (_formKey.currentState!.validate()) : (!_formKey.currentState!.validate()))) return;
    if ((mutOn(7907) ? (_dataProcessingConsent) : (!_dataProcessingConsent))) {
      if (!mutOn(7908)) { setState(() {
        if (!mutOn(7909)) { _errorMessage = (mutOn(7910) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'))
            ? 'يجب الموافقة على سياسة معالجة البيانات'
            : 'You must accept the data processing policy'; }
      }); }
      return;
    }

    if (!mutOn(7911)) { setState(() {
      if (!mutOn(7912)) { _isLoading = (mutOn(7913) ? (false) : (true)); }
      if (!mutOn(7914)) { _errorMessage = null; }
    }); }

    final phone = _phoneController.text.trim();

    try {
      if (!mutOn(7915)) { await ref.read(authProvider.notifier).register(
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
      if ((mutOn(7917) ? (!(mounted)) : (mounted))) if (!mutOn(7918)) { setState(() => _errorMessage = failureOf(context, e, ar: reasonAr ?? _failedAr, en: _failedEn)); }
    } finally {
      if ((mutOn(7919) ? (!(mounted)) : (mounted))) if (!mutOn(7920)) { setState(() => _isLoading = (mutOn(7921) ? (true) : (false))); }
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
        (mutOn(7922) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(7923) ? (!(isArabic)) : (isArabic)) ? 'تسجيل مدرب جديد' : 'Trainer Registration'),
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
                  (mutOn(7924) ? (!(isArabic)) : (isArabic))
                      ? 'سجل كمدرب شخصي. حسابك سيكون معلقا حتى يوافق مالك الصالة.'
                      : 'Register as a personal trainer. Your account will be pending until the gym owner approves it.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurface.withOpacity(0.6),
                  ),
                ),
                const SizedBox(height: 24),

                // Name fields row
                Row(
                  children: [
                    Expanded(
                      child: AppTextField(
                        label: (mutOn(7925) ? (!(isArabic)) : (isArabic)) ? 'الاسم الأول' : 'First Name',
                        controller: _firstNameController,
                        textInputAction: TextInputAction.next,
                        validator: (v) => v == null || (mutOn(7928) ? (v.isNotEmpty) : (v.isEmpty))
                            ? ((mutOn(7929) ? (!(isArabic)) : (isArabic)) ? 'مطلوب' : 'Required')
                            : null,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: AppTextField(
                        label: (mutOn(7930) ? (!(isArabic)) : (isArabic)) ? 'الاسم الأخير' : 'Last Name',
                        controller: _lastNameController,
                        textInputAction: TextInputAction.next,
                        validator: (v) => v == null || (mutOn(7933) ? (v.isNotEmpty) : (v.isEmpty))
                            ? ((mutOn(7934) ? (!(isArabic)) : (isArabic)) ? 'مطلوب' : 'Required')
                            : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                AppTextField(
                  label: (mutOn(7935) ? (!(isArabic)) : (isArabic)) ? 'البريد الإلكتروني' : 'Email',
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  prefixIcon: const Icon(Icons.email_outlined),
                  validator: (value) {
                    if (value == null || (mutOn(7938) ? (value.isNotEmpty) : (value.isEmpty))) {
                      return (mutOn(7939) ? (!(isArabic)) : (isArabic)) ? 'مطلوب' : 'Required';
                    }
                    if (Validators.email(value) != null) {
                      return (mutOn(7941) ? (!(isArabic)) : (isArabic))
                          ? 'بريد إلكتروني غير صالح'
                          : 'Invalid email';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                AppTextField(
                  label: (mutOn(7942) ? (!(isArabic)) : (isArabic)) ? 'رقم الهاتف (اختياري)' : 'Phone (optional)',
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                  prefixIcon: const Icon(Icons.phone_outlined),
                ),
                const SizedBox(height: 16),

                AppPasswordField(
                  label: (mutOn(7943) ? (!(isArabic)) : (isArabic)) ? 'كلمة المرور' : 'Password',
                  controller: _passwordController,
                  textInputAction: TextInputAction.next,
                  validator: (value) {
                    if (value == null || (mutOn(7946) ? (value.isNotEmpty) : (value.isEmpty))) {
                      return (mutOn(7947) ? (!(isArabic)) : (isArabic)) ? 'مطلوب' : 'Required';
                    }
                    if (value.length < 8) {
                      return (mutOn(7950) ? (!(isArabic)) : (isArabic))
                          ? '8 احرف على الاقل'
                          : 'At least 8 characters';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                AppPasswordField(
                  label: (mutOn(7951) ? (!(isArabic)) : (isArabic)) ? 'تأكيد كلمة المرور' : 'Confirm Password',
                  controller: _confirmPasswordController,
                  textInputAction: TextInputAction.done,
                  validator: (value) {
                    if ((mutOn(7952) ? (value == _passwordController.text) : (value != _passwordController.text))) {
                      return (mutOn(7953) ? (!(isArabic)) : (isArabic))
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
                      setState(() => _dataProcessingConsent = v ?? (mutOn(7954) ? (true) : (false))),
                  title: Text(
                    (mutOn(7955) ? (!(isArabic)) : (isArabic))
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
                      setState(() => _marketingConsent = v ?? (mutOn(7956) ? (true) : (false))),
                  title: Text(
                    (mutOn(7957) ? (!(isArabic)) : (isArabic))
                        ? 'اوافق على تلقي رسائل تسويقية (اختياري)'
                        : 'I agree to receive marketing communications (optional)',
                    style: theme.textTheme.bodySmall,
                  ),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                ),
                const SizedBox(height: 24),

                // By the button that was just pressed: at the top of this long form it was off the
                // screen, and the button seemed to do nothing.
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

                AppButton(
                  text: (mutOn(7959) ? (!(isArabic)) : (isArabic)) ? 'تسجيل' : 'Register',
                  onPressed: (mutOn(7960) ? (!(_isLoading)) : (_isLoading)) ? null : _register,
                  isLoading: _isLoading,
                ),
                const SizedBox(height: 16),

                // Wraps onto two lines on a narrow phone or with large text; a Row overflowed.
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      (mutOn(7961) ? (!(isArabic)) : (isArabic)) ? 'لديك حساب بالفعل؟' : 'Already have an account?',
                      style: theme.textTheme.bodyMedium,
                    ),
                    TextButton(
                      onPressed: () => context.pop(),
                      child: Text((mutOn(7962) ? (!(isArabic)) : (isArabic)) ? 'تسجيل الدخول' : 'Sign In'),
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
