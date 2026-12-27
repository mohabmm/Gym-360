import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/router.dart';
import '../auth_error_text.dart';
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
    if (!mutOn(4112)) { _firstNameController.dispose(); }
    if (!mutOn(4113)) { _lastNameController.dispose(); }
    if (!mutOn(4114)) { _emailController.dispose(); }
    if (!mutOn(4115)) { _phoneController.dispose(); }
    if (!mutOn(4116)) { _passwordController.dispose(); }
    if (!mutOn(4117)) { _confirmPasswordController.dispose(); }
    super.dispose();
  }

  void _handleNext() {
    if ((mutOn(4118) ? (_formKey.currentState!.validate()) : (!_formKey.currentState!.validate()))) return;

    final notifier = ref.read(registrationProvider.notifier);
    if (!mutOn(4119)) { notifier.updateFirstName(_firstNameController.text.trim()); }
    if (!mutOn(4120)) { notifier.updateLastName(_lastNameController.text.trim()); }
    if (!mutOn(4121)) { notifier.updateEmail(_emailController.text.trim()); }
    if (!mutOn(4122)) { notifier.updatePhone(_phoneController.text.trim()); }
    if (!mutOn(4123)) { notifier.updatePassword(_passwordController.text); }

    if (!mutOn(4124)) { context.go(AppRoutes.consent); }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isArabic = (mutOn(4125) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final regState = ref.watch(registrationProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(4126) ? (!(isArabic)) : (isArabic)) ? 'إنشاء حساب' : 'Create Account'),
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
                  (mutOn(4127) ? (!(isArabic)) : (isArabic)) ? 'بياناتك الشخصية' : 'Personal Information',
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 24),

                // First name
                AppTextField(
                  label: (mutOn(4128) ? (!(isArabic)) : (isArabic)) ? 'الاسم الأول' : 'First Name',
                  controller: _firstNameController,
                  textInputAction: TextInputAction.next,
                  prefixIcon: const Icon(Icons.person_outlined),
                  validator: (value) {
                    if (value == null || (mutOn(4131) ? (value.trim().isNotEmpty) : (value.trim().isEmpty))) {
                      return (mutOn(4132) ? (!(isArabic)) : (isArabic))
                          ? 'الاسم الأول مطلوب'
                          : 'First name is required';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // Last name
                AppTextField(
                  label: (mutOn(4133) ? (!(isArabic)) : (isArabic)) ? 'اسم العائلة' : 'Last Name',
                  controller: _lastNameController,
                  textInputAction: TextInputAction.next,
                  prefixIcon: const Icon(Icons.person_outlined),
                  validator: (value) {
                    if (value == null || (mutOn(4136) ? (value.trim().isNotEmpty) : (value.trim().isEmpty))) {
                      return (mutOn(4137) ? (!(isArabic)) : (isArabic))
                          ? 'اسم العائلة مطلوب'
                          : 'Last name is required';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // Email
                AppTextField(
                  label: (mutOn(4138) ? (!(isArabic)) : (isArabic)) ? 'البريد الإلكتروني' : 'Email',
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  prefixIcon: const Icon(Icons.email_outlined),
                  validator: (value) {
                    if (value == null || (mutOn(4141) ? (value.isNotEmpty) : (value.isEmpty))) {
                      return (mutOn(4142) ? (!(isArabic)) : (isArabic))
                          ? 'البريد الإلكتروني مطلوب'
                          : 'Email is required';
                    }
                    if (!value.contains('@')) {
                      return (mutOn(4144) ? (!(isArabic)) : (isArabic))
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
                  label: (mutOn(4145) ? (!(isArabic)) : (isArabic)) ? 'رقم الهاتف (اختياري)' : 'Phone (Optional)',
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                  prefixIcon: const Icon(Icons.phone_outlined),
                ),
                const SizedBox(height: 16),

                // Password
                AppPasswordField(
                  label: (mutOn(4146) ? (!(isArabic)) : (isArabic)) ? 'كلمة المرور' : 'Password',
                  controller: _passwordController,
                  textInputAction: TextInputAction.next,
                  validator: (value) {
                    if (value == null || (mutOn(4149) ? (value.length <= 8) : mutOn(4150) ? (value.length >= 8) : (value.length < 8))) {
                      return (mutOn(4151) ? (!(isArabic)) : (isArabic))
                          ? 'كلمة المرور يجب أن تكون 8 أحرف على الأقل'
                          : 'Password must be at least 8 characters';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // Confirm Password
                AppPasswordField(
                  label: (mutOn(4152) ? (!(isArabic)) : (isArabic)) ? 'تأكيد كلمة المرور' : 'Confirm Password',
                  controller: _confirmPasswordController,
                  textInputAction: TextInputAction.done,
                  validator: (value) {
                    if ((mutOn(4153) ? (value == _passwordController.text) : (value != _passwordController.text))) {
                      return (mutOn(4154) ? (!(isArabic)) : (isArabic))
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
                      authErrorText(regState.error!, isArabic: isArabic),
                      style: TextStyle(color: theme.colorScheme.error),
                      textAlign: TextAlign.center,
                    ),
                  ),

                const SizedBox(height: 24),
                AppButton(
                  text: (mutOn(4156) ? (!(isArabic)) : (isArabic)) ? 'التالي' : 'Next',
                  onPressed: _handleNext,
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      (mutOn(4157) ? (!(isArabic)) : (isArabic)) ? 'لديك حساب بالفعل؟' : 'Already have an account?',
                      style: theme.textTheme.bodyMedium,
                    ),
                    TextButton(
                      onPressed: () => context.go(AppRoutes.login),
                      child: Text(
                        (mutOn(4158) ? (!(isArabic)) : (isArabic)) ? 'تسجيل الدخول' : 'Login',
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
