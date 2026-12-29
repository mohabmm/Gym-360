import 'package:flutter/material.dart';

import '../models/session_model.dart';
import 'correction_texts.dart';

/// Under a session that was taken back: by whom, when and why. The session itself stays in its list.
class TakenBackNote extends StatelessWidget {
  final SessionTakenBackModel back;

  const TakenBackNote(this.back, {super.key});

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final text = Theme.of(context).textTheme.bodySmall;
    final reason = takenBackReason(back, isArabic: isArabic);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(takenBackText(back, isArabic: isArabic), style: text?.copyWith(fontWeight: FontWeight.w600)),
      if (reason != null) Text(reason, style: text),
    ]);
  }
}
