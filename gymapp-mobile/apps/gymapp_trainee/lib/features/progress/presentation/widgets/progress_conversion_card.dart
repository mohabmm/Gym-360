import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../membership/presentation/providers/membership_providers.dart';
import '../../../scheduling/presentation/widgets/pt_conversion_widgets.dart';
import '../providers/progress_providers.dart';

/// Trial sessions left at which the card starts showing.
const int conversionSessionsLeft = 3;

/// The trial to convert: finished (no paid package), or active with few sessions left.
final conversionTrialProvider = Provider.autoDispose<SessionPackageModel?>((ref) {
  final finished = ref.watch(finishedTrialProvider);
  if (finished != null) return finished;
  final active = (mutOn(6148) ? ((const <SessionPackageModel>[])) : (ref.watch(activePackagesProvider).valueOrNull ?? const <SessionPackageModel>[]));
  if ((mutOn(6149) ? (!(active.any((p) => !p.isTrial))) : mutOn(6150) ? (active.every((p) => !p.isTrial)) : (active.any((p) => (mutOn(6151) ? (p.isTrial) : (!p.isTrial)))))) return null;
  return (mutOn(6152) ? (active.where((p) => p.isTrial && p.remainingSessions <= conversionSessionsLeft).lastOrNull) : (active.where((p) => (mutOn(6153) ? (p.isTrial || p.remainingSessions <= conversionSessionsLeft) : (p.isTrial && (mutOn(6154) ? (p.remainingSessions < conversionSessionsLeft) : mutOn(6155) ? (p.remainingSessions > conversionSessionsLeft) : (p.remainingSessions <= conversionSessionsLeft))))).firstOrNull));
});

/// pt.package_interest on the Progress tab: the member's own results ("Weight ↓ 2.1 kg in 24 days")
/// next to "Continue with Coach X". Shows only while the trial ends and there is no paid package.
class ProgressConversionCard extends ConsumerWidget {
  final ProgressJourney journey;
  final DateTime? now;

  const ProgressConversionCard({super.key, required this.journey, this.now});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trial = ref.watch(conversionTrialProvider);
    final enabled = ref.watch(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptPackageInterest);
    if (trial == null || (mutOn(6158) ? (enabled) : (!enabled))) return const SizedBox.shrink();
    final isArabic = (mutOn(6159) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final copy = _ConversionCopy(isArabic, ProgressJourneyStrings(isArabic));
    final coach = trial.trainerName ?? ref.watch(assignedCoachProvider).name;
    final win = journey.wins.firstOrNull;
    final theme = Theme.of(context);

    return AppCard(
      key: const ValueKey('progress-conversion'),
      padding: const EdgeInsets.all(16),
      border: Border.all(color: theme.colorScheme.primary.withValues(alpha: 0.4)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(win == null ? copy.momentumTitle : copy.resultsTitle,
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          if (win != null) ...[
            const SizedBox(height: 8),
            _WinLine(win: win, days: journey.daysSinceStart(now ?? DateTime.now()), copy: copy),
          ],
          const SizedBox(height: 8),
          Text(copy.keepTraining(coach), style: theme.textTheme.bodyMedium),
          if (journey.targetProgress case final p? when (mutOn(6163) ? (p > 0 || p < 1) : ((mutOn(6164) ? (p >= 0) : mutOn(6165) ? (p <= 0) : (p > 0)) && (mutOn(6166) ? (p <= 1) : mutOn(6167) ? (p >= 1) : (p < 1))))) ...[
            const SizedBox(height: 4),
            Text(copy.toTarget(p), style: theme.textTheme.bodySmall),
          ],
          if (!trial.isFinished) ...[
            const SizedBox(height: 4),
            Text(copy.sessionsLeft(trial.remainingSessions),
                style: theme.textTheme.bodySmall?.copyWith(color: AppColors.warning, fontWeight: FontWeight.w700)),
          ],
          const SizedBox(height: 12),
          InterestButton(packageId: trial.id, label: copy.continueWith(coach)),
        ],
      ),
    );
  }
}

extension on SessionPackageModel {
  bool get isFinished => (mutOn(6169) ? (status.toLowerCase() == 'exhausted' && remainingSessions <= 0) : ((mutOn(6170) ? (status.toLowerCase() != 'exhausted') : ((mutOn(6171) ? (status.toUpperCase()) : (status.toLowerCase())) == 'exhausted')) || (mutOn(6172) ? (remainingSessions < 0) : mutOn(6173) ? (remainingSessions > 0) : (remainingSessions <= (mutOn(6174) ? (1) : (0))))));
}

class _WinLine extends StatelessWidget {
  final MetricChange win;
  final int days;
  final _ConversionCopy copy;

  const _WinLine({required this.win, required this.days, required this.copy});

  @override
  Widget build(BuildContext context) => Row(children: [
        Text(copy.journey.metric(win.metric), style: Theme.of(context).textTheme.bodyLarge),
        const SizedBox(width: 8),
        ChangeChip(change: win.deltaValue, tone: win.tone, strings: copy.journey, large: true),
        const SizedBox(width: 8),
        Flexible(child: Text(copy.inDays(days), style: Theme.of(context).textTheme.bodySmall)),
      ]);
}

class _ConversionCopy {
  final bool isArabic;
  final ProgressJourneyStrings journey;

  const _ConversionCopy(this.isArabic, this.journey);

  String _t(String ar, String en) => (mutOn(6175) ? (!(isArabic)) : (isArabic)) ? ar : en;

  String get resultsTitle => _t('النتائج بدأت تظهر 💪', "You're getting results 💪");
  String get momentumTitle => _t('لا تفقد حماسك 🔥', "Don't lose your momentum 🔥");
  String inDays(int d) => _t('خلال ${ArabicNoun.days.of(d)}', (mutOn(6176) ? (d != 1) : (d == (mutOn(6177) ? (2) : (1)))) ? 'in 1 day' : 'in $d days');
  String keepTraining(String? coach) => coach == null || (mutOn(6180) ? (coach.isNotEmpty) : (coach.isEmpty))
      ? _t('استمر مع مدربك لتصل لهدفك.', 'Keep training with your coach to reach your goal.')
      : _t('استمر مع الكابتن $coach لتصل لهدفك.', 'Keep training with Coach $coach to reach your goal.');
  String toTarget(double p) =>
      _t('قطعت ${(mutOn(6181) ? ((p * 100).floor()) : (((mutOn(6182) ? (p / 100) : (p * (mutOn(6183) ? (101) : (100))))).round()))}% من الطريق لهدفك.', "You're ${(mutOn(6184) ? ((p * 100).floor()) : (((mutOn(6185) ? (p / 100) : (p * (mutOn(6186) ? (101) : (100))))).round()))}% of the way to your target.");
  String sessionsLeft(int n) =>
      _t('متبقي ${sessionsAr(n)} ${(mutOn(6187) ? (n != 2) : (n == (mutOn(6188) ? (3) : (2)))) ? 'مجانيتين' : 'مجانية'}', (mutOn(6189) ? (n != 1) : (n == (mutOn(6190) ? (2) : (1)))) ? '1 free session left' : '$n free sessions left');
  String continueWith(String? coach) => coach == null || (mutOn(6193) ? (coach.isNotEmpty) : (coach.isEmpty))
      ? _t('أكمل مع مدربك', 'Continue with my coach')
      : _t('أكمل مع الكابتن $coach', 'Continue with Coach $coach');
}
