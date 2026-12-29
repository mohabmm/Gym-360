import 'package:flutter/material.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// Four faces, one tap: how the session felt. [sending] is the one on its way to the server;
/// [picked] the one chosen in a form.
class FeelChoices extends StatelessWidget {
  final int? sending;
  final int? picked;
  final ValueChanged<SessionFeel> onPick;

  const FeelChoices({super.key, this.sending, this.picked, required this.onPick});

  @override
  Widget build(BuildContext context) => Row(
        children: [
          for (final feel in SessionFeel.values)
            Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 3), child: _button(context, feel))),
        ],
      );

  Widget _button(BuildContext context, SessionFeel feel) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final chosen = picked == feel.exertion;
    return OutlinedButton(
      key: Key('feel_${feel.exertion}'),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 10),
        backgroundColor: chosen ? AppColors.primary.withValues(alpha: 0.1) : null,
        side: chosen ? const BorderSide(color: AppColors.primary, width: 2) : null,
      ),
      onPressed: sending == null ? () => onPick(feel) : null,
      child: sending == feel.exertion
          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
          : Column(mainAxisSize: MainAxisSize.min, children: [
              Text(feel.emoji, style: const TextStyle(fontSize: 20)),
              Text(feel.label(isArabic: isArabic), style: Theme.of(context).textTheme.labelSmall, maxLines: 1),
            ]),
    );
  }
}
