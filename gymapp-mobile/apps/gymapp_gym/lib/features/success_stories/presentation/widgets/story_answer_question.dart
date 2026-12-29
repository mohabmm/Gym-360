import 'package:flutter/material.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// Asks before a story is refused or taken down, with a line to the member if the gym wants one.
/// Answers the line (empty when none), or null when they changed their mind.
Future<String?> askWhyNotShown(BuildContext context, {required bool isShown}) =>
    showDialog<String>(context: context, builder: (_) => _WhyNotShown(isShown: isShown));

class _WhyNotShown extends StatefulWidget {
  final bool isShown;

  const _WhyNotShown({required this.isShown});

  @override
  State<_WhyNotShown> createState() => _WhyNotShownState();
}

class _WhyNotShownState extends State<_WhyNotShown> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final s = SuccessStoryStrings(isArabic);
    return AlertDialog(
      scrollable: true,
      title: Text(widget.isShown ? s.takeDownQuestion : s.rejectQuestion),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(widget.isShown ? s.takeDownExplained : s.rejectExplained),
        const SizedBox(height: 16),
        AppTextField(
          key: const Key('story_reason'),
          controller: _reason,
          label: s.reasonLabel,
          maxLines: 3,
          maxLength: SuccessStoryApi.longestReason,
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(isArabic ? 'إلغاء' : 'Cancel')),
        FilledButton(
          key: const Key('story_reason_confirm'),
          style: FilledButton.styleFrom(backgroundColor: AppColors.error),
          onPressed: () => Navigator.of(context).pop(_reason.text.trim()),
          child: Text(widget.isShown ? s.takeDown : s.reject),
        ),
      ],
    );
  }
}
