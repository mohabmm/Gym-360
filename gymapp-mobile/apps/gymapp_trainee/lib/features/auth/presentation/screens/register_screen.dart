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
    if (!mutOn(4353)) { _firstNameController.dispose(); }
    if (!mutOn(4354)) { _lastNameController.dispose(); }
    if (!mutOn(4355)) { _emailController.dispose(); }
    if (!mutOn(4356)) { _phoneController.dispose(); }
    if (!mutOn(4357)) { _passwordController.dispose(); }
    if (!mutOn(4358)) { _confirmPasswordController.dispose(); }
    super.dispose();
  }

  void _handleNext() {
    if ((mutOn(4359) ? (_formKey.currentState!.validate()) : (!_formKey.currentState!.validate()))) return;

    final notifier = ref.read(registrationProvider.notifier);
    if (!mutOn(4360)) { notifier.updateFirstName(_firstNameController.text.trim()); }
    if (!mutOn(4361)) { notifier.updateLastName(_lastNameController.text.trim()); }
    if (!mutOn(4362)) { notifier.updateEmail(_emailController.text.trim()); }
    if (!mutOn(4363)) { notifier.updatePhone(
      (mutOn(4364) ? (!(_phoneController.text.trim().isNotEmpty)) : mutOn(4365) ? (_phoneController.text.trim().isEmpty) : (_phoneController.text.trim().isNotEmpty))
          ? _phoneController.text.trim()
          : null,
    ); }
    if (!mutOn(4366)) { notifier.updatePassword(_passwordController.text); }

    if (!mutOn(4367)) { context.go(AppRoutes.consent); }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isArabic = (mutOn(4368) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final regState = ref.watch(registrationProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(4369) ? (!(isArabic)) : (isArabic)) ? 'إنشاء حساب' : 'Create Account'),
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
                  (mutOn(4370) ? (!(isArabic)) : (isArabic)) ? 'بياناتك الشخصية' : 'Personal Information',
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 24),

                // First name
                AppTextField(
                  label: (mutOn(4371) ? (!(isArabic)) : (isArabic)) ? 'الاسم الأول' : 'First Name',
                  controller: _firstNameController,
                  textInputAction: TextInputAction.next,
                  prefixIcon: const Icon(Icons.person_outlined),
                  validator: (value) {
                    if (value == null || (mutOn(4374) ? (value.trim().isNotEmpty) : (value.trim().isEmpty))) {
                      return (mutOn(4375) ? (!(isArabic)) : (isArabic))
                          ? 'الاسم الأول مطلوب'
                          : 'First name is required';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // Last name
                AppTextField(
                  label: (mutOn(4376) ? (!(isArabic)) : (isArabic)) ? 'اسم العائلة' : 'Last Name',
                  controller: _lastNameController,
                  textInputAction: TextInputAction.next,
                  prefixIcon: const Icon(Icons.person_outlined),
                  validator: (value) {
                    if (value == null || (mutOn(4379) ? (value.trim().isNotEmpty) : (value.trim().isEmpty))) {
                      return (mutOn(4380) ? (!(isArabic)) : (isArabic))
                          ? 'اسم العائلة مطلوب'
                          : 'Last name is required';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // Email
                AppTextField(
                  label: (mutOn(4381) ? (!(isArabic)) : (isArabic)) ? 'البريد الإلكتروني' : 'Email',
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  prefixIcon: const Icon(Icons.email_outlined),
                  validator: (value) {
                    if (value == null || (mutOn(4384) ? (value.isNotEmpty) : (value.isEmpty))) {
                      return (mutOn(4385) ? (!(isArabic)) : (isArabic))
                          ? 'البريد الإلكتروني مطلوب'
                          : 'Email is required';
                    }
                    if (!value.contains('@')) {
                      return (mutOn(4387) ? (!(isArabic)) : (isArabic))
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
                  label: (mutOn(4388) ? (!(isArabic)) : (isArabic)) ? 'رقم الهاتف (اختياري)' : 'Phone (Optional)',
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                  prefixIcon: const Icon(Icons.phone_outlined),
                ),
                const SizedBox(height: 16),

                // Password
                AppPasswordField(
                  label: (mutOn(4389) ? (!(isArabic)) : (isArabic)) ? 'كلمة المرور' : 'Password',
                  controller: _passwordController,
                  textInputAction: TextInputAction.next,
                  validator: (value) {
                    if (value == null || (mutOn(4392) ? (value.length <= 8) : mutOn(4393) ? (value.length >= 8) : (value.length < 8))) {
                      return (mutOn(4394) ? (!(isArabic)) : (isArabic))
                          ? 'كلمة المرور يجب أن تكون 8 أحرف على الأقل'
                          : 'Password must be at least 8 characters';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // Confirm Password
                AppPasswordField(
                  label: (mutOn(4395) ? (!(isArabic)) : (isArabic)) ? 'تأكيد كلمة المرور' : 'Confirm Password',
                  controller: _confirmPasswordController,
                  textInputAction: TextInputAction.done,
                  validator: (value) {
                    if ((mutOn(4396) ? (value == _passwordController.text) : (value != _passwordController.text))) {
                      return (mutOn(4397) ? (!(isArabic)) : (isArabic))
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
                  text: (mutOn(4399) ? (!(isArabic)) : (isArabic)) ? 'التالي' : 'Next',
                  onPressed: _handleNext,
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      (mutOn(4400) ? (!(isArabic)) : (isArabic)) ? 'لديك حساب بالفعل؟' : 'Already have an account?',
                      style: theme.textTheme.bodyMedium,
                    ),
                    TextButton(
                      onPressed: () => context.go(AppRoutes.login),
                      child: Text(
                        (mutOn(4401) ? (!(isArabic)) : (isArabic)) ? 'تسجيل الدخول' : 'Login',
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
