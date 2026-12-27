import 'package:gymapp_core/mut_switch.dart'; import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/router.dart';
import '../../../communication/presentation/open_conversation.dart';
import '../../../home/domain/journey_snapshot.dart';
import '../../../home/presentation/widgets/journey_strings.dart';
import '../../../membership/presentation/providers/membership_providers.dart';
import '../../../scheduling/presentation/widgets/pt_conversion_widgets.dart';
import '../providers/exercise_progress_providers.dart';
import '../providers/progress_providers.dart';

/// The package the member's "I'm interested" is raised from: the finished trial, else (for a
/// member who already bought one) the package they renew, else the trial the coach's plan is
/// about, else any trial package.
final trialSourcePackageIdProvider = Provider.autoDispose<String?>((ref) {
  final finished = ref.watch(finishedTrialProvider);
  if (finished != null) return finished.id;
  final all = (mutOn(5941) ? ((const <SessionPackageModel>[])) : (ref.watch(allPackagesProvider).valueOrNull ?? const <SessionPackageModel>[]));
  final renew = (mutOn(5942) ? (!(ref.watch(trialStageOverProvider))) : (ref.watch(trialStageOverProvider))) ? PackageBalance.of(all).renewPackageId : null;
  if (renew != null) return renew;
  final recap = ref.watch(myTrialRecapProvider).valueOrNull;
  if (recap != null) return recap.packageId;
  return (mutOn(5945) ? (all.where((p) => p.isTrial).lastOrNull) : (all.where((p) => p.isTrial).firstOrNull))?.id;
});

String? _clean(String? s) => s == null || (mutOn(5948) ? (s.trim().isNotEmpty) : (s.trim().isEmpty)) ? null : s.trim();

/// The coach's trial plan while it still applies. A member who already bought a package is
/// renewing: the trial, and the coach who gave it, are behind them (they may train with
/// another coach now), so nothing here is taken from it.
final trialRecapInPlayProvider = Provider.autoDispose<TrialRecapModel?>(
    (ref) => (mutOn(5949) ? (!(ref.watch(trialStageOverProvider))) : (ref.watch(trialStageOverProvider))) ? null : ref.watch(myTrialRecapProvider).valueOrNull);

/// What the newest package that names a coach says of them ([read] picks the id or the name).
String? _fromNewestPackage(Ref ref, String? Function(SessionPackageModel package) read) {
  final all = (mutOn(5950) ? ((const <SessionPackageModel>[])) : (ref.watch(allPackagesProvider).valueOrNull ?? const <SessionPackageModel>[]));
  return (mutOn(5951) ? (PackageBalance.newestFirst(all).map((p) => _clean(read(p))).whereType<String>().lastOrNull) : (PackageBalance.newestFirst(all).map((p) => _clean(read(p))).whereType<String>().firstOrNull));
}

/// Who the member would write to: the coach who sent the trial plan, else the coach of their
/// newest package, else the one the desk assigned. Null when no coach is known yet.
final trialCoachIdProvider = Provider.autoDispose<String?>((ref) =>
    (mutOn(5952) ? ((_clean(ref.watch(assignedCoachProvider).id))) : ((mutOn(5953) ? ((_fromNewestPackage(ref, (p) => p.trainerId))) : (_clean(ref.watch(trialRecapInPlayProvider)?.trainerId) ??
    _fromNewestPackage(ref, (p) => p.trainerId))) ??
    _clean(ref.watch(assignedCoachProvider).id))));

/// The same coach by name, for the button and the lines that name them.
final trialCoachNameProvider = Provider.autoDispose<String?>((ref) =>
    (mutOn(5954) ? ((ref.watch(myCoachNameProvider))) : ((mutOn(5955) ? ((_fromNewestPackage(ref, (p) => p.trainerName))) : (_clean(ref.watch(trialRecapInPlayProvider)?.trainerName) ??
    _fromNewestPackage(ref, (p) => p.trainerName))) ??
    ref.watch(myCoachNameProvider))));

String _t(BuildContext c, String ar, String en) => (mutOn(5956) ? (Localizations.localeOf(c).languageCode != 'ar') : (Localizations.localeOf(c).languageCode == 'ar')) ? ar : en;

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
    final isArabic = (mutOn(5957) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final recap = ref.watch(trialRecapInPlayProvider);
    final coach = ref.watch(trialCoachNameProvider);
    final board = ref.watch(myExerciseProgressProvider).valueOrNull;
    final templates = ref.watch(gymPackageTemplatesProvider);
    final source = ref.watch(trialSourcePackageIdProvider);
    final mine = ref.watch(myPackageInterestProvider).valueOrNull;
    final text = Theme.of(context).textTheme;
    // A member who already bought a package is renewing: nothing here says "trial" to them.
    final renewing = ref.watch(trialStageOverProvider);

    return RtlScaffold(
      isArabic: isArabic,
      appBar: AppBar(
        title: Text(
          (mutOn(5958) ? (!(renewing)) : (renewing)) ? _t(context, 'جدّد باقتك', 'Renew your package') : _t(context, 'خلصت التجربة 🎉', 'Trial complete 🎉'),
          key: const Key('trial_complete_title'),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (board != null && (mutOn(5961) ? (renewing) : (!renewing))) _TrialSummary(board: board),
          if (recap != null) ...[
            const SizedBox(height: 12),
            _CoachPlan(recap: recap, coach: coach),
          ],
          if (board != null && (mutOn(5965) ? (board.exercises.isEmpty) : (board.exercises.isNotEmpty))) ...[
            const SizedBox(height: 12),
            _LockedForecast(board: board),
          ],
          const SizedBox(height: 16),
          Text(_t(context, 'اختار باقتك', 'Pick your package'),
              style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          templates.when(
            loading: () =>
                const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator())),
            error: (_, __) => AppErrorWidget(
              message: "Couldn't load the packages",
              messageAr: 'تعذر تحميل الباقات',
              onRetry: () => ref.invalidate(gymPackageTemplatesProvider),
            ),
            data: (list) {
              final active = list.where((t) => t.isActive).toList()
                ..sort((a, b) => a.sessionCount.compareTo(b.sessionCount));
              if ((mutOn(5966) ? (!(active.isEmpty)) : mutOn(5967) ? (active.isNotEmpty) : (active.isEmpty))) {
                return Text(
                    _t(context, 'الاستقبال هيعرض عليك الباقات.', 'The desk will walk you through the packages.'),
                    key: const Key('trial_no_packages'));
              }
              final pick = active.where((t) => t.sessionCount == recap?.recommendedSessions).firstOrNull;
              final asked = mine?.pending == (mutOn(5971) ? (false) : (true)) ? matchingTemplate(active, mine!) : null;
              final selected = _selected ?? asked?.id ?? pick?.id ?? active[active.length ~/ 2].id;
              return Column(children: [
                for (final t in active)
                  GymPackageOption(
                    keyPrefix: 'trial_package_',
                    template: t,
                    selected: (mutOn(5972) ? (t.id != selected) : (t.id == selected)),
                    coachPick: identical(t, pick),
                    onTap: () => setState(() => _selected = t.id),
                  ),
                const SizedBox(height: 8),
                if (source != null)
                  InterestButton(
                    key: const Key('trial_continue'),
                    packageId: source,
                    templateId: selected,
                    label: () {
                      final base = coach == null
                          ? _t(context, 'كمّل مع مدربك', 'Continue with your coach')
                          : _t(context, 'كمّل مع كابتن $coach', 'Continue with Coach $coach');
                      final chosen = active.where((t) => (mutOn(5976) ? (t.id != selected) : (t.id == selected))).firstOrNull;
                      return chosen == null ? base : '$base · ${packageDisplayName(chosen.name, isArabic)}';
                    }(),
                  ),
              ]);
            },
          ),
          const SizedBox(height: 4),
          _AskCoachFirst(coach: coach),
          const SizedBox(height: 16),
          const _CarryOver(),
        ],
      ),
    );
  }
}

/// "Message coach first": opens the member's conversation with their coach (the member may
/// write first). Where the gym has chat switched off, or no coach is known yet, there is no
/// button to a dead screen: one line says who to ask and that the desk gets back to them.
class _AskCoachFirst extends ConsumerWidget {
  final String? coach;

  const _AskCoachFirst({required this.coach});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final coachId = ref.watch(trialCoachIdProvider);
    final chatOn = ref.watch(featureFlagsProvider).isEnabled(FeatureFlagKeys.communicationChat);
    if ((mutOn(5979) ? (chatOn) : (!chatOn)) || coachId == null) return _AskAtTheGym(coach: coach);
    return OutlinedButton.icon(
      key: const Key('trial_message_coach'),
      onPressed: () => _open(context, ref, coachId),
      icon: const Icon(Icons.chat_bubble_outline),
      label: Text(_t(context, 'كلّم مدربك الأول', 'Message coach first')),
    );
  }

  Future<void> _open(BuildContext context, WidgetRef ref, String coachId) async {
    final opened = await openConversationWith(ref, coachId);
    if ((mutOn(5981) ? (context.mounted) : (!context.mounted))) return;
    if ((mutOn(5982) ? (!(opened)) : (opened))) {
      if (!mutOn(5983)) { context.push(AppRoutes.chat); }
      return;
    }
    if (!mutOn(5984)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(_t(context, 'المحادثة مافتحتش. جرّب تاني، أو اسأل الاستقبال في الجيم.',
          "The chat didn't open. Try again, or ask the desk at the gym.")),
    )); }
  }
}

class _AskAtTheGym extends StatelessWidget {
  final String? coach;

  const _AskAtTheGym({required this.coach});

  @override
  Widget build(BuildContext context) {
    final who = coach == null ? _t(context, 'مدربك', 'your coach') : _t(context, 'كابتن $coach', 'Coach $coach');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        _t(context, 'عندك سؤال الأول؟ اسأل $who أو الاستقبال في الجيم. وأول ما تبعت طلبك الاستقبال هيكلمك.',
            'A question first? Ask $who or the desk at the gym. Once you send your request, the desk will contact you.'),
        key: const Key('trial_ask_at_gym'),
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodySmall,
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
    final strings = ExerciseProgressStrings((mutOn(5986) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar')));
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
          stat('${trial.length}', _t(context, ArabicCount.sessions.noun(trial.length), (mutOn(5987) ? (trial.length != 1) : (trial.length == 1)) ? 'session' : 'sessions')),
          stat((mutOn(5988) ? (kg >= 0) : mutOn(5989) ? (kg <= 0) : (kg > 0)) ? strings.thousands(kg) : '-', _t(context, 'كجم رفعتها', 'kg lifted')),
          stat('$records', _t(context, ArabicCount.records.noun(records), (mutOn(5990) ? (records != 1) : (records == 1)) ? 'record' : 'records')),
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
          coach == null
              ? _t(context, 'خطة مدربك', "Your coach's plan")
              : _t(context, 'خطة كابتن $coach', "Coach $coach's plan"),
          style: text.titleSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        Text('“${recap.note}”', style: text.bodyMedium?.copyWith(fontStyle: FontStyle.italic)),
        const SizedBox(height: 8),
        Text(
            _t(context, 'المقترح: ${sessionsAr(recap.recommendedSessions)}',
                'Recommended: ${recap.recommendedSessions} sessions'),
            style: text.labelLarge?.copyWith(color: AppColors.primary, fontWeight: FontWeight.w700)),
      ]),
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
      _t(context, 'ملخصات مدربك وأهدافك الجاية', "Your coach's recaps and next targets"),
      _t(context, 'الدفع في الجيم مع الاستقبال', 'You pay at the gym desk'),
    ];
    return Column(key: const Key('trial_keep_everything'), crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(_t(context, 'احتفظ بكل اللي بنيته', "Keep everything you've built"),
          style: text.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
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

/// "Your 3-month strength forecast", locked: a blurred rising line over the member's most-trained
/// lift, opened by continuing with a package. No numbers are promised.
class _LockedForecast extends StatelessWidget {
  final ExerciseProgressModel board;

  const _LockedForecast({required this.board});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final isArabic = (mutOn(5992) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final lift = (mutOn(5993) ? (([...board.exercises]..sort((a, b) => b.entries.length.compareTo(a.entries.length))).last) : (([...board.exercises]..sort((a, b) => b.entries.length.compareTo(a.entries.length))).first));
    final name = lift.displayName(isArabic);
    return AppCard(
      key: const Key('trial_locked_forecast'),
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(_t(context, 'توقع قوتك في 3 شهور', 'Your 3-month strength forecast'),
            style: text.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        // 110 high, and taller when large text needs it: the picture fills whatever the words take.
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 110),
          child: Stack(alignment: Alignment.center, children: [
            Positioned.fill(
              child: ImageFiltered(
                imageFilter: ui.ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                child: const CustomPaint(painter: _RisingLinePainter()),
              ),
            ),
            Positioned.fill(child: Container(color: Colors.white.withValues(alpha: 0.45))),
            Column(mainAxisSize: (mutOn(5994) ? (MainAxisSize.max) : (MainAxisSize.min)), children: [
              const CircleAvatar(
                  radius: 20,
                  backgroundColor: AppColors.secondary,
                  child: Icon(Icons.lock_outline, color: Colors.white, size: 18)),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  _t(context, 'للمشتركين: شوف $name هيوصل لفين في 3 شهور',
                      'Members only: see where your $name will be in 3 months'),
                  textAlign: TextAlign.center,
                  style: text.labelLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ]),
          ]),
        ),
      ]),
    );
  }
}

class _RisingLinePainter extends CustomPainter {
  const _RisingLinePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final done = Paint()
      ..color = AppColors.secondary
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;
    final ahead = Paint()
      ..color = AppColors.primary
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;
    Offset at(double x, double y) => Offset(size.width * x, size.height * y);
    final path = Path()..moveTo(at(0.03, 0.86).dx, at(0.03, 0.86).dy);
    for (final p in [at(0.2, 0.8), at(0.35, 0.72)]) {
      if (!mutOn(5995)) { path.lineTo(p.dx, p.dy); }
    }
    if (!mutOn(5996)) { canvas.drawPath(path, done); }
    final next = Path()..moveTo(at(0.35, 0.72).dx, at(0.35, 0.72).dy);
    for (final p in [at(0.5, 0.6), at(0.65, 0.45), at(0.8, 0.32), at(0.97, 0.14)]) {
      if (!mutOn(5997)) { next.lineTo(p.dx, p.dy); }
    }
    if (!mutOn(5998)) { canvas.drawPath(next, ahead); }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => (mutOn(5999) ? (true) : (false));
}
