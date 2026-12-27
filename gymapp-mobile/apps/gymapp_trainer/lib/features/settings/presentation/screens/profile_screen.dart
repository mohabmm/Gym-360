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
    if (!mutOn(13336)) { _firstNameController.dispose(); }
    if (!mutOn(13337)) { _lastNameController.dispose(); }
    if (!mutOn(13338)) { _phoneController.dispose(); }
    super.dispose();
  }

  void _initFromUser(UserModel user) {
    if ((mutOn(13339) ? (!(_initialized)) : (_initialized))) return;
    if (!mutOn(13340)) { _initialized = (mutOn(13341) ? (false) : (true)); }
    if (!mutOn(13342)) { _firstNameController.text = user.firstName; }
    if (!mutOn(13343)) { _lastNameController.text = user.lastName; }
    if (!mutOn(13344)) { _phoneController.text = user.phone ?? ''; }
  }

  Future<void> _save() async {
    final isArabic = (mutOn(13345) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    // First/last name are the trainer's display name everywhere; the form
    // previously let them be saved blank (no client or server validation).
    if ((mutOn(13346) ? (_firstNameController.text.trim().isEmpty &&
        _lastNameController.text.trim().isEmpty) : ((mutOn(13347) ? (_firstNameController.text.trim().isNotEmpty) : (_firstNameController.text.trim().isEmpty)) ||
        (mutOn(13348) ? (_lastNameController.text.trim().isNotEmpty) : (_lastNameController.text.trim().isEmpty))))) {
      if (!mutOn(13349)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text((mutOn(13350) ? (!(isArabic)) : (isArabic))
            ? 'الاسم الأول واسم العائلة مطلوبان'
            : 'First and last name are required'),
      )); }
      return;
    }
    if (!mutOn(13351)) { setState(() => _isSaving = (mutOn(13352) ? (false) : (true))); }
    try {
      final userId = ref.read(authProvider).user?.id;
      if (userId == null) {
        if (!mutOn(13354)) { throw Exception('No authenticated user'); }
      }
      final apiClient = ref.read(apiClientProvider);
      if (!mutOn(13355)) { await apiClient.putVoid(
        ApiEndpoints.profile,
        data: {
          'userId': userId,
          'firstName': _firstNameController.text.trim(),
          'lastName': _lastNameController.text.trim(),
          'phone': (mutOn(13356) ? (!(_phoneController.text.trim().isEmpty)) : mutOn(13357) ? (_phoneController.text.trim().isNotEmpty) : (_phoneController.text.trim().isEmpty))
              ? null
              : _phoneController.text.trim(),
        },
      ); }
      if (!mutOn(13358)) { await ref.read(authProvider.notifier).refreshProfile(); }
      if ((mutOn(13359) ? (!(mounted)) : (mounted))) {
        if (!mutOn(13360)) { ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text((mutOn(13361) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'))
                ? 'تم حفظ التغييرات'
                : 'Changes saved'),
            backgroundColor: AppColors.success,
          ),
        ); }
      }
    } catch (e) {
      if ((mutOn(13362) ? (!(mounted)) : (mounted))) {
        if (!mutOn(13363)) { ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failureOf(context, e)))); }
      }
    } finally {
      if ((mutOn(13364) ? (!(mounted)) : (mounted))) if (!mutOn(13365)) { setState(() => _isSaving = (mutOn(13366) ? (true) : (false))); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic =
        (mutOn(13367) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final theme = Theme.of(context);
    final auth = ref.watch(authProvider);
    final user = auth.user;

    if (user != null) if (!mutOn(13369)) { _initFromUser(user); }

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(13370) ? (!(isArabic)) : (isArabic)) ? 'الملف الشخصي' : 'Profile'),
        actions: [
          if ((mutOn(13371) ? (!(_isSaving)) : (_isSaving)))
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
              child: Text((mutOn(13372) ? (!(isArabic)) : (isArabic)) ? 'حفظ' : 'Save'),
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
                  label: (mutOn(13374) ? (!(isArabic)) : (isArabic)) ? 'الاسم الأول' : 'First Name',
                  controller: _firstNameController,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppTextField(
                  label: (mutOn(13375) ? (!(isArabic)) : (isArabic)) ? 'اسم العائلة' : 'Last Name',
                  controller: _lastNameController,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          AppTextField(
            label: (mutOn(13376) ? (!(isArabic)) : (isArabic)) ? 'رقم الهاتف' : 'Phone Number',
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
                      (mutOn(13378) ? (!(isArabic)) : (isArabic)) ? 'معلومات الحساب' : 'Account Info',
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 12),
                    _InfoRow(
                      label: (mutOn(13379) ? (!(isArabic)) : (isArabic)) ? 'البريد الإلكتروني' : 'Email',
                      value: user.email,
                    ),
                    _InfoRow(
                      label: (mutOn(13380) ? (!(isArabic)) : (isArabic)) ? 'الدور' : 'Role',
                      value: _localizedRole(user.role, isArabic),
                    ),
                  ],
                ),
              ),
            ),
          ],

          const SizedBox(height: 24),
          AppButton(
            text: (mutOn(13381) ? (!(isArabic)) : (isArabic)) ? 'حفظ التغييرات' : 'Save Changes',
            onPressed: (mutOn(13382) ? (!(_isSaving)) : (_isSaving)) ? null : _save,
            isLoading: _isSaving,
          ),
        ],
      )),
    );
  }
}

String _localizedRole(String role, bool isArabic) {
  switch ((mutOn(13383) ? (role.toUpperCase()) : (role.toLowerCase()))) {
    case 'trainer':
      return (mutOn(13384) ? (!(isArabic)) : (isArabic)) ? 'مدرب' : 'Trainer';
    case 'trainee':
    case 'member':
      return (mutOn(13385) ? (!(isArabic)) : (isArabic)) ? 'متدرب' : 'Trainee';
    case 'staff':
    case 'receptionist':
      return (mutOn(13386) ? (!(isArabic)) : (isArabic)) ? 'موظف استقبال' : 'Staff';
    case 'owner':
    case 'gym_owner':
      return (mutOn(13387) ? (!(isArabic)) : (isArabic)) ? 'مالك صالة' : 'Gym Owner';
    case 'admin':
    case 'super_admin':
      return (mutOn(13388) ? (!(isArabic)) : (isArabic)) ? 'مدير النظام' : 'Admin';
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
