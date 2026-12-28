import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/coach_lists.dart';
import '../../../clients/presentation/providers/client_providers.dart';
import '../../../revenue/presentation/providers/revenue_providers.dart';
import 'finished_packages.dart';
import 'send_plan_sheet.dart';
import 'sent_trial_plans.dart';

export 'send_plan_sheet.dart';
export 'sent_trial_plans.dart';

bool _isArabic(BuildContext context) => Localizations.localeOf(context).languageCode == 'ar';

/// Trials whose free sessions are used up while the client never had a paid package with this coach.
/// A client who bought one and finished it is asked to renew instead (see [finishedPackagesProvider]).
final finishedTrialsProvider = Provider.autoDispose<List<SessionPackageModel>>((ref) {
  final all = ref.watch(allClientPackagesProvider).valueOrNull ?? const <SessionPackageModel>[];
  return all
      .where((p) => p.isTrial && p.status.toLowerCase() == 'exhausted')
      .where((p) => sessionsLeftFor(all, p.memberId) == ClientSessionsLeft.finishedTrial)
      .toList();
});

/// pt.trial_recap — "Trials to follow up": each finished trial with a "Send plan" button.
/// Renders nothing when there are none.
class FinishedTrialsPanel extends ConsumerWidget {
  const FinishedTrialsPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trials = ref.watch(finishedTrialsProvider);
    if (trials.isEmpty) return const SizedBox.shrink();
    final isArabic = _isArabic(context);
    final names = ref.watch(clientNameByIdProvider);
    final theme = Theme.of(context);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(isArabic ? 'تجارب انتهت — أرسل الخطة' : 'Finished trials — send the plan',
              style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(
            isArabic ? 'خطة قصيرة منك تزيد فرصة اشتراك العميل.' : 'A short plan from you makes the client far more likely to sign up.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          for (final t in trials)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                Expanded(child: Text(t.memberName ?? names[t.memberId] ?? (isArabic ? 'عميل' : 'Client'), maxLines: 2, overflow: TextOverflow.ellipsis)),
                SendPlanButton(package: t, clientName: t.memberName ?? names[t.memberId] ?? ''),
              ]),
            ),
        ],
      ),
    );
  }
}

/// Opens the plan sheet for a trial: to send it, or, once sent, to read and change it. Renders
/// nothing for paid packages, while pt.trial_recap is off, and until it is known what was sent.
class SendPlanButton extends ConsumerWidget {
  final SessionPackageModel package;
  final String clientName;
  const SendPlanButton({super.key, required this.package, required this.clientName});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!package.isTrial || !ref.watch(isFeatureEnabledProvider(FeatureFlagKeys.ptTrialRecap))) {
      return const SizedBox.shrink();
    }
    final isArabic = _isArabic(context);
    return ref.watch(sentTrialPlansProvider).whenLastData(
          data: (sent) => _button(context, isArabic, sent[package.id]),
          loading: () => const SizedBox.shrink(),
          // Offering "Send" here would send a second plan over one that is already there.
          error: (_, __) => TextButton.icon(
            key: ValueKey('plan-unknown-${package.id}'),
            onPressed: () => ref.invalidate(sentTrialPlansProvider),
            icon: const Icon(Icons.refresh, size: 18),
            label: Text(isArabic ? 'حمّل الخطة تاني' : 'Load the plan again'),
          ),
        );
  }

  Widget _button(BuildContext context, bool isArabic, SentTrialPlan? sent) {
    void open() => showSendPlanSheet(context, SendPlanSheet(packageId: package.id, clientName: clientName, sent: sent));
    if (sent == null) {
      return TextButton.icon(
        onPressed: open,
        icon: const Icon(Icons.send_outlined, size: 18),
        label: Text(isArabic ? 'أرسل الخطة' : 'Send plan'),
      );
    }
    return TextButton.icon(
      key: ValueKey('plan-sent-${package.id}'),
      onPressed: open,
      icon: const Icon(Icons.check, size: 18, color: AppColors.success),
      label: Text(isArabic ? 'اتبعتت ${sent.day(isArabic)}' : 'Sent ${sent.day(isArabic)}'),
    );
  }
}
