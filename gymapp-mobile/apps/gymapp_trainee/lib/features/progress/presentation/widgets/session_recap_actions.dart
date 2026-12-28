import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/reloads.dart';
import '../../../../core/router.dart';
import '../../../scheduling/presentation/providers/scheduling_providers.dart';
import '../../../scheduling/presentation/widgets/pt_conversion_widgets.dart';
import 'my_progress_widgets.dart';

bool _ar(BuildContext context) => Localizations.localeOf(context).languageCode == 'ar';

/// One tap on how the session felt; sent as how hard it was (RPE) and nothing else: a
/// rating the member never gave is not made up for them. "More detail" opens the full form.
class SessionFeelRow extends ConsumerStatefulWidget {
  final String sessionId;

  /// The member already sent feedback for this session.
  final bool alreadySent;

  /// The member already rated the coach for it. How it felt is not a rating: that is still asked.
  final bool alreadyRated;

  const SessionFeelRow({super.key, required this.sessionId, this.alreadySent = false, this.alreadyRated = false});

  /// Label → RPE (1–10) sent to the API.
  static const feels = <(String, String, String, int)>[
    ('😌', 'سهلة', 'Easy', 3),
    ('🙂', 'كويسة', 'Good', 5),
    ('😤', 'صعبة', 'Tough', 7),
    ('🔥', 'نار', 'Brutal', 9),
  ];

  @override
  ConsumerState<SessionFeelRow> createState() => _SessionFeelRowState();
}

class _SessionFeelRowState extends ConsumerState<SessionFeelRow> {
  int? _sending;
  bool _sent = false;

  void _openFeedback() => context.push(AppRoutes.sessionFeedback.replaceFirst(':sessionId', widget.sessionId));

  Future<void> _send(int rpe) async {
    final isArabic = _ar(context);
    final messenger = ScaffoldMessenger.of(context);
    final app = appOf(context);
    setState(() => _sending = rpe);
    try {
      await ref.read(schedulingRepositoryProvider).logMemberFeedback(widget.sessionId, {
        'perceivedExertion': rpe,
      });
      app.invalidate(sessionDetailProvider(widget.sessionId));
      if (mounted) setState(() => _sent = true);
    } catch (_) {
      messenger.showSnackBar(SnackBar(
        content: Text(isArabic ? 'تعذّر الإرسال، حاول مرة أخرى' : 'Could not send, please try again'),
      ));
    } finally {
      if (mounted) setState(() => _sending = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = _ar(context);
    final text = Theme.of(context).textTheme;
    if (_sent || widget.alreadySent) {
      return Container(
        key: const Key('feel_thanks'),
        padding: const EdgeInsets.all(12),
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: AppColors.success.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(children: [
          const Icon(Icons.check_circle, color: AppColors.success, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(isArabic ? 'شكرًا، وصل رأيك لمدربك' : 'Thanks, sent to your coach', style: text.bodyMedium)),
          if (!widget.alreadyRated)
            TextButton(
              key: const Key('feel_rate_coach'),
              onPressed: _openFeedback,
              child: Text(isArabic ? 'قيّم مدربك' : 'Rate your coach'),
            ),
        ]),
      );
    }
    return AppCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(isArabic ? 'الحصة كانت عاملة إزاي؟' : 'How did it feel?',
              style: text.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final (emoji, ar, en, rpe) in SessionFeelRow.feels)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: OutlinedButton(
                      key: Key('feel_$rpe'),
                      style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 10)),
                      onPressed: _sending == null ? () => _send(rpe) : null,
                      child: _sending == rpe
                          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                          : Column(mainAxisSize: MainAxisSize.min, children: [
                              Text(emoji, style: const TextStyle(fontSize: 20)),
                              Text(isArabic ? ar : en, style: text.labelSmall, maxLines: 1),
                            ]),
                    ),
                  ),
                ),
            ],
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              key: const Key('feel_more_detail'),
              onPressed: _openFeedback,
              child: Text(isArabic ? 'تفاصيل أكتر' : 'More detail'),
            ),
          ),
        ],
      ),
    );
  }
}

/// The next step under a recap. During the free trial: "Free session 2 of 3" in segments,
/// "Book session 3" and "See packages". Trial used up without a package: "See packages".
/// Paid package: the renew card when it is nearly used.
class TrialProgressStrip extends ConsumerWidget {
  final ExerciseProgressSummaryModel summary;
  final ExerciseProgressStrings strings;

  const TrialProgressStrip({super.key, required this.summary, required this.strings});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // A package ever bought counts, running or finished: that member renews, the trial is behind them.
    final paid = summary.hasPaidPackage || ref.watch(trialStageOverProvider);
    final canBook = ref.watch(featureFlagsProvider).isEnabled(FeatureFlagKeys.schedulingBooking);
    if (paid || summary.trialSessionsTotal <= 0) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (canBook) ...[
            FilledButton.icon(
              key: const Key('book_next_session'),
              onPressed: () => context.push(AppRoutes.bookSession),
              icon: const Icon(Icons.event_available),
              label: Text(strings.bookNextSession),
            ),
            const SizedBox(height: 12),
          ],
          PackageRenewCard(strings: strings),
        ],
      );
    }

    final isArabic = strings.isArabic;
    final text = Theme.of(context).textTheme;
    final used = summary.trialSessionsUsed.clamp(0, summary.trialSessionsTotal);
    final total = summary.trialSessionsTotal;
    final done = used >= total;
    return Container(
      key: const Key('trial_strip'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.06),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.25)),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            done
                ? (isArabic ? 'خلصت حصصك المجانية 🎉' : 'Free sessions done 🎉')
                : (isArabic ? 'الحصة المجانية $used من $total' : 'Free session $used of $total'),
            style: text.titleSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Row(children: [
            for (var i = 0; i < total; i++)
              Expanded(
                child: Container(
                  height: 6,
                  margin: const EdgeInsetsDirectional.only(end: 4),
                  decoration: BoxDecoration(
                    color: i < used ? AppColors.primary : AppColors.grey100,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
          ]),
          const SizedBox(height: 12),
          if (!done && canBook)
            FilledButton.icon(
              key: const Key('trial_book_next'),
              onPressed: () => context.push(AppRoutes.bookSession),
              icon: const Icon(Icons.event_available),
              label: Text(isArabic ? 'احجز الحصة ${used + 1}' : 'Book session ${used + 1}'),
            ),
          if (done)
            FilledButton(
              key: const Key('trial_see_packages'),
              onPressed: () => context.push(AppRoutes.trialComplete),
              child: Text(isArabic ? 'كمّل مع مدربك' : 'Keep going with your coach'),
            )
          else
            TextButton(
              key: const Key('trial_see_packages'),
              onPressed: () => context.push(AppRoutes.trialComplete),
              child: Text(isArabic ? 'شوف الباقات' : 'See packages'),
            ),
        ],
      ),
    );
  }
}
