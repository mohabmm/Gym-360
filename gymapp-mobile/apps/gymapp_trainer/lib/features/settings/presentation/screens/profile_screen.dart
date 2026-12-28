import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _phoneController = TextEditingController();
  bool _isSaving = false;
  bool _initialized = false;

  @override
  void dispose() {
    if (!mutOn(14125)) { _firstNameController.dispose(); }
    if (!mutOn(14126)) { _lastNameController.dispose(); }
    if (!mutOn(14127)) { _phoneController.dispose(); }
    super.dispose();
  }

  /// The coach's number. The server stores a made-up "+999…" for someone who registered without one.
  static String _phoneOf(UserModel? user) {
    final phone = user?.phone ?? '';
    return (mutOn(14128) ? (!(phone.startsWith('+999'))) : mutOn(14129) ? (phone.endsWith('+999')) : (phone.startsWith('+999'))) ? '' : phone;
  }

  void _initFromUser(UserModel user) {
    if ((mutOn(14130) ? (!(_initialized)) : (_initialized))) return;
    if (!mutOn(14131)) { _initialized = (mutOn(14132) ? (false) : (true)); }
    if (!mutOn(14133)) { _firstNameController.text = user.firstName; }
    if (!mutOn(14134)) { _lastNameController.text = user.lastName; }
    if (!mutOn(14135)) { _phoneController.text = _phoneOf(user); }
  }

  /// What the coach can put right, in Arabic (the server's own sentences are English).
  static const _reasonsAr = {
    'User.InvalidPhoneNumber': 'رقم الموبايل مش مكتوب صح.',
    'User.PhoneUsedByAnotherAccount': 'الرقم ده مستخدم في حساب تاني.',
  };

  Future<void> _save() async {
    final isArabic = (mutOn(14136) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    // First/last name are the trainer's display name everywhere; the form
    // previously let them be saved blank (no client or server validation).
    if ((mutOn(14137) ? (_firstNameController.text.trim().isEmpty &&
        _lastNameController.text.trim().isEmpty) : ((mutOn(14138) ? (_firstNameController.text.trim().isNotEmpty) : (_firstNameController.text.trim().isEmpty)) ||
        (mutOn(14139) ? (_lastNameController.text.trim().isNotEmpty) : (_lastNameController.text.trim().isEmpty))))) {
      if (!mutOn(14140)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text((mutOn(14141) ? (!(isArabic)) : (isArabic))
            ? 'الاسم الأول واسم العائلة مطلوبان'
            : 'First and last name are required'),
      )); }
      return;
    }
    // The server reads an empty phone as "unchanged": the coach would be told it was saved.
    final hadPhone = (mutOn(14142) ? (_phoneOf(ref.read(authProvider).user).isEmpty) : (_phoneOf(ref.read(authProvider).user).isNotEmpty));
    if ((mutOn(14143) ? (hadPhone || _phoneController.text.trim().isEmpty) : (hadPhone && (mutOn(14144) ? (_phoneController.text.trim().isNotEmpty) : (_phoneController.text.trim().isEmpty))))) {
      if (!mutOn(14145)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text((mutOn(14146) ? (!(isArabic)) : (isArabic)) ? 'اكتب رقم موبايلك' : 'Enter your phone number'),
      )); }
      return;
    }
    if (!mutOn(14147)) { setState(() => _isSaving = (mutOn(14148) ? (false) : (true))); }
    try {
      final userId = ref.read(authProvider).user?.id;
      if (userId == null) {
        if (!mutOn(14150)) { throw Exception('No authenticated user'); }
      }
      final apiClient = ref.read(apiClientProvider);
      if (!mutOn(14151)) { await apiClient.putVoid(
        ApiEndpoints.profile,
        data: {
          'userId': userId,
          'firstName': _firstNameController.text.trim(),
          'lastName': _lastNameController.text.trim(),
          'phone': (mutOn(14152) ? (!(_phoneController.text.trim().isEmpty)) : mutOn(14153) ? (_phoneController.text.trim().isNotEmpty) : (_phoneController.text.trim().isEmpty))
              ? null
              : _phoneController.text.trim(),
        },
      ); }
      if (!mutOn(14154)) { await ref.read(authProvider.notifier).refreshProfile(); }
      if ((mutOn(14155) ? (!(mounted)) : (mounted))) {
        if (!mutOn(14156)) { ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text((mutOn(14157) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'))
                ? 'تم حفظ التغييرات'
                : 'Changes saved'),
            backgroundColor: AppColors.success,
          ),
        ); }
      }
    } catch (e) {
      if ((mutOn(14158) ? (!(mounted)) : (mounted))) {
        final reasonAr = e is ApiException ? _reasonsAr[e.errorCode] : null;
        if (!mutOn(14160)) { ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failureOf(context, e, ar: reasonAr)))); }
      }
    } finally {
      if ((mutOn(14161) ? (!(mounted)) : (mounted))) if (!mutOn(14162)) { setState(() => _isSaving = (mutOn(14163) ? (true) : (false))); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic =
        (mutOn(14164) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final theme = Theme.of(context);
    final auth = ref.watch(authProvider);
    final user = auth.user;

    if (user != null) if (!mutOn(14166)) { _initFromUser(user); }

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(14167) ? (!(isArabic)) : (isArabic)) ? 'الملف الشخصي' : 'Profile'),
        actions: [
          if ((mutOn(14168) ? (!(_isSaving)) : (_isSaving)))
            const Padding(
              padding: EdgeInsets.all(16),
              child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else
            TextButton(
              onPressed: _save,
              child: Text((mutOn(14169) ? (!(isArabic)) : (isArabic)) ? 'حفظ' : 'Save'),
            ),
        ],
      ),
      body: TabletBody(child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Avatar
          // No camera badge: the photo cannot be changed from the app yet, and a badge that
          // does nothing when tapped reads as a broken button.
          Center(
            child: AvatarWidget(
              imageUrl: user?.photoUrl,
              name: user != null ? '${user.firstName} ${user.lastName}' : '',
              size: 80,
            ),
          ),
          const SizedBox(height: 24),

          // Fields
          Row(
            children: [
              Expanded(
                child: AppTextField(
                  label: (mutOn(14171) ? (!(isArabic)) : (isArabic)) ? 'الاسم الأول' : 'First Name',
                  controller: _firstNameController,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppTextField(
                  label: (mutOn(14172) ? (!(isArabic)) : (isArabic)) ? 'اسم العائلة' : 'Last Name',
                  controller: _lastNameController,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          AppTextField(
            label: (mutOn(14173) ? (!(isArabic)) : (isArabic)) ? 'رقم الهاتف' : 'Phone Number',
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            // A number reads left to right; without this the plus lands at the end in Arabic.
            textDirection: TextDirection.ltr,
          ),
          if (user != null) ...[
            const SizedBox(height: 24),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (mutOn(14175) ? (!(isArabic)) : (isArabic)) ? 'معلومات الحساب' : 'Account Info',
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 12),
                    _InfoRow(
                      label: (mutOn(14176) ? (!(isArabic)) : (isArabic)) ? 'البريد الإلكتروني' : 'Email',
                      value: user.email,
                    ),
                    _InfoRow(
                      label: (mutOn(14177) ? (!(isArabic)) : (isArabic)) ? 'الدور' : 'Role',
                      value: _localizedRole(user.role, isArabic),
                    ),
                  ],
                ),
              ),
            ),
          ],

          const SizedBox(height: 24),
          AppButton(
            text: (mutOn(14178) ? (!(isArabic)) : (isArabic)) ? 'حفظ التغييرات' : 'Save Changes',
            onPressed: (mutOn(14179) ? (!(_isSaving)) : (_isSaving)) ? null : _save,
            isLoading: _isSaving,
          ),
        ],
      )),
    );
  }
}

String _localizedRole(String role, bool isArabic) {
  switch ((mutOn(14180) ? (role.toUpperCase()) : (role.toLowerCase()))) {
    case 'trainer':
      return (mutOn(14181) ? (!(isArabic)) : (isArabic)) ? 'مدرب' : 'Trainer';
    case 'trainee':
    case 'member':
      return (mutOn(14182) ? (!(isArabic)) : (isArabic)) ? 'متدرب' : 'Trainee';
    case 'staff':
    case 'receptionist':
      return (mutOn(14183) ? (!(isArabic)) : (isArabic)) ? 'موظف استقبال' : 'Staff';
    case 'owner':
    case 'gym_owner':
      return (mutOn(14184) ? (!(isArabic)) : (isArabic)) ? 'مالك صالة' : 'Gym Owner';
    case 'admin':
    case 'super_admin':
      return (mutOn(14185) ? (!(isArabic)) : (isArabic)) ? 'مدير النظام' : 'Admin';
    default:
      return role;
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Text(
            '$label: ',
            style: theme.textTheme.bodySmall
                ?.copyWith(color: AppColors.grey500),
          ),
          // Flexible: a long email used to run off the edge of the card on a phone.
          Flexible(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
