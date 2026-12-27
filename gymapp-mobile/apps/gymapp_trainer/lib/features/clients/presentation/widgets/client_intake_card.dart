import 'package:flutter/material.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../data/intake_form.dart';

/// The client's intake form on their page: what the coach has to be careful with first (injuries,
/// illnesses, medicines), then what the client wants. Parts left empty are not shown.
class ClientIntakeCard extends StatelessWidget {
  final IntakeForm form;
  final bool isArabic;

  const ClientIntakeCard({super.key, required this.form, required this.isArabic});

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _part(context, isArabic ? 'الإصابات' : 'Injuries', form.injuries, careful: true),
          _part(context, isArabic ? 'التاريخ الطبي' : 'Medical History', form.medicalHistory, careful: true),
          _part(context, isArabic ? 'الأدوية' : 'Medications', form.medications, careful: true),
          _part(context, isArabic ? 'الأهداف' : 'Goals', form.goals),
        ],
      );

  Widget _part(BuildContext context, String title, String text, {bool careful = false}) {
    if (text.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: careful ? AppColors.warning.withValues(alpha: 0.12) : null,
      child: ListTile(
        leading: Icon(careful ? Icons.health_and_safety_outlined : Icons.flag_outlined,
            color: careful ? AppColors.warning : theme.colorScheme.primary),
        title: Text(title, style: theme.textTheme.labelMedium),
        subtitle: Text(text, style: theme.textTheme.bodyMedium),
      ),
    );
  }
}
