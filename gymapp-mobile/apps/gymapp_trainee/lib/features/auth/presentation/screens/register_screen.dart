import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/router.dart';
import '../providers/auth_providers.dart';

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

  @override
  void dispose() {
    if (!mutOn(4373)) { _firstNameController.dispose(); }
    if (!mutOn(4374)) { _lastNameController.dispose(); }
    if (!mutOn(4375)) { _emailController.dispose(); }
    if (!mutOn(4376)) { _phoneController.dispose(); }
    if (!mutOn(4377)) { _passwordController.dispose(); }
    if (!mutOn(4378)) { _confirmPasswordController.dispose(); }
    super.dispose();
  }

  void _handleNext() {
    if ((mutOn(4379) ? (_formKey.currentState!.validate()) : (!_formKey.currentState!.validate()))) return;

    final notifier = ref.read(registrationProvider.notifier);
    if (!mutOn(4380)) { notifier.updateFirstName(_firstNameController.text.trim()); }
    if (!mutOn(4381)) { notifier.updateLastName(_lastNameController.text.trim()); }
    if (!mutOn(4382)) { notifier.updateEmail(_emailController.text.trim()); }
    if (!mutOn(4383)) { notifier.updatePhone(
      (mutOn(4384) ? (!(_phoneController.text.trim().isNotEmpty)) : mutOn(4385) ? (_phoneController.text.trim().isEmpty) : (_phoneController.text.trim().isNotEmpty))
          ? _phoneController.text.trim()
          : null,
    ); }
    if (!mutOn(4386)) { notifier.updatePassword(_passwordController.text); }

    if (!mutOn(4387)) { context.go(AppRoutes.consent); }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isArabic = (mutOn(4388) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final regState = ref.watch(registrationProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(4389) ? (!(isArabic)) : (isArabic)) ? 'إنشاء حساب' : 'Create Account'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go(AppRoutes.login),
        ),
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
                  (mutOn(4390) ? (!(isArabic)) : (isArabic)) ? 'بياناتك الشخصية' : 'Personal Information',
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 24),

                // First name
                AppTextField(
                  label: (mutOn(4391) ? (!(isArabic)) : (isArabic)) ? 'الاسم الأول' : 'First Name',
                  controller: _firstNameController,
                  textInputAction: TextInputAction.next,
                  prefixIcon: const Icon(Icons.person_outlined),
                  validator: (value) {
                    if (value == null || (mutOn(4394) ? (value.trim().isNotEmpty) : (value.trim().isEmpty))) {
                      return (mutOn(4395) ? (!(isArabic)) : (isArabic))
                          ? 'الاسم الأول مطلوب'
                          : 'First name is required';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // Last name
                AppTextField(
                  label: (mutOn(4396) ? (!(isArabic)) : (isArabic)) ? 'اسم العائلة' : 'Last Name',
                  controller: _lastNameController,
                  textInputAction: TextInputAction.next,
                  prefixIcon: const Icon(Icons.person_outlined),
                  validator: (value) {
                    if (value == null || (mutOn(4399) ? (value.trim().isNotEmpty) : (value.trim().isEmpty))) {
                      return (mutOn(4400) ? (!(isArabic)) : (isArabic))
                          ? 'اسم العائلة مطلوب'
                          : 'Last name is required';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // Email
                AppTextField(
                  label: (mutOn(4401) ? (!(isArabic)) : (isArabic)) ? 'البريد الإلكتروني' : 'Email',
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  prefixIcon: const Icon(Icons.email_outlined),
                  validator: (value) {
                    if (value == null || (mutOn(4404) ? (value.isNotEmpty) : (value.isEmpty))) {
                      return (mutOn(4405) ? (!(isArabic)) : (isArabic))
                          ? 'البريد الإلكتروني مطلوب'
                          : 'Email is required';
                    }
                    if (!value.contains('@')) {
                      return (mutOn(4407) ? (!(isArabic)) : (isArabic))
                          ? 'بريد إلكتروني غير صالح'
                          : 'Invalid email';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // Phone (optional — Egyptian local format like 01128506941
                // is auto-normalized to +201128506941 on the backend).
                AppTextField(
                  label: (mutOn(4408) ? (!(isArabic)) : (isArabic)) ? 'رقم الهاتف (اختياري)' : 'Phone (Optional)',
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                  prefixIcon: const Icon(Icons.phone_outlined),
                ),
                const SizedBox(height: 16),

                // Password
                AppPasswordField(
                  label: (mutOn(4409) ? (!(isArabic)) : (isArabic)) ? 'كلمة المرور' : 'Password',
                  controller: _passwordController,
                  textInputAction: TextInputAction.next,
                  validator: (value) {
                    if (value == null || (mutOn(4412) ? (value.length <= 8) : mutOn(4413) ? (value.length >= 8) : (value.length < 8))) {
                      return (mutOn(4414) ? (!(isArabic)) : (isArabic))
                          ? 'كلمة المرور يجب أن تكون 8 أحرف على الأقل'
                          : 'Password must be at least 8 characters';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // Confirm Password
                AppPasswordField(
                  label: (mutOn(4415) ? (!(isArabic)) : (isArabic)) ? 'تأكيد كلمة المرور' : 'Confirm Password',
                  controller: _confirmPasswordController,
                  textInputAction: TextInputAction.done,
                  validator: (value) {
                    if ((mutOn(4416) ? (value == _passwordController.text) : (value != _passwordController.text))) {
                      return (mutOn(4417) ? (!(isArabic)) : (isArabic))
                          ? 'كلمات المرور غير متطابقة'
                          : 'Passwords do not match';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 8),

                if (regState.error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Text(
                      regState.error!,
                      style: TextStyle(color: theme.colorScheme.error),
                      textAlign: TextAlign.center,
                    ),
                  ),

                const SizedBox(height: 24),
                AppButton(
                  text: (mutOn(4419) ? (!(isArabic)) : (isArabic)) ? 'التالي' : 'Next',
                  onPressed: _handleNext,
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      (mutOn(4420) ? (!(isArabic)) : (isArabic)) ? 'لديك حساب بالفعل؟' : 'Already have an account?',
                      style: theme.textTheme.bodyMedium,
                    ),
                    TextButton(
                      onPressed: () => context.go(AppRoutes.login),
                      child: Text(
                        (mutOn(4421) ? (!(isArabic)) : (isArabic)) ? 'تسجيل الدخول' : 'Login',
                      ),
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
