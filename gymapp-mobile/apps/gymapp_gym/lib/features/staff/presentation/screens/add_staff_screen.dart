import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';
import '../../../billing/presentation/package_numbers.dart';
import '../providers/staff_provider.dart';
import '../../../../core/error_text.dart';
import '../../../../core/close_screen.dart';
import '../../../../core/router.dart';

class AddStaffScreen extends ConsumerStatefulWidget {
  const AddStaffScreen({super.key});

  @override
  ConsumerState<AddStaffScreen> createState() => _AddStaffScreenState();
}

class _AddStaffScreenState extends ConsumerState<AddStaffScreen> {
  final _formKey = GlobalKey<FormState>();
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController =
      TextEditingController(text: generateTemporaryPassword());
  String _role = AppConstants.roleReceptionist;
  bool _loading = false;

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final apiClient = ref.read(apiClientProvider);
      final gymId = ref.read(currentGymIdProvider);

      // The old flow created the account through the trainee sign-up route,
      // so staff got a trainee account with no password and could never log
      // in. This route makes a staff account with the password below.
      await apiClient.post<void>(
        ApiEndpoints.gymStaffCreate(GymId(gymId)),
        data: {
          'firstName': _firstNameController.text.trim(),
          'lastName': _lastNameController.text.trim(),
          'email': _emailController.text.trim(),
          'password': _passwordController.text,
          'phone': PackageNumbers.western(_phoneController.text),
          'staffSubRole': _role,
        },
        parser: (_) {},
      );

      if (mounted) {
        ref.invalidate(staffListProvider);
        await _showLoginDetails();
        if (mounted) closeScreen(context, fallback: RoutePaths.staff);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(staffErrorText(e))));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Shows the login the owner has to pass on, since staff have no other way
  /// to learn their password.
  Future<void> _showLoginDetails() {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final login = _emailController.text.trim();
    final password = _passwordController.text;
    return showDialog<void>(
      context: context,
      // A tap beside it lost the only copy of the password.
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text(isArabic ? 'تمت إضافة الموظف' : 'Staff member added'),
        content: SelectableText(
          isArabic
              ? 'ارسل بيانات الدخول هذه للموظف:\n\n$login\n$password'
              : 'Send these login details to the staff member:\n\n$login\n$password',
        ),
        actions: [
          TextButton(
            onPressed: () => Clipboard.setData(
              ClipboardData(text: '$login\n$password'),
            ),
            child: Text(isArabic ? 'نسخ' : 'Copy'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(isArabic ? 'تم' : 'Done'),
          ),
        ],
      ),
    );
  }

  /// Back stays shut while the form is being sent: leaving hid whether it was saved.
  @override
  Widget build(BuildContext context) => PopScope(canPop: !_loading, child: _page());

  Widget _page() {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    return Scaffold(
      appBar: AppBar(
        title: Text(isArabic ? 'إضافة موظف' : 'Add Staff'),
      ),
      body: TabletBody(child: Column(
        children: [
          Expanded(
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  AppTextField(
                    controller: _firstNameController,
                    label: isArabic ? 'الاسم الأول' : 'First Name',
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? (isArabic ? 'مطلوب' : 'Required') : null,
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _lastNameController,
                    label: isArabic ? 'الاسم الأخير' : 'Last Name',
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? (isArabic ? 'مطلوب' : 'Required') : null,
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _emailController,
                    label: isArabic ? 'البريد الإلكتروني' : 'Email',
                    keyboardType: TextInputType.emailAddress,
                    textDirection: TextDirection.ltr,
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? (isArabic ? 'مطلوب' : 'Required') : null,
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _phoneController,
                    label: isArabic ? 'رقم الهاتف' : 'Phone',
                    keyboardType: TextInputType.phone,
                    textDirection: TextDirection.ltr,
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? (isArabic ? 'مطلوب' : 'Required') : null,
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _passwordController,
                    label: isArabic ? 'كلمة سر مؤقتة' : 'Temporary password',
                    validator: (v) => v == null || v.length < 8
                        ? (isArabic
                            ? '8 حروف على الاقل'
                            : 'At least 8 characters')
                        : null,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    isArabic ? 'الدور' : 'Role',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      AppConstants.roleReceptionist,
                      AppConstants.roleManager,
                    ].map((r) {
                      final labels = {
                        AppConstants.roleReceptionist: isArabic ? 'موظف استقبال' : 'Receptionist',
                        AppConstants.roleManager: isArabic ? 'مدير' : 'Manager',
                      };
                      return ChoiceChip(
                        label: Text(labels[r] ?? r),
                        selected: _role == r,
                        onSelected: (_) => setState(() => _role = r),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: AppButton(
              text: isArabic ? 'إضافة الموظف' : 'Add Staff Member',
              isLoading: _loading,
              onPressed: _submit,
            ),
          ),
        ],
      )),
    );
  }
}

/// A random 10-character password without look-alike characters, so it can
/// be read out or typed from a message without mistakes.
String generateTemporaryPassword([Random? random]) {
  const chars = 'abcdefghjkmnpqrstuvwxyzABCDEFGHJKMNPQRSTUVWXYZ23456789';
  final rng = random ?? Random.secure();
  return List.generate(10, (_) => chars[rng.nextInt(chars.length)]).join();
}
