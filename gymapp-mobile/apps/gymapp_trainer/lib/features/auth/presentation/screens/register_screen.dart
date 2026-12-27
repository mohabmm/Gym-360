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
    if (!mutOn(8093)) { _firstNameController.dispose(); }
    if (!mutOn(8094)) { _lastNameController.dispose(); }
    if (!mutOn(8095)) { _emailController.dispose(); }
    if (!mutOn(8096)) { _phoneController.dispose(); }
    if (!mutOn(8097)) { _passwordController.dispose(); }
    if (!mutOn(8098)) { _confirmPasswordController.dispose(); }
    super.dispose();
  }

  Future<void> _register() async {
    if ((mutOn(8099) ? (_formKey.currentState!.validate()) : (!_formKey.currentState!.validate()))) return;
    if ((mutOn(8100) ? (_dataProcessingConsent) : (!_dataProcessingConsent))) {
      if (!mutOn(8101)) { setState(() {
        if (!mutOn(8102)) { _errorMessage = (mutOn(8103) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'))
            ? 'يجب الموافقة على سياسة معالجة البيانات'
            : 'You must accept the data processing policy'; }
      }); }
      return;
    }

    if (!mutOn(8104)) { setState(() {
      if (!mutOn(8105)) { _isLoading = (mutOn(8106) ? (false) : (true)); }
      if (!mutOn(8107)) { _errorMessage = null; }
    }); }

    final phone = _phoneController.text.trim();

    try {
      if (!mutOn(8108)) { await ref.read(authProvider.notifier).register(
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
      if ((mutOn(8110) ? (!(mounted)) : (mounted))) if (!mutOn(8111)) { setState(() => _errorMessage = failureOf(context, e, ar: reasonAr ?? _failedAr, en: _failedEn)); }
    } finally {
      if ((mutOn(8112) ? (!(mounted)) : (mounted))) if (!mutOn(8113)) { setState(() => _isLoading = (mutOn(8114) ? (true) : (false))); }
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
        (mutOn(8115) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(8116) ? (!(isArabic)) : (isArabic)) ? 'تسجيل مدرب جديد' : 'Trainer Registration'),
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
                  (mutOn(8117) ? (!(isArabic)) : (isArabic))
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
                        label: (mutOn(8119) ? (!(isArabic)) : (isArabic)) ? 'الاسم الأول' : 'First Name',
                        controller: _firstNameController,
                        textInputAction: TextInputAction.next,
                        validator: (v) => v == null || (mutOn(8122) ? (v.isNotEmpty) : (v.isEmpty))
                            ? ((mutOn(8123) ? (!(isArabic)) : (isArabic)) ? 'مطلوب' : 'Required')
                            : null,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: AppTextField(
                        label: (mutOn(8124) ? (!(isArabic)) : (isArabic)) ? 'الاسم الأخير' : 'Last Name',
                        controller: _lastNameController,
                        textInputAction: TextInputAction.next,
                        validator: (v) => v == null || (mutOn(8127) ? (v.isNotEmpty) : (v.isEmpty))
                            ? ((mutOn(8128) ? (!(isArabic)) : (isArabic)) ? 'مطلوب' : 'Required')
                            : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                AppTextField(
                  label: (mutOn(8129) ? (!(isArabic)) : (isArabic)) ? 'البريد الإلكتروني' : 'Email',
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  prefixIcon: const Icon(Icons.email_outlined),
                  validator: (value) {
                    if (value == null || (mutOn(8132) ? (value.isNotEmpty) : (value.isEmpty))) {
                      return (mutOn(8133) ? (!(isArabic)) : (isArabic)) ? 'مطلوب' : 'Required';
                    }
                    if (Validators.email(value) != null) {
                      return (mutOn(8135) ? (!(isArabic)) : (isArabic))
                          ? 'بريد إلكتروني غير صالح'
                          : 'Invalid email';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                AppTextField(
                  label: (mutOn(8136) ? (!(isArabic)) : (isArabic)) ? 'رقم الهاتف (اختياري)' : 'Phone (optional)',
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                  prefixIcon: const Icon(Icons.phone_outlined),
                ),
                const SizedBox(height: 16),

                AppPasswordField(
                  label: (mutOn(8137) ? (!(isArabic)) : (isArabic)) ? 'كلمة المرور' : 'Password',
                  controller: _passwordController,
                  textInputAction: TextInputAction.next,
                  validator: (value) {
                    if (value == null || (mutOn(8140) ? (value.isNotEmpty) : (value.isEmpty))) {
                      return (mutOn(8141) ? (!(isArabic)) : (isArabic)) ? 'مطلوب' : 'Required';
                    }
                    if (value.length < 8) {
                      return (mutOn(8144) ? (!(isArabic)) : (isArabic))
                          ? '8 احرف على الاقل'
                          : 'At least 8 characters';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                AppPasswordField(
                  label: (mutOn(8145) ? (!(isArabic)) : (isArabic)) ? 'تأكيد كلمة المرور' : 'Confirm Password',
                  controller: _confirmPasswordController,
                  textInputAction: TextInputAction.done,
                  validator: (value) {
                    if ((mutOn(8146) ? (value == _passwordController.text) : (value != _passwordController.text))) {
                      return (mutOn(8147) ? (!(isArabic)) : (isArabic))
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
                      setState(() => _dataProcessingConsent = v ?? (mutOn(8148) ? (true) : (false))),
                  title: Text(
                    (mutOn(8149) ? (!(isArabic)) : (isArabic))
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
                      setState(() => _marketingConsent = v ?? (mutOn(8150) ? (true) : (false))),
                  title: Text(
                    (mutOn(8151) ? (!(isArabic)) : (isArabic))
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
                  text: (mutOn(8152) ? (!(isArabic)) : (isArabic)) ? 'تسجيل' : 'Register',
                  onPressed: (mutOn(8153) ? (!(_isLoading)) : (_isLoading)) ? null : _register,
                  isLoading: _isLoading,
                ),
                const SizedBox(height: 16),

                // Wraps onto two lines on a narrow phone or with large text; a Row overflowed.
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      (mutOn(8154) ? (!(isArabic)) : (isArabic)) ? 'لديك حساب بالفعل؟' : 'Already have an account?',
                      style: theme.textTheme.bodyMedium,
                    ),
                    TextButton(
                      onPressed: () => context.pop(),
                      child: Text((mutOn(8155) ? (!(isArabic)) : (isArabic)) ? 'تسجيل الدخول' : 'Sign In'),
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
