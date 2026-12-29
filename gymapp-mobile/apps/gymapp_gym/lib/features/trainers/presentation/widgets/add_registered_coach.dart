import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/desk_ui.dart';
import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';
import '../../../../core/router.dart';
import '../../../billing/presentation/package_numbers.dart';
import '../providers/trainers_provider.dart';

/// Adds a coach who made an account in the coach app and waits. The account names no gym, so nobody
/// is told of it: the desk adds them with what they signed up with. This page used to say "all
/// requests have been processed" while they waited.
class AddRegisteredCoach extends ConsumerStatefulWidget {
  const AddRegisteredCoach({super.key});

  @override
  ConsumerState<AddRegisteredCoach> createState() => _AddRegisteredCoachState();
}

class _AddRegisteredCoachState extends ConsumerState<AddRegisteredCoach> {
  final _contact = TextEditingController();
  bool _busy = false;
  String? _problem;

  bool get _isArabic => Localizations.localeOf(context).languageCode == 'ar';

  @override
  void dispose() {
    _contact.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final contact = PackageNumbers.western(_contact.text.trim());
    if (contact.isEmpty) {
      setState(() => _problem = _isArabic ? 'اكتب رقمه أو إيميله الأول.' : 'Write their phone or email first.');
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final isArabic = _isArabic;
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      final coach = await ref.read(apiClientProvider).post<Map<String, dynamic>>(
            ApiEndpoints.identityStaffAddRegisteredTrainer,
            data: {'contact': contact},
            parser: (data) => data as Map<String, dynamic>,
          );
      ref.invalidate(trainersProvider);
      final name = coachTitle('${coach['firstName']} ${coach['lastName']}', isArabic: isArabic);
      messenger.showSnackBar(SnackBar(
        content: Text(isArabic ? '$name بقى في الجيم، وهيدخل التطبيق بكلمة المرور بتاعته.' : '$name is in the gym now, and signs in with their own password.'),
      ));
      if (mounted) context.pushReplacement('/trainers/${coach['userId']}');
    } catch (e) {
      if (mounted) setState(() => _problem = staffErrorText(e, isArabic: isArabic));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
        Text(_isArabic
            ? 'لو مدرب عمل حساب بنفسه على تطبيق المدربين ومستني، اكتب الرقم أو الإيميل اللي سجّل بيه وهيدخل على طول.'
            : 'If a coach made an account in the coach app and is waiting, write the phone or email they signed up with and they are in.'),
        const SizedBox(height: 16),
        AppTextField(
          key: const ValueKey('registered-coach-contact'),
          controller: _contact,
          label: _isArabic ? 'رقمه أو إيميله' : 'Their phone or email',
          keyboardType: TextInputType.emailAddress,
          textDirection: TextDirection.ltr,
        ),
        if (_problem != null) FormProblem(_problem!),
        const SizedBox(height: 16),
        AppButton(
          key: const ValueKey('add-registered-coach'),
          text: _isArabic ? 'ضيفه للجيم' : 'Add to the gym',
          isLoading: _busy,
          onPressed: _busy ? null : _add,
        ),
        const SizedBox(height: 8),
        AppButton.text(
          text: _isArabic ? 'لسه ماعندوش حساب؟ إضافة مدرب' : 'No account yet? Add Trainer',
          onPressed: () => context.push(RoutePaths.addTrainer),
        ),
      ]);
}
