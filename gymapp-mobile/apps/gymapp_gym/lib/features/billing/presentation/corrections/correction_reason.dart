import 'package:flutter/material.dart';

/// Why something is put right: the usual reasons, one tap each, or the desk's own words. It is needed,
/// because it stays on the page for everybody at the desk.
class CorrectionReason extends StatelessWidget {
  final TextEditingController controller;
  final List<String> usual;
  final bool enabled;

  const CorrectionReason({super.key, required this.controller, required this.usual, this.enabled = true});

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: 8, children: [
        for (final reason in usual) ActionChip(label: Text(reason), onPressed: enabled ? () => controller.text = reason : null),
      ]),
      const SizedBox(height: 8),
      TextFormField(
        key: const ValueKey('correction-reason'),
        controller: controller,
        maxLength: 300,
        minLines: 1,
        maxLines: 2,
        decoration: InputDecoration(labelText: isArabic ? 'السبب' : 'Reason'),
        validator: (v) => (v ?? '').trim().isEmpty ? (isArabic ? 'اكتب السبب' : 'Write the reason') : null,
      ),
    ]);
  }
}
