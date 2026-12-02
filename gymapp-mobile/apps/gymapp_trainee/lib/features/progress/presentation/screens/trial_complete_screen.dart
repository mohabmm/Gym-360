import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';
import '../../../../core/router.dart';
import '../../../membership/presentation/providers/membership_providers.dart';
import '../../../scheduling/presentation/widgets/pt_conversion_widgets.dart';
import '../providers/exercise_progress_providers.dart';

/// The gym's active PT packages (what the owner set up in the staff app), fewest sessions first.
final gymPackageTemplatesProvider = FutureProvider.autoDispose<List<SessionPackageTemplateModel>>((ref) async {
  final gymId = ref.watch(authProvider).valueOrNull?.currentGymId;
  return ref.watch(apiClientProvider).get<List<SessionPackageTemplateModel>>(
        ApiEndpoints.packageTemplates,
        queryParameters: {if (gymId != null) 'gymId': gymId},
        parser: (data) {
          final list = data is Map ? (data['items'] as List? ?? const []) : data as List;
          return list.map((e) => SessionPackageTemplateModel.fromJson(Map<String, dynamic>.from(e as Map))).toList();
        },
      );
});

/// The package the member's "I'm interested" is raised from: the finished trial, else the trial
/// the coach's plan is about, else any trial package.
final trialSourcePackageIdProvider = Provider<String?>((ref) {
  final finished = ref.watch(finishedTrialProvider);
  if (finished != null) return finished.id;
  final recap = ref.watch(myTrialRecapProvider).valueOrNull;
  if (recap != null) return recap.packageId;
  final all = ref.watch(allPackagesProvider).valueOrNull ?? const <SessionPackageModel>[];
  return all.where((p) => p.isTrial).firstOrNull?.id;
});

String _t(BuildContext c, String ar, String en) => Localizations.localeOf(c).languageCode == 'ar' ? ar : en;

/// After the free trial: what it achieved, the coach's plan, the gym's packages (coach's pick
/// marked) and one button that tells the desk which package the member wants.
class TrialCompleteScreen extends ConsumerStatefulWidget {
  const TrialCompleteScreen({super.key});

  @override
  ConsumerState<TrialCompleteScreen> createState() => _TrialCompleteScreenState();
}

class _TrialCompleteScreenState extends ConsumerState<TrialCompleteScreen> {
  String? _selected;

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final recap = ref.watch(myTrialRecapProvider).valueOrNull;
    final coach = recap?.trainerName.trim().isNotEmpty == true ? recap!.trainerName : ref.watch(myCoachNameProvider);
    final board = ref.watch(myExerciseProgressProvider).valueOrNull;
    final templates = ref.watch(gymPackageTemplatesProvider);
    final source = ref.watch(trialSourcePackageIdProvider);
    final text = Theme.of(context).textTheme;

    return RtlScaffold(
      isArabic: isArabic,
      appBar: AppBar(title: Text(_t(context, 'خلصت التجربة 🎉', 'Trial complete 🎉'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (board != null) _TrialSummary(board: board),
          if (recap != null) ...[
            const SizedBox(height: 12),
            _CoachPlan(recap: recap, coach: coach),
          ],
          const SizedBox(height: 16),
          Text(_t(context, 'اختار باقتك', 'Pick your package'), style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          templates.when(
            loading: () => const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator())),
            error: (_, __) => AppErrorWidget(
              message: "Couldn't load the packages",
              messageAr: 'تعذر تحميل الباقات',
              onRetry: () => ref.invalidate(gymPackageTemplatesProvider),
            ),
            data: (list) {
              final active = list.where((t) => t.isActive).toList()..sort((a, b) => a.sessionCount.compareTo(b.sessionCount));
              if (active.isEmpty) {
                return Text(_t(context, 'الاستقبال هيعرض عليك الباقات.', 'The desk will walk you through the packages.'),
                    key: const Key('trial_no_packages'));
              }
              final pick = active.where((t) => t.sessionCount == recap?.recommendedSessions).firstOrNull;
              final selected = _selected ?? pick?.id ?? active[active.length ~/ 2].id;
              return Column(children: [
                for (final t in active)
                  _PackageOption(
                    template: t,
                    selected: t.id == selected,
                    coachPick: identical(t, pick),
                    onTap: () => setState(() => _selected = t.id),
                  ),
                const SizedBox(height: 8),
                if (source != null)
                  InterestButton(
                    key: const Key('trial_continue'),
                    packageId: source,
                    templateId: selected,
                    label: coach == null
                        ? _t(context, 'كمّل مع مدربك', 'Continue with your coach')
                        : _t(context, 'كمّل مع كابتن $coach', 'Continue with Coach $coach'),
                  ),
              ]);
            },
          ),
          const SizedBox(height: 4),
          OutlinedButton.icon(
            key: const Key('trial_message_coach'),
            onPressed: () => context.push(AppRoutes.chat),
            icon: const Icon(Icons.chat_bubble_outline),
            label: Text(_t(context, 'كلّم مدربك الأول', 'Message coach first')),
          ),
          const SizedBox(height: 16),
          const _CarryOver(),
        ],
      ),
    );
  }
}

class _TrialSummary extends StatelessWidget {
  final ExerciseProgressModel board;

  const _TrialSummary({required this.board});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final trial = board.sessions.where((s) => s.isTrialSession).toList();
    final ids = trial.map((s) => s.sessionId).toSet();
    final entries = board.exercises.expand((e) => e.entries).where((e) => ids.contains(e.sessionId));
    final kg = entries.fold(0.0, (sum, e) => sum + (e.volume ?? 0));
    final records = entries.where((e) => e.isPersonalBest).length;
    final strings = ExerciseProgressStrings(Localizations.localeOf(context).languageCode == 'ar');
    Widget stat(String value, String label) => Expanded(
          child: Column(children: [
            Text(value, style: text.headlineSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w900)),
            Text(label, style: text.labelSmall?.copyWith(color: const Color(0xFF94A3B8)), textAlign: TextAlign.center),
          ]),
        );
    return Container(
      key: const Key('trial_summary'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: AppColors.secondary, borderRadius: BorderRadius.circular(24)),
      child: Column(children: [
        Text(_t(context, 'تجربتك بالأرقام', 'Your trial in numbers'),
            style: text.titleMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        Row(children: [
          stat('${trial.length}', _t(context, 'حصص', 'sessions')),
          stat(kg > 0 ? strings.thousands(kg) : '-', _t(context, 'كجم رفعتها', 'kg lifted')),
          stat('$records', _t(context, 'أرقام قياسية', 'records')),
        ]),
      ]),
    );
  }
}

class _CoachPlan extends StatelessWidget {
  final TrialRecapModel recap;
  final String? coach;

  const _CoachPlan({required this.recap, required this.coach});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AppCard(
      key: const Key('trial_coach_plan'),
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
          coach == null ? _t(context, 'خطة مدربك', "Your coach's plan") : _t(context, 'خطة كابتن $coach', "Coach $coach's plan"),
          style: text.titleSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        Text('“${recap.note}”', style: text.bodyMedium?.copyWith(fontStyle: FontStyle.italic)),
        const SizedBox(height: 8),
        Text(_t(context, 'المقترح: ${recap.recommendedSessions} حصة', 'Recommended: ${recap.recommendedSessions} sessions'),
            style: text.labelLarge?.copyWith(color: AppColors.primary, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

class _PackageOption extends StatelessWidget {
  final SessionPackageTemplateModel template;
  final bool selected;
  final bool coachPick;
  final VoidCallback onTap;

  const _PackageOption({required this.template, required this.selected, required this.coachPick, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final perSession = template.sessionCount > 0 ? template.totalPrice / template.sessionCount : 0.0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        key: Key('trial_package_${template.id}'),
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: selected ? AppColors.primary : AppColors.grey300, width: selected ? 2 : 1),
            color: selected ? AppColors.primary.withValues(alpha: 0.05) : null,
          ),
          child: Row(children: [
            Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off,
                color: selected ? AppColors.primary : AppColors.grey500),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(child: Text(template.name, style: text.titleSmall?.copyWith(fontWeight: FontWeight.w800))),
                  if (coachPick) ...[
                    const SizedBox(width: 6),
                    Container(
                      key: const Key('trial_coach_pick'),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(color: AppColors.accentGold, borderRadius: BorderRadius.circular(999)),
                      child: Text(_t(context, 'اختيار المدرب', "Coach's pick"),
                          style: text.labelSmall?.copyWith(fontWeight: FontWeight.w800)),
                    ),
                  ],
                ]),
                Text(
                  _t(context, '${template.sessionCount} حصة · ${NumberFormatter.formatCurrency(Egp(perSession))} للحصة',
                      '${template.sessionCount} sessions · ${NumberFormatter.formatCurrency(Egp(perSession))} / session'),
                  style: text.bodySmall,
                ),
              ]),
            ),
            Text(NumberFormatter.formatCurrency(Egp(template.totalPrice)),
                style: text.titleSmall?.copyWith(fontWeight: FontWeight.w900, color: AppColors.success)),
          ]),
        ),
      ),
    );
  }
}

class _CarryOver extends StatelessWidget {
  const _CarryOver();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final lines = [
      _t(context, 'كل أرقامك وأرقامك القياسية بتكمل معاك', 'All your numbers and records carry over'),
      _t(context, 'نفس المدرب ونفس الخطة', 'Same coach, same plan'),
      _t(context, 'الدفع في الجيم مع الاستقبال', 'You pay at the gym desk'),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final l in lines)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(children: [
            const Icon(Icons.check_circle, color: AppColors.success, size: 18),
            const SizedBox(width: 8),
            Expanded(child: Text(l, style: text.bodyMedium)),
          ]),
        ),
    ]);
  }
}
