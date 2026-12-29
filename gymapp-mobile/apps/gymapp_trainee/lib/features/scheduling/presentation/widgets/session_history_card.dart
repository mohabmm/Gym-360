import 'package:flutter/material.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart';

import '../../../home/presentation/widgets/journey_strings.dart';
import '../../domain/session_glance.dart';

/// Wording for one logged session on "My sessions".
class SessionCardStrings {
  final bool isArabic;

  const SessionCardStrings(this.isArabic);

  String _t(String ar, String en) => isArabic ? ar : en;
  String get _locale => isArabic ? 'ar' : 'en';

  String day(DateTime at) => DateFormat('d', _locale).format(at);
  String month(DateTime at) => DateFormat('MMM', _locale).format(at);

  /// "الحصة 7 · يوم الدفع" when the coach recorded its exercises, else the coach's focus or a plain name.
  String title(SessionGlance g) {
    final onBoard = g.onBoard;
    if (onBoard != null) return JourneyStrings(isArabic).sessionTitle(onBoard);
    final focus = g.session.focus?.trim() ?? '';
    return focus.isEmpty ? _t('حصة تدريب', 'Training session') : focus;
  }

  /// "الخميس · 6:30 م · كابتن بسّام".
  String when(SessionGlance g) {
    final at = g.session.scheduledAt;
    return [
      DateFormat('EEEE', _locale).format(at),
      DateFormat('h:mm a', _locale).format(at),
      if (g.coach != null) _t('كابتن ${g.coach}', 'Coach ${g.coach}'),
    ].join(' · ');
  }

  String exercises(int n) => _t(ArabicNoun.exercises.of(n), n == 1 ? '1 exercise' : '$n exercises');

  /// "2.4 طن" from a tonne up, else "850 كجم".
  String lifted(double kg) {
    if (kg >= 1000) {
      final tonnes = (kg / 100).round() / 10;
      final text = tonnes == tonnes.truncateToDouble() ? tonnes.toStringAsFixed(0) : tonnes.toStringAsFixed(1);
      return _t('$text طن', '$text t');
    }
    return _t('${kg.round()} كجم', '${kg.round()} kg');
  }

  String records(int n) => _t(ArabicCount.records.of(n), n == 1 ? '1 new record' : '$n new records');

  String get listTitle => _t('الحصص المسجلة', 'Logged sessions');
  String count(int n) => JourneyStrings(isArabic).sessions(n);
}

/// One logged session as a card: the date on a tile, what it was and with whom, and, when the
/// coach recorded the exercises, how many, the kilos lifted and any new record. Read-only.
class SessionHistoryCard extends StatelessWidget {
  final SessionGlance glance;

  /// The member's confirmation state as a short label; empty hides the chip.
  final String status;
  final VoidCallback? onTap;

  const SessionHistoryCard({super.key, required this.glance, this.status = '', this.onTap});

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final s = SessionCardStrings(isArabic);
    final text = Theme.of(context).textTheme;
    return AppCard(
      key: Key('session_card_${glance.session.id}'),
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _DateTile(day: s.day(glance.session.scheduledAt), month: s.month(glance.session.scheduledAt)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.title(glance),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(s.when(glance), style: text.bodySmall?.copyWith(color: context.mutedText)),
                if (glance.hasNumbers || status.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _Facts(glance: glance, strings: s, status: status),
                ],
              ],
            ),
          ),
          if (onTap != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 4, top: 14),
              child: Icon(Icons.chevron_right, color: context.mutedText),
            ),
        ],
      ),
    );
  }
}

class _DateTile extends StatelessWidget {
  final String day;
  final String month;

  const _DateTile({required this.day, required this.month});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    return Container(
      constraints: const BoxConstraints(minWidth: 54),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(color: accent.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(16)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(day,
              style: theme.textTheme.titleLarge?.copyWith(
                color: accent,
                fontWeight: FontWeight.w900,
                height: 1.1,
                fontFeatures: const [FontFeature.tabularFigures()],
              )),
          Text(month, style: theme.textTheme.labelSmall?.copyWith(color: context.accentText, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

/// The session's numbers and its confirmation state as chips that wrap on a narrow phone.
class _Facts extends StatelessWidget {
  final SessionGlance glance;
  final SessionCardStrings strings;
  final String status;

  const _Facts({required this.glance, required this.strings, required this.status});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        if (glance.records > 0)
          FactChip(icon: Icons.emoji_events_rounded, text: strings.records(glance.records), color: AppColors.accentGold),
        if (glance.hasNumbers) FactChip(icon: Icons.fitness_center_rounded, text: strings.exercises(glance.exercises)),
        if (glance.volumeKg > 0) FactChip(icon: Icons.scale_rounded, text: strings.lifted(glance.volumeKg)),
        if (status.isNotEmpty) FactChip(text: status, color: _statusColor(glance.session.memberConfirmation)),
      ],
    );
  }

  static Color? _statusColor(String state) => switch (state) {
        'Pending' => AppColors.warning,
        'Confirmed' => AppColors.success,
        'Reversed' => AppColors.error,
        _ => null,
      };
}

/// A small rounded fact: neutral by default, tinted when [color] is given.
class FactChip extends StatelessWidget {
  final IconData? icon;
  final String text;
  final Color? color;

  const FactChip({super.key, this.icon, required this.text, this.color});

  @override
  Widget build(BuildContext context) {
    final tone = color ?? context.chipText;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color == null ? context.trackFill : color!.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 14, color: tone), const SizedBox(width: 5)],
          Flexible(
            child: Text(text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(color: tone, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}
