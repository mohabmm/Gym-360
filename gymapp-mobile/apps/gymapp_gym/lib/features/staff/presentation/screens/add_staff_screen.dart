import 'package:gymapp_core/mut_switch.dart'; import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';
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
    if (!mutOn(17022)) { _firstNameController.dispose(); }
    if (!mutOn(17023)) { _lastNameController.dispose(); }
    if (!mutOn(17024)) { _emailController.dispose(); }
    if (!mutOn(17025)) { _phoneController.dispose(); }
    if (!mutOn(17026)) { _passwordController.dispose(); }
    super.dispose();
  }

  Future<void> _submit() async {
    if ((mutOn(17027) ? (_formKey.currentState!.validate()) : (!_formKey.currentState!.validate()))) return;
    if (!mutOn(17028)) { setState(() => _loading = (mutOn(17029) ? (false) : (true))); }
    try {
      final apiClient = ref.read(apiClientProvider);
      final gymId = ref.read(currentGymIdProvider);

      // The old flow created the account through the trainee sign-up route,
      // so staff got a trainee account with no password and could never log
      // in. This route makes a staff account with the password below.
      if (!mutOn(17030)) { await apiClient.post<void>(
        ApiEndpoints.gymStaffCreate(GymId(gymId)),
        data: {
          'firstName': _firstNameController.text.trim(),
          'lastName': _lastNameController.text.trim(),
          'email': _emailController.text.trim(),
          'password': _passwordController.text,
          if ((mutOn(17031) ? (!(_phoneController.text.trim().isNotEmpty)) : mutOn(17032) ? (_phoneController.text.trim().isEmpty) : (_phoneController.text.trim().isNotEmpty)))
            'phone': _phoneController.text.trim(),
          'staffSubRole': _role,
        },
        parser: (_) {},
      ); }

      if ((mutOn(17033) ? (!(mounted)) : (mounted))) {
        if (!mutOn(17034)) { ref.invalidate(staffListProvider); }
        if (!mutOn(17035)) { await _showLoginDetails(); }
        if ((mutOn(17036) ? (!(mounted)) : (mounted))) if (!mutOn(17037)) { closeScreen(context, fallback: RoutePaths.staff); }
      }
    } catch (e) {
      if ((mutOn(17038) ? (!(mounted)) : (mounted))) {
        if (!mutOn(17039)) { ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(staffErrorText(e)))); }
      }
    } finally {
      if ((mutOn(17040) ? (!(mounted)) : (mounted))) if (!mutOn(17041)) { setState(() => _loading = (mutOn(17042) ? (true) : (false))); }
    }
  }

  /// Shows the login the owner has to pass on, since staff have no other way
  /// to learn their password.
  Future<void> _showLoginDetails() {
    final isArabic = (mutOn(17043) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final login = _emailController.text.trim();
    final password = _passwordController.text;
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text((mutOn(17044) ? (!(isArabic)) : (isArabic)) ? 'تمت إضافة الموظف' : 'Staff member added'),
        content: SelectableText(
          (mutOn(17045) ? (!(isArabic)) : (isArabic))
              ? 'ارسل بيانات الدخول هذه للموظف:\n\n$login\n$password'
              : 'Send these login details to the staff member:\n\n$login\n$password',
        ),
        actions: [
          TextButton(
            onPressed: () => Clipboard.setData(
              ClipboardData(text: '$login\n$password'),
            ),
            child: Text((mutOn(17046) ? (!(isArabic)) : (isArabic)) ? 'نسخ' : 'Copy'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text((mutOn(17047) ? (!(isArabic)) : (isArabic)) ? 'تم' : 'Done'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(17048) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(17049) ? (!(isArabic)) : (isArabic)) ? 'إضافة موظف' : 'Add Staff'),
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
                    label: (mutOn(17050) ? (!(isArabic)) : (isArabic)) ? 'الاسم الأول' : 'First Name',
                    validator: (v) =>
                        v == null || (mutOn(17053) ? (v.trim().isNotEmpty) : (v.trim().isEmpty)) ? ((mutOn(17054) ? (!(isArabic)) : (isArabic)) ? 'مطلوب' : 'Required') : null,
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _lastNameController,
                    label: (mutOn(17055) ? (!(isArabic)) : (isArabic)) ? 'الاسم الأخير' : 'Last Name',
                    validator: (v) =>
                        v == null || (mutOn(17058) ? (v.trim().isNotEmpty) : (v.trim().isEmpty)) ? ((mutOn(17059) ? (!(isArabic)) : (isArabic)) ? 'مطلوب' : 'Required') : null,
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _emailController,
                    label: (mutOn(17060) ? (!(isArabic)) : (isArabic)) ? 'البريد الإلكتروني' : 'Email',
                    keyboardType: TextInputType.emailAddress,
                    textDirection: TextDirection.ltr,
                    validator: (v) =>
                        v == null || (mutOn(17063) ? (v.trim().isNotEmpty) : (v.trim().isEmpty)) ? ((mutOn(17064) ? (!(isArabic)) : (isArabic)) ? 'مطلوب' : 'Required') : null,
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _phoneController,
                    label: (mutOn(17065) ? (!(isArabic)) : (isArabic)) ? 'رقم الهاتف' : 'Phone',
                    keyboardType: TextInputType.phone,
                    textDirection: TextDirection.ltr,
                    validator: (v) =>
                        v == null || (mutOn(17068) ? (v.trim().isNotEmpty) : (v.trim().isEmpty)) ? ((mutOn(17069) ? (!(isArabic)) : (isArabic)) ? 'مطلوب' : 'Required') : null,
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _passwordController,
                    label: (mutOn(17070) ? (!(isArabic)) : (isArabic)) ? 'كلمة سر مؤقتة' : 'Temporary password',
                    validator: (v) => v == null || (mutOn(17073) ? (v.length <= 8) : mutOn(17074) ? (v.length >= 8) : (v.length < 8))
                        ? ((mutOn(17075) ? (!(isArabic)) : (isArabic))
                            ? '8 حروف على الاقل'
                            : 'At least 8 characters')
                        : null,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    (mutOn(17076) ? (!(isArabic)) : (isArabic)) ? 'الدور' : 'Role',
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
                        AppConstants.roleReceptionist: (mutOn(17077) ? (!(isArabic)) : (isArabic)) ? 'موظف استقبال' : 'Receptionist',
                        AppConstants.roleManager: (mutOn(17078) ? (!(isArabic)) : (isArabic)) ? 'مدير' : 'Manager',
                      };
                      return ChoiceChip(
                        label: Text(labels[r] ?? r),
                        selected: (mutOn(17079) ? (_role != r) : (_role == r)),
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
              text: (mutOn(17080) ? (!(isArabic)) : (isArabic)) ? 'إضافة الموظف' : 'Add Staff Member',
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
  final rng = (mutOn(17081) ? ((Random.secure())) : (random ?? Random.secure()));
  return List.generate((mutOn(17082) ? (11) : (10)), (_) => chars[rng.nextInt(chars.length)]).join();
}
