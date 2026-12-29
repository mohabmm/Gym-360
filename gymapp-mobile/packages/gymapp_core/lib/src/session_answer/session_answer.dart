import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// How a session felt, as the member picks it after training; kept on the server as how hard it
/// was, 1 to 10.
enum SessionFeel {
  easy('😌', 'سهلة', 'Easy', 3),
  good('🙂', 'كويسة', 'Good', 5),
  tough('😤', 'صعبة', 'Tough', 7),
  brutal('🔥', 'نار', 'Brutal', 9);

  final String emoji;
  final String ar;
  final String en;
  final int exertion;

  const SessionFeel(this.emoji, this.ar, this.en, this.exertion);

  String label({required bool isArabic}) => isArabic ? ar : en;

  /// The word for any [exertion] of 1 to 10; null when the member did not say.
  static SessionFeel? of(int? exertion) =>
      exertion == null ? null : values.lastWhere((f) => exertion >= f.exertion - 1, orElse: () => easy);
}

/// What the member said about one session, on the coach's and the desk's screens:
/// "رأي العميل: صعبة" and their note word for word. Nothing when they said nothing.
class SessionAnswerView extends StatelessWidget {
  final int? exertion;
  final String? note;

  const SessionAnswerView({super.key, required this.exertion, required this.note});

  static bool hasAny(int? exertion, String? note) => exertion != null || (note?.trim().isNotEmpty ?? false);

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final text = Theme.of(context).textTheme;
    final feel = SessionFeel.of(exertion)?.label(isArabic: isArabic);
    final words = note?.trim() ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (feel != null)
          Text(isArabic ? 'الحصة بالنسبة للعميل: $feel' : 'For the client it was: $feel', style: text.bodySmall),
        if (words.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.chat_bubble_outline, size: 16, color: AppColors.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(isArabic ? '«$words»' : '"$words"',
                    style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
              ),
            ]),
          ),
      ],
    );
  }
}
