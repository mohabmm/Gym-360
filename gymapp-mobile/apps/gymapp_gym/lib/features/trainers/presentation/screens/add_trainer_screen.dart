import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/error_text.dart';
import '../../../../core/first_login.dart';
import '../../../../core/providers.dart';
import '../../../../core/router.dart';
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
/// account (the backend leaves an existing trainer's password unchanged). [listError] is what
/// went wrong when a new coach was put on the gym's list.
typedef CreatedTrainer = ({String userId, String? initialPassword, Object? listError});

/// Creates the trainer's account (or reuses the one behind the phone/email),
/// then adds them to this gym's roster. Same two calls as the staff web app.
///
/// A new account's password is said once, so a failure after it does not throw: it comes back
/// with the password. (The account itself also puts the coach on the list, a little later.)
Future<CreatedTrainer> createTrainerForGym(ApiClient apiClient,
    {required String gymId, required NewTrainer trainer}) async {
  final created = await apiClient.post<Map<String, dynamic>>(
    ApiEndpoints.identityStaffCreateTrainer,
    data: trainer.toJson(),
    parser: (data) => data as Map<String, dynamic>,
  );
  final userId = created['userId'] as String;
  final initialPassword = created['initialPassword'] as String?;
  Object? listError;
  try {
    await apiClient.post<void>(
      ApiEndpoints.gymTrainers(GymId(gymId)),
      data: {'trainerId': userId},
      parser: (_) {},
    );
  } catch (e) {
    if (initialPassword == null) rethrow;
    listError = e;
  }
  return (userId: userId, initialPassword: initialPassword, listError: listError);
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
  bool _loading = false;

  bool get _isArabic => Localizations.localeOf(context).languageCode == 'ar';

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    final coach = NewTrainer(
      firstName: _firstNameController.text.trim(),
      lastName: _lastNameController.text.trim(),
      phone: PackageNumbers.western(_phoneController.text),
      email: _emailController.text.trim(),
    );
    try {
      final created = await createTrainerForGym(
        ref.read(apiClientProvider),
        gymId: ref.read(currentGymIdProvider),
        trainer: coach,
      );
      ref.invalidate(trainersProvider);
      if (!mounted) return;
      await _showLogin(coach, created);
      // Hand the id back so a caller (e.g. Add Member) can select the new coach.
      if (mounted) closeScreen(context, fallback: RoutePaths.trainers, result: created.userId);
    } catch (e) {
      if (mounted) _showError(e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _showLogin(NewTrainer coach, CreatedTrainer created) async {
    await showFirstLoginDialog(context, _loginOf(coach, created.initialPassword));
    if (created.listError case final error? when mounted) _showError(error);
  }

  /// Without a password the coach had an account already, and keeps signing in with their own.
  FirstLogin _loginOf(NewTrainer coach, String? initialPassword) => FirstLogin(
        name: '${coach.firstName} ${coach.lastName}',
        email: coach.email,
        phone: coach.phone,
        initialPassword: initialPassword,
        reason: initialPassword == null ? LoginReason.linkedExisting : LoginReason.added,
        app: LoginApp.coach,
      );

  void _showError(Object error) {
    final alreadyAdded =
        error is ApiException && error.message.trim() == trainerAlreadyAddedMessage;
    final text = alreadyAdded && _isArabic
        ? 'هذا المدرب مضاف بالفعل إلى الجيم.'
        : staffErrorText(error, isArabic: _isArabic);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  String? _required(String? v) =>
      (v == null || v.trim().isEmpty) ? (_isArabic ? 'مطلوب' : 'Required') : null;

  String? _phone(String? v) {
    final missing = _required(v);
    if (missing != null) return missing;
    return v!.trim().length < 7
        ? (_isArabic ? 'رقم الهاتف قصير جدا' : 'Phone number is too short')
        : null;
  }

  // Required: the trainer signs in with it.
  String? _email(String? v) {
    final missing = _required(v);
    if (missing != null) return missing;
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v!.trim())
        ? null
        : (_isArabic ? 'بريد إلكتروني غير صالح' : 'Invalid email address');
  }

  /// Back stays shut while the form is being sent: leaving hid whether it was saved.
  @override
  Widget build(BuildContext context) => PopScope(canPop: !_loading, child: _page());

  Widget _page() {
    final isArabic = _isArabic;
    return Scaffold(
      appBar: AppBar(title: Text(isArabic ? 'إضافة مدرب' : 'Add Trainer')),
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
                    validator: _required,
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _lastNameController,
                    label: isArabic ? 'الاسم الأخير' : 'Last Name',
                    validator: _required,
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _phoneController,
                    label: isArabic ? 'رقم الهاتف' : 'Phone Number',
                    keyboardType: TextInputType.phone,
                    textDirection: TextDirection.ltr,
                    validator: _phone,
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _emailController,
                    label: isArabic ? 'البريد الإلكتروني (للدخول)' : 'Email (used to sign in)',
                    keyboardType: TextInputType.emailAddress,
                    textDirection: TextDirection.ltr,
                    validator: _email,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    isArabic
                        ? 'المدرب بياخد كلمة مرور خاصة بيه، وهتظهر لك مرة واحدة بعد الإضافة.'
                        : 'The trainer gets a password of their own. You see it once, after adding them.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: AppButton(
              text: isArabic ? 'إضافة المدرب' : 'Add Trainer',
              isLoading: _loading,
              onPressed: _submit,
            ),
          ),
        ],
      )),
    );
  }
}
