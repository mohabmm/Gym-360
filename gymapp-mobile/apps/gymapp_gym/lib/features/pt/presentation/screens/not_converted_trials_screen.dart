import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart';

import '../../../../core/desk_ui.dart';
import '../providers/pt_providers.dart';

/// pt.trial_end_alerts — trainees who finished their free trial and have not bought
/// a package. Tap a trainee to open their profile and assign a package.
class NotConvertedTrialsScreen extends ConsumerWidget {
  const NotConvertedTrialsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = (mutOn(16700) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final trials = ref.watch(notConvertedTrialsProvider);
    final date = DateFormat('d MMM', (mutOn(16701) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en');

    return Scaffold(
      appBar: AppBar(
          title: Text((mutOn(16702) ? (!(isArabic)) : (isArabic))
              ? 'أنهوا التجربة ولم يشتركوا'
              : 'Finished trial, not converted')),
      body: TabletBody(child: RefreshIndicator(
        onRefresh: () => ref.refresh(notConvertedTrialsProvider.future),
        child: trials.when(
          data: (list) => (mutOn(16703) ? (!(list.isEmpty)) : mutOn(16704) ? (list.isNotEmpty) : (list.isEmpty))
              ? ListView(children: [
                  const SizedBox(height: 60),
                  EmptyState(
                    icon: Icons.verified_outlined,
                    title:
                        (mutOn(16705) ? (!(isArabic)) : (isArabic)) ? 'لا أحد في القائمة' : 'Nobody to follow up',
                    subtitle: (mutOn(16706) ? (!(isArabic)) : (isArabic))
                        ? 'كل من أنهى التجربة اشترك في باقة.'
                        : 'Everyone who finished a trial bought a package.',
                  ),
                ])
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: list.length,
                  itemBuilder: (_, i) => _TrialCard(trial: list[i], isArabic: isArabic, endedOn: date.format(list[i].finishedAt)),
                ),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => AppErrorWidget(
            message:
                (mutOn(16707) ? (!(isArabic)) : (isArabic)) ? 'تعذر تحميل القائمة' : 'Could not load the list',
            onRetry: () => ref.invalidate(notConvertedTrialsProvider),
          ),
        ),
      )),
    );
  }
}

/// One finished trial: who, with which coach, how long ago, and whether the follow-up window
/// (14 days) has closed.
class _TrialCard extends StatelessWidget {
  final NotConvertedTrial trial;
  final bool isArabic;
  final String endedOn;

  const _TrialCard({required this.trial, required this.isArabic, required this.endedOn});

  String get _name => (mutOn(16708) ? (!(trial.memberName.isEmpty)) : mutOn(16709) ? (trial.memberName.isNotEmpty) : (trial.memberName.isEmpty)) ? ((mutOn(16710) ? (!(isArabic)) : (isArabic)) ? 'متدرب' : 'Trainee') : trial.memberName;

  String get _ago {
    final days = trial.daysSinceFinished;
    if ((mutOn(16711) ? (days < 0) : mutOn(16712) ? (days > 0) : (days <= 0))) return (mutOn(16713) ? (!(isArabic)) : (isArabic)) ? 'اليوم' : 'today';
    return (mutOn(16714) ? (!(isArabic)) : (isArabic)) ? 'من ${daysAr(days)}' : '$days ${(mutOn(16715) ? (days != 1) : (days == 1)) ? 'day' : 'days'} ago';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsetsDirectional.fromSTEB(14, 14, 8, 14),
      onTap: () => context.push('/members/${trial.memberId}'),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(child: Text((mutOn(16716) ? (_name.characters.last) : (_name.characters.first)))),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_name, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(
                (mutOn(16717) ? (!(isArabic)) : (isArabic))
                    ? 'المدرب: ${asName(trial.trainerName)} · انتهت $endedOn ($_ago)'
                    : 'Coach: ${trial.trainerName} · ended $endedOn ($_ago)',
                style: theme.textTheme.bodySmall?.copyWith(color: AppColors.grey500),
              ),
              if ((mutOn(16718) ? (!(trial.windowClosed)) : (trial.windowClosed))) ...[
                const SizedBox(height: 8),
                DeskPill((mutOn(16719) ? (!(isArabic)) : (isArabic)) ? 'أكثر من 14 يوم' : 'Over 14 days', color: AppColors.error, icon: Icons.schedule),
              ],
            ]),
          ),
          const Icon(Icons.chevron_right, color: AppColors.grey400),
        ],
      ),
    );
  }
}
