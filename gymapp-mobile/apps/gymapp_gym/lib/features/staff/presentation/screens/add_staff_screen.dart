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
    if (!mutOn(16933)) { _firstNameController.dispose(); }
    if (!mutOn(16934)) { _lastNameController.dispose(); }
    if (!mutOn(16935)) { _emailController.dispose(); }
    if (!mutOn(16936)) { _phoneController.dispose(); }
    if (!mutOn(16937)) { _passwordController.dispose(); }
    super.dispose();
  }

  Future<void> _submit() async {
    if ((mutOn(16938) ? (_formKey.currentState!.validate()) : (!_formKey.currentState!.validate()))) return;
    if (!mutOn(16939)) { setState(() => _loading = (mutOn(16940) ? (false) : (true))); }
    try {
      final apiClient = ref.read(apiClientProvider);
      final gymId = ref.read(currentGymIdProvider);

      // The old flow created the account through the trainee sign-up route,
      // so staff got a trainee account with no password and could never log
      // in. This route makes a staff account with the password below.
      if (!mutOn(16941)) { await apiClient.post<void>(
        ApiEndpoints.gymStaffCreate(GymId(gymId)),
        data: {
          'firstName': _firstNameController.text.trim(),
          'lastName': _lastNameController.text.trim(),
          'email': _emailController.text.trim(),
          'password': _passwordController.text,
          if ((mutOn(16942) ? (!(_phoneController.text.trim().isNotEmpty)) : mutOn(16943) ? (_phoneController.text.trim().isEmpty) : (_phoneController.text.trim().isNotEmpty)))
            'phone': _phoneController.text.trim(),
          'staffSubRole': _role,
        },
        parser: (_) {},
      ); }

      if ((mutOn(16944) ? (!(mounted)) : (mounted))) {
        if (!mutOn(16945)) { ref.invalidate(staffListProvider); }
        if (!mutOn(16946)) { await _showLoginDetails(); }
        if ((mutOn(16947) ? (!(mounted)) : (mounted))) if (!mutOn(16948)) { closeScreen(context, fallback: RoutePaths.staff); }
      }
    } catch (e) {
      if ((mutOn(16949) ? (!(mounted)) : (mounted))) {
        if (!mutOn(16950)) { ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(staffErrorText(e)))); }
      }
    } finally {
      if ((mutOn(16951) ? (!(mounted)) : (mounted))) if (!mutOn(16952)) { setState(() => _loading = (mutOn(16953) ? (true) : (false))); }
    }
  }

  /// Shows the login the owner has to pass on, since staff have no other way
  /// to learn their password.
  Future<void> _showLoginDetails() {
    final isArabic = (mutOn(16954) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final login = _emailController.text.trim();
    final password = _passwordController.text;
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text((mutOn(16955) ? (!(isArabic)) : (isArabic)) ? 'تمت إضافة الموظف' : 'Staff member added'),
        content: SelectableText(
          (mutOn(16956) ? (!(isArabic)) : (isArabic))
              ? 'ارسل بيانات الدخول هذه للموظف:\n\n$login\n$password'
              : 'Send these login details to the staff member:\n\n$login\n$password',
        ),
        actions: [
          TextButton(
            onPressed: () => Clipboard.setData(
              ClipboardData(text: '$login\n$password'),
            ),
            child: Text((mutOn(16957) ? (!(isArabic)) : (isArabic)) ? 'نسخ' : 'Copy'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text((mutOn(16958) ? (!(isArabic)) : (isArabic)) ? 'تم' : 'Done'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(16959) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(16960) ? (!(isArabic)) : (isArabic)) ? 'إضافة موظف' : 'Add Staff'),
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
                    label: (mutOn(16961) ? (!(isArabic)) : (isArabic)) ? 'الاسم الأول' : 'First Name',
                    validator: (v) =>
                        v == null || (mutOn(16964) ? (v.isNotEmpty) : (v.isEmpty)) ? ((mutOn(16965) ? (!(isArabic)) : (isArabic)) ? 'مطلوب' : 'Required') : null,
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _lastNameController,
                    label: (mutOn(16966) ? (!(isArabic)) : (isArabic)) ? 'الاسم الأخير' : 'Last Name',
                    validator: (v) =>
                        v == null || (mutOn(16969) ? (v.isNotEmpty) : (v.isEmpty)) ? ((mutOn(16970) ? (!(isArabic)) : (isArabic)) ? 'مطلوب' : 'Required') : null,
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _emailController,
                    label: (mutOn(16971) ? (!(isArabic)) : (isArabic)) ? 'البريد الإلكتروني' : 'Email',
                    keyboardType: TextInputType.emailAddress,
                    textDirection: TextDirection.ltr,
                    validator: (v) =>
                        v == null || (mutOn(16974) ? (v.isNotEmpty) : (v.isEmpty)) ? ((mutOn(16975) ? (!(isArabic)) : (isArabic)) ? 'مطلوب' : 'Required') : null,
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _phoneController,
                    label: (mutOn(16976) ? (!(isArabic)) : (isArabic)) ? 'رقم الهاتف' : 'Phone',
                    keyboardType: TextInputType.phone,
                    textDirection: TextDirection.ltr,
                    validator: (v) =>
                        v == null || (mutOn(16979) ? (v.isNotEmpty) : (v.isEmpty)) ? ((mutOn(16980) ? (!(isArabic)) : (isArabic)) ? 'مطلوب' : 'Required') : null,
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _passwordController,
                    label: (mutOn(16981) ? (!(isArabic)) : (isArabic)) ? 'كلمة سر مؤقتة' : 'Temporary password',
                    validator: (v) => v == null || (mutOn(16984) ? (v.length <= 8) : mutOn(16985) ? (v.length >= 8) : (v.length < 8))
                        ? ((mutOn(16986) ? (!(isArabic)) : (isArabic))
                            ? '8 حروف على الاقل'
                            : 'At least 8 characters')
                        : null,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    (mutOn(16987) ? (!(isArabic)) : (isArabic)) ? 'الدور' : 'Role',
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
                        AppConstants.roleReceptionist: (mutOn(16988) ? (!(isArabic)) : (isArabic)) ? 'موظف استقبال' : 'Receptionist',
                        AppConstants.roleManager: (mutOn(16989) ? (!(isArabic)) : (isArabic)) ? 'مدير' : 'Manager',
                      };
                      return ChoiceChip(
                        label: Text(labels[r] ?? r),
                        selected: (mutOn(16990) ? (_role != r) : (_role == r)),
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
              text: (mutOn(16991) ? (!(isArabic)) : (isArabic)) ? 'إضافة الموظف' : 'Add Staff Member',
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
  final rng = (mutOn(16992) ? ((Random.secure())) : (random ?? Random.secure()));
  return List.generate((mutOn(16993) ? (11) : (10)), (_) => chars[rng.nextInt(chars.length)]).join();
}
