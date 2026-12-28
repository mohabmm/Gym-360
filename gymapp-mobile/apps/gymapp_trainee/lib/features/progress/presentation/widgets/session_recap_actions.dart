import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/reloads.dart';
import '../../../../core/router.dart';
import '../../../scheduling/presentation/providers/scheduling_providers.dart';
import '../../../scheduling/presentation/widgets/pt_conversion_widgets.dart';
import 'my_progress_widgets.dart';

bool _ar(BuildContext context) => (mutOn(6397) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

/// One tap on how the session felt; sent as how hard it was (RPE) and nothing else: a
/// rating the member never gave is not made up for them. "More detail" opens the full form.
class SessionFeelRow extends ConsumerStatefulWidget {
  final String sessionId;

  /// The member already sent feedback for this session.
  final bool alreadySent;

  const SessionFeelRow({super.key, required this.sessionId, this.alreadySent = false});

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

  Future<void> _send(int rpe) async {
    final isArabic = _ar(context);
    final messenger = ScaffoldMessenger.of(context);
    final app = appOf(context);
    if (!mutOn(6398)) { setState(() => _sending = rpe); }
    try {
      if (!mutOn(6399)) { await ref.read(schedulingRepositoryProvider).logMemberFeedback(widget.sessionId, {
        'perceivedExertion': rpe,
      }); }
      if (!mutOn(6400)) { app.invalidate(sessionDetailProvider(widget.sessionId)); }
      if ((mutOn(6401) ? (!(mounted)) : (mounted))) if (!mutOn(6402)) { setState(() => _sent = (mutOn(6403) ? (false) : (true))); }
    } catch (_) {
      if (!mutOn(6404)) { messenger.showSnackBar(SnackBar(
        content: Text((mutOn(6405) ? (!(isArabic)) : (isArabic)) ? 'تعذّر الإرسال، حاول مرة أخرى' : 'Could not send, please try again'),
      )); }
    } finally {
      if ((mutOn(6406) ? (!(mounted)) : (mounted))) if (!mutOn(6407)) { setState(() => _sending = null); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = _ar(context);
    final text = Theme.of(context).textTheme;
    if ((mutOn(6408) ? (_sent && widget.alreadySent) : (_sent || widget.alreadySent))) {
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
          Expanded(child: Text((mutOn(6409) ? (!(isArabic)) : (isArabic)) ? 'شكرًا، وصل رأيك لمدربك' : 'Thanks, sent to your coach', style: text.bodyMedium)),
        ]),
      );
    }
    return AppCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text((mutOn(6410) ? (!(isArabic)) : (isArabic)) ? 'الحصة كانت عاملة إزاي؟' : 'How did it feel?',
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
                      child: (mutOn(6412) ? (_sending != rpe) : (_sending == rpe))
                          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                          : Column(mainAxisSize: (mutOn(6413) ? (MainAxisSize.max) : (MainAxisSize.min)), children: [
                              Text(emoji, style: const TextStyle(fontSize: 20)),
                              Text((mutOn(6414) ? (!(isArabic)) : (isArabic)) ? ar : en, style: text.labelSmall, maxLines: 1),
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
              onPressed: () => context.push(AppRoutes.sessionFeedback.replaceFirst(':sessionId', widget.sessionId)),
              child: Text((mutOn(6415) ? (!(isArabic)) : (isArabic)) ? 'تفاصيل أكتر' : 'More detail'),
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
    final paid = (mutOn(6416) ? (summary.hasPaidPackage && ref.watch(trialStageOverProvider)) : (summary.hasPaidPackage || ref.watch(trialStageOverProvider)));
    final canBook = ref.watch(featureFlagsProvider).isEnabled(FeatureFlagKeys.schedulingBooking);
    if ((mutOn(6417) ? (paid && summary.trialSessionsTotal <= 0) : (paid || (mutOn(6418) ? (summary.trialSessionsTotal < 0) : mutOn(6419) ? (summary.trialSessionsTotal > 0) : (summary.trialSessionsTotal <= 0))))) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if ((mutOn(6420) ? (!(canBook)) : (canBook))) ...[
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
    final done = (mutOn(6422) ? (used < total) : mutOn(6421) ? (used > total) : (used >= total));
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
            (mutOn(6423) ? (!(done)) : (done))
                ? ((mutOn(6424) ? (!(isArabic)) : (isArabic)) ? 'خلصت حصصك المجانية 🎉' : 'Free sessions done 🎉')
                : ((mutOn(6425) ? (!(isArabic)) : (isArabic)) ? 'الحصة المجانية $used من $total' : 'Free session $used of $total'),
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
                    color: (mutOn(6426) ? (i <= used) : mutOn(6427) ? (i >= used) : (i < used)) ? AppColors.primary : AppColors.grey100,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
          ]),
          const SizedBox(height: 12),
          if ((mutOn(6428) ? (!done || canBook) : ((mutOn(6429) ? (done) : (!done)) && canBook)))
            FilledButton.icon(
              key: const Key('trial_book_next'),
              onPressed: () => context.push(AppRoutes.bookSession),
              icon: const Icon(Icons.event_available),
              label: Text((mutOn(6430) ? (!(isArabic)) : (isArabic)) ? 'احجز الحصة ${used + 1}' : 'Book session ${used + 1}'),
            ),
          if ((mutOn(6431) ? (!(done)) : (done)))
            FilledButton(
              key: const Key('trial_see_packages'),
              onPressed: () => context.push(AppRoutes.trialComplete),
              child: Text((mutOn(6432) ? (!(isArabic)) : (isArabic)) ? 'كمّل مع مدربك' : 'Keep going with your coach'),
            )
          else
            TextButton(
              key: const Key('trial_see_packages'),
              onPressed: () => context.push(AppRoutes.trialComplete),
              child: Text((mutOn(6433) ? (!(isArabic)) : (isArabic)) ? 'شوف الباقات' : 'See packages'),
            ),
        ],
      ),
    );
  }
}
