import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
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
          _part(context, (mutOn(8339) ? (!(isArabic)) : (isArabic)) ? 'الإصابات' : 'Injuries', form.injuries, careful: true),
          _part(context, (mutOn(8340) ? (!(isArabic)) : (isArabic)) ? 'التاريخ الطبي' : 'Medical History', form.medicalHistory, careful: true),
          _part(context, (mutOn(8341) ? (!(isArabic)) : (isArabic)) ? 'الأدوية' : 'Medications', form.medications, careful: true),
          _part(context, (mutOn(8342) ? (!(isArabic)) : (isArabic)) ? 'الأهداف' : 'Goals', form.goals),
        ],
      );

  Widget _part(BuildContext context, String title, String text, {bool careful = false}) {
    if ((mutOn(8343) ? (!(text.isEmpty)) : mutOn(8344) ? (text.isNotEmpty) : (text.isEmpty))) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: (mutOn(8345) ? (!(careful)) : (careful)) ? AppColors.warning.withValues(alpha: 0.12) : null,
      child: ListTile(
        leading: Icon((mutOn(8346) ? (!(careful)) : (careful)) ? Icons.health_and_safety_outlined : Icons.flag_outlined,
            color: (mutOn(8347) ? (!(careful)) : (careful)) ? AppColors.warning : theme.colorScheme.primary),
        title: Text(title, style: theme.textTheme.labelMedium),
        subtitle: Text(text, style: theme.textTheme.bodyMedium),
      ),
    );
  }
}
