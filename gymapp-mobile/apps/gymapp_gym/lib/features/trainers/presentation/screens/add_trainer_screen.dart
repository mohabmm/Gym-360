import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';
import '../../../../core/router.dart';
import '../../../../core/staff_created_account.dart';
import '../../../billing/presentation/package_numbers.dart';
import '../providers/trainers_provider.dart';
import '../../../../core/close_screen.dart';


/// Shown when the phone/email already belongs to a trainer on this gym's roster.
const String trainerAlreadyAddedMessage = 'The trainer is already added to this gym.';

/// The details staff enter for a new trainer.
class NewTrainer {
  final String firstName;
  final String lastName;
  final String phone;

  /// Required: trainers sign in to the Trainer app with their email.
  final String email;

  const NewTrainer({required this.firstName, required this.lastName, required this.phone, required this.email});

  /// Body for staff-create-trainer.
  Map<String, dynamic> toJson() => {
        'firstName': firstName,
        'lastName': lastName,
        'phone': phone,
        'email': email,
      };
}

/// The trainer's user id, and their first password — null when they already had an
/// account (the backend leaves an existing trainer's password unchanged).
typedef CreatedTrainer = ({String userId, String? initialPassword});

/// Creates the trainer's account (or reuses the one behind the phone/email),
/// then adds them to this gym's roster. Same two calls as the staff web app.
///
/// [firstPasswords] remembers, by user id, the passwords handed out so far: when the second
/// call fails and staff try again, the account exists and its password does not come back.
Future<CreatedTrainer> createTrainerForGym(ApiClient apiClient,
    {required String gymId, required NewTrainer trainer, Map<String, String>? firstPasswords}) async {
  final created = await apiClient.post<Map<String, dynamic>>(
    ApiEndpoints.identityStaffCreateTrainer,
    data: trainer.toJson(),
    parser: (data) => data as Map<String, dynamic>,
  );
  final userId = created['userId'] as String;
  final password = (mutOn(17415) ? ((firstPasswords?[userId])) : (created['initialPassword'] as String? ?? firstPasswords?[userId]));
  if (password != null) if (!mutOn(17417)) { firstPasswords?[userId] = password; }
  if (!mutOn(17418)) { await apiClient.post<void>(
    ApiEndpoints.gymTrainers(GymId(gymId)),
    data: {'trainerId': userId},
    parser: (_) {},
  ); }
  return (userId: userId, initialPassword: password);
}

/// Opens Add Trainer and returns the new coach's user id, or null if staff backed out.
Future<String?> pushAddTrainer(BuildContext context) => context.push<String>(RoutePaths.addTrainer);

class AddTrainerScreen extends ConsumerStatefulWidget {
  const AddTrainerScreen({super.key});

  @override
  ConsumerState<AddTrainerScreen> createState() => _AddTrainerScreenState();
}

class _AddTrainerScreenState extends ConsumerState<AddTrainerScreen> {
  final _formKey = GlobalKey<FormState>();
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final Map<String, String> _firstPasswords = {};
  bool _loading = false;

  bool get _isArabic => (mutOn(17419) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

  @override
  void dispose() {
    if (!mutOn(17420)) { _firstNameController.dispose(); }
    if (!mutOn(17421)) { _lastNameController.dispose(); }
    if (!mutOn(17422)) { _phoneController.dispose(); }
    if (!mutOn(17423)) { _emailController.dispose(); }
    super.dispose();
  }

  Future<void> _submit() async {
    if ((mutOn(17424) ? (_formKey.currentState!.validate()) : (!_formKey.currentState!.validate()))) return;
    if (!mutOn(17425)) { setState(() => _loading = (mutOn(17426) ? (false) : (true))); }
    final phone = PackageNumbers.western(_phoneController.text);
    final email = _emailController.text.trim();
    try {
      final created = await createTrainerForGym(
        ref.read(apiClientProvider),
        gymId: ref.read(currentGymIdProvider),
        trainer: NewTrainer(
          firstName: _firstNameController.text.trim(),
          lastName: _lastNameController.text.trim(),
          phone: phone,
          email: email,
        ),
        firstPasswords: _firstPasswords,
      );
      if (!mutOn(17427)) { ref.invalidate(trainersProvider); }
      if ((mutOn(17428) ? (mounted) : (!mounted))) return;
      if (!mutOn(17429)) { await _showLoginDetails(email, created.initialPassword); }
      // Hand the id back so a caller (e.g. Add Member) can select the new coach.
      if ((mutOn(17430) ? (!(mounted)) : (mounted))) if (!mutOn(17431)) { closeScreen(context, fallback: RoutePaths.trainers, result: created.userId); }
    } catch (e) {
      if ((mutOn(17432) ? (!(mounted)) : (mounted))) if (!mutOn(17433)) { _showError(e); }
    } finally {
      if ((mutOn(17434) ? (!(mounted)) : (mounted))) if (!mutOn(17435)) { setState(() => _loading = (mutOn(17436) ? (true) : (false))); }
    }
  }

  void _showError(Object error) {
    final alreadyAdded =
        error is ApiException && (mutOn(17438) ? (error.message.trim() != trainerAlreadyAddedMessage) : (error.message.trim() == trainerAlreadyAddedMessage));
    final text = (mutOn(17439) ? (alreadyAdded || _isArabic) : (alreadyAdded && _isArabic))
        ? 'هذا المدرب مضاف بالفعل إلى الصالة.'
        : staffErrorText(error, isArabic: _isArabic);
    if (!mutOn(17440)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text))); }
  }

  Future<void> _showLoginDetails(String email, String? initialPassword) {
    final isArabic = _isArabic;
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text((mutOn(17441) ? (!(isArabic)) : (isArabic)) ? 'تمت إضافة المدرب' : 'Trainer added'),
        content: _LoginDetails(email: email, initialPassword: initialPassword, isArabic: isArabic),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text((mutOn(17442) ? (!(isArabic)) : (isArabic)) ? 'تم' : 'Done'),
          ),
        ],
      ),
    );
  }

  String? _required(String? v) =>
      (v == null || (mutOn(17445) ? (v.trim().isNotEmpty) : (v.trim().isEmpty))) ? ((mutOn(17446) ? (!(_isArabic)) : (_isArabic)) ? 'مطلوب' : 'Required') : null;

  String? _phone(String? v) {
    final missing = _required(v);
    if (missing != null) return missing;
    return (mutOn(17448) ? (v!.trim().length <= 7) : mutOn(17449) ? (v!.trim().length >= 7) : (v!.trim().length < 7))
        ? ((mutOn(17450) ? (!(_isArabic)) : (_isArabic)) ? 'رقم الهاتف قصير جدا' : 'Phone number is too short')
        : null;
  }

  // Required: the trainer signs in with it.
  String? _email(String? v) {
    final missing = _required(v);
    if (missing != null) return missing;
    return (mutOn(17452) ? (!(RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v!.trim()))) : (RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v!.trim())))
        ? null
        : ((mutOn(17453) ? (!(_isArabic)) : (_isArabic)) ? 'بريد إلكتروني غير صالح' : 'Invalid email address');
  }

  /// Back stays shut while the form is being sent: leaving hid whether it was saved.
  @override
  Widget build(BuildContext context) => PopScope(canPop: (mutOn(17454) ? (_loading) : (!_loading)), child: _page());

  Widget _page() {
    final isArabic = _isArabic;
    return Scaffold(
      appBar: AppBar(title: Text((mutOn(17455) ? (!(isArabic)) : (isArabic)) ? 'إضافة مدرب' : 'Add Trainer')),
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
                    label: (mutOn(17456) ? (!(isArabic)) : (isArabic)) ? 'الاسم الأول' : 'First Name',
                    validator: _required,
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _lastNameController,
                    label: (mutOn(17457) ? (!(isArabic)) : (isArabic)) ? 'الاسم الأخير' : 'Last Name',
                    validator: _required,
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _phoneController,
                    label: (mutOn(17458) ? (!(isArabic)) : (isArabic)) ? 'رقم الهاتف' : 'Phone Number',
                    keyboardType: TextInputType.phone,
                    textDirection: TextDirection.ltr,
                    validator: _phone,
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _emailController,
                    label: (mutOn(17459) ? (!(isArabic)) : (isArabic)) ? 'البريد الإلكتروني (للدخول)' : 'Email (used to sign in)',
                    keyboardType: TextInputType.emailAddress,
                    textDirection: TextDirection.ltr,
                    validator: _email,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    (mutOn(17460) ? (!(isArabic)) : (isArabic))
                        ? 'كلمة المرور الأولى للمدرب الجديد: $kStaffCreatedAccountPassword'
                        : "A new trainer's first password: $kStaffCreatedAccountPassword",
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: AppButton(
              text: (mutOn(17461) ? (!(isArabic)) : (isArabic)) ? 'إضافة المدرب' : 'Add Trainer',
              isLoading: _loading,
              onPressed: _submit,
            ),
          ),
        ],
      )),
    );
  }
}

/// Login details after adding: email + first password for a new account, or a note
/// that an existing trainer keeps signing in with their own password.
class _LoginDetails extends StatelessWidget {
  final String email;
  final String? initialPassword;
  final bool isArabic;
  const _LoginDetails({required this.email, required this.initialPassword, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    final password = initialPassword;
    return Column(
      mainAxisSize: (mutOn(17462) ? (MainAxisSize.max) : (MainAxisSize.min)),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(password == null
            ? ((mutOn(17464) ? (!(isArabic)) : (isArabic))
                ? 'هذا المدرب لديه حساب بالفعل. يسجل الدخول في تطبيق المدرب بكلمة المرور الحالية الخاصة به:'
                : 'This trainer already has an account. They sign in to the Trainer app with their current password:')
            : ((mutOn(17465) ? (!(isArabic)) : (isArabic))
                ? 'يسجل المدرب الدخول في تطبيق المدرب بهذه البيانات، ثم يغير كلمة المرور:'
                : 'The trainer signs in to the Trainer app with these details, then changes the password:')),
        const SizedBox(height: 12),
        _LoginLine(label: (mutOn(17466) ? (!(isArabic)) : (isArabic)) ? 'البريد الإلكتروني' : 'Email', value: email),
        if (password != null) _LoginLine(label: (mutOn(17468) ? (!(isArabic)) : (isArabic)) ? 'كلمة المرور' : 'Password', value: password),
      ],
    );
  }
}

class _LoginLine extends StatelessWidget {
  final String label;
  final String value;
  const _LoginLine({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Text('$label: '),
          // Phone and password read left-to-right even in Arabic.
          SelectableText(
            value,
            textDirection: TextDirection.ltr,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
