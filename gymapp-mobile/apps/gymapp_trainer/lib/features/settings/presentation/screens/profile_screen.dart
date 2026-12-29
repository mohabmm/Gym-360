import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';
import '../../../../core/unsaved_guard.dart';
import '../../data/my_client_page.dart';
import '../widgets/my_client_page_fields.dart';
import '../widgets/my_photo.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _clientPage = MyClientPageForm();
  bool _isSaving = false;
  bool _initialized = false;

  /// What the server has, to know what leaving the page would lose.
  List<String> _saved = const ['', '', ''];

  List<String> get _typed =>
      [for (final c in [_firstNameController, _lastNameController, _phoneController]) c.text.trim()];

  void _markSaved() => setState(() => _saved = _typed);

  @override
  void initState() {
    super.initState();
    Future.microtask(_readPhone);
  }

  /// The answer to a sign-in carries no phone: read the profile, so the coach sees the number the
  /// gym has. What they typed meanwhile stays.
  Future<void> _readPhone() async {
    if (_phoneOf(ref.read(authProvider).user).isNotEmpty) return;
    await ref.read(authProvider.notifier).refreshProfile();
    if (!mounted || _phoneController.text.isNotEmpty) return;
    final phone = _phoneOf(ref.read(authProvider).user);
    _saved = [..._saved.take(2), phone];
    _phoneController.text = phone;
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _phoneController.dispose();
    _clientPage.dispose();
    super.dispose();
  }

  /// The coach's number. The server stores a made-up "+999…" for someone who registered without one.
  static String _phoneOf(UserModel? user) {
    final phone = user?.phone ?? '';
    return phone.startsWith('+999') ? '' : phone;
  }

  void _initFromUser(UserModel user) {
    if (_initialized) return;
    _initialized = true;
    _firstNameController.text = user.firstName;
    _lastNameController.text = user.lastName;
    _phoneController.text = _phoneOf(user);
    _saved = _typed;
  }

  /// What the coach can put right, in Arabic (the server's own sentences are English).
  static const _reasonsAr = {
    'User.InvalidPhoneNumber': 'رقم الموبايل مش مكتوب صح.',
    'User.PhoneUsedByAnotherAccount': 'الرقم ده مستخدم في حساب تاني.',
  };

  Future<void> _save() async {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    // First/last name are the trainer's display name everywhere; the form
    // previously let them be saved blank (no client or server validation).
    if (_firstNameController.text.trim().isEmpty ||
        _lastNameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(isArabic
            ? 'الاسم الأول واسم العائلة مطلوبان'
            : 'First and last name are required'),
      ));
      return;
    }
    // The server reads an empty phone as "unchanged": the coach would be told it was saved.
    final hadPhone = _phoneOf(ref.read(authProvider).user).isNotEmpty;
    if (hadPhone && _phoneController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(isArabic ? 'اكتب رقم موبايلك' : 'Enter your phone number'),
      ));
      return;
    }
    setState(() => _isSaving = true);
    try {
      final userId = ref.read(authProvider).user?.id;
      if (userId == null) {
        throw Exception('No authenticated user');
      }
      final apiClient = ref.read(apiClientProvider);
      await apiClient.putVoid(
        ApiEndpoints.profile,
        data: {
          'userId': userId,
          'firstName': _firstNameController.text.trim(),
          'lastName': _lastNameController.text.trim(),
          'phone': _phoneController.text.trim().isEmpty
              ? null
              : _phoneController.text.trim(),
        },
      );
      if (!mounted) return;
      await _clientPage.save(ProviderScope.containerOf(context, listen: false));
      if (mounted) _markSaved();
      await ref.read(authProvider.notifier).refreshProfile();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(Localizations.localeOf(context).languageCode == 'ar'
                ? 'تم حفظ التغييرات'
                : 'Changes saved'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        final reasonAr = e is ApiException ? _reasonsAr[e.errorCode] : null;
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failureOf(context, e, ar: reasonAr))));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic =
        Localizations.localeOf(context).languageCode == 'ar';
    final theme = Theme.of(context);
    final auth = ref.watch(authProvider);
    final user = auth.user;

    if (user != null) _initFromUser(user);
    final clientPage = ref.watch(myClientPageProvider).valueOrNull;
    if (clientPage != null) _clientPage.fill(clientPage);

    return _asksBeforeLeaving(isArabic, Scaffold(
      appBar: AppBar(
        title: Text(isArabic ? 'الملف الشخصي' : 'Profile'),
        actions: [
          if (_isSaving)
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
              child: Text(isArabic ? 'حفظ' : 'Save'),
            ),
        ],
      ),
      body: TabletBody(child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Center(child: MyPhoto()),
          const SizedBox(height: 24),

          // Fields
          Row(
            children: [
              Expanded(
                child: AppTextField(
                  label: isArabic ? 'الاسم الأول' : 'First Name',
                  controller: _firstNameController,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppTextField(
                  label: isArabic ? 'اسم العائلة' : 'Last Name',
                  controller: _lastNameController,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          AppTextField(
            label: isArabic ? 'رقم الهاتف' : 'Phone Number',
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            // A number reads left to right; without this the plus lands at the end in Arabic.
            textDirection: TextDirection.ltr,
          ),
          MyClientPageFields(form: _clientPage),
          if (user != null) ...[
            const SizedBox(height: 24),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isArabic ? 'معلومات الحساب' : 'Account Info',
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 12),
                    _InfoRow(
                      label: isArabic ? 'البريد الإلكتروني' : 'Email',
                      value: user.email,
                    ),
                    _InfoRow(
                      label: isArabic ? 'الدور' : 'Role',
                      value: _localizedRole(user.role, isArabic),
                    ),
                  ],
                ),
              ),
            ),
          ],

          const SizedBox(height: 24),
          AppButton(
            text: isArabic ? 'حفظ التغييرات' : 'Save Changes',
            onPressed: _isSaving ? null : _save,
            isLoading: _isSaving,
          ),
        ],
      )),
    ));
  }

  Widget _asksBeforeLeaving(bool isArabic, Widget page) => ListenableBuilder(
        listenable: Listenable.merge([_firstNameController, _lastNameController, _phoneController, _clientPage.bio, _clientPage.specialities]),
        builder: (_, child) => UnsavedGuard(
          hasUnsaved: !listEquals(_typed, _saved) || _clientPage.hasUnsaved,
          body: isArabic ? 'اللي غيّرته في بياناتك لسه ماتحفظش.' : 'Your changes are not saved yet.',
          isArabic: isArabic,
          child: child!,
        ),
        child: page,
      );
}

String _localizedRole(String role, bool isArabic) {
  switch (role.toLowerCase()) {
    case 'trainer':
      return isArabic ? 'مدرب' : 'Trainer';
    case 'trainee':
    case 'member':
      return isArabic ? 'متدرب' : 'Trainee';
    case 'staff':
    case 'receptionist':
      return isArabic ? 'موظف استقبال' : 'Staff';
    case 'owner':
    case 'gym_owner':
      return isArabic ? 'مالك جيم' : 'Gym Owner';
    case 'admin':
    case 'super_admin':
      return isArabic ? 'مدير النظام' : 'Admin';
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
