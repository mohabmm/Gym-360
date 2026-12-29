import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/load_failed.dart';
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
  final all = ref.watch(allPackagesProvider).valueOrNull ?? const <SessionPackageModel>[];
  final renew = ref.watch(trialStageOverProvider) ? PackageBalance.of(all).renewPackageId : null;
  if (renew != null) return renew;
  final recap = ref.watch(myTrialRecapProvider).valueOrNull;
  if (recap != null) return recap.packageId;
  return all.where((p) => p.isTrial).firstOrNull?.id;
});

/// The free trial this page is about, running or used up.
final _trialProvider = Provider.autoDispose<SessionPackageModel?>((ref) {
  final all = ref.watch(allPackagesProvider).valueOrNull ?? const <SessionPackageModel>[];
  return ref.watch(finishedTrialProvider) ?? all.where((p) => p.isTrial).firstOrNull;
});

String? _clean(String? s) => s == null || s.trim().isEmpty ? null : s.trim();

/// The coach's trial plan while it still applies. A member who already bought a package is
/// renewing: the trial, and the coach who gave it, are behind them (they may train with
/// another coach now), so nothing here is taken from it.
final trialRecapInPlayProvider = Provider.autoDispose<TrialRecapModel?>(
    (ref) => ref.watch(trialStageOverProvider) ? null : ref.watch(myTrialRecapProvider).valueOrNull);

/// What the newest package that names a coach says of them ([read] picks the id or the name).
String? _fromNewestPackage(Ref ref, String? Function(SessionPackageModel package) read) {
  final all = ref.watch(allPackagesProvider).valueOrNull ?? const <SessionPackageModel>[];
  return PackageBalance.newestFirst(all).map((p) => _clean(read(p))).whereType<String>().firstOrNull;
}

/// Who the member would write to: the coach who sent the trial plan, else the coach of their
/// newest package, else the one the desk assigned. Null when no coach is known yet.
final trialCoachIdProvider = Provider.autoDispose<String?>((ref) =>
    _clean(ref.watch(trialRecapInPlayProvider)?.trainerId) ??
    _fromNewestPackage(ref, (p) => p.trainerId) ??
    _clean(ref.watch(assignedCoachProvider).id));

/// The same coach by name, for the button and the lines that name them.
final trialCoachNameProvider = Provider.autoDispose<String?>((ref) =>
    _clean(ref.watch(trialRecapInPlayProvider)?.trainerName) ??
    _fromNewestPackage(ref, (p) => p.trainerName) ??
    ref.watch(myCoachNameProvider));

String _t(BuildContext c, String ar, String en) => Localizations.localeOf(c).languageCode == 'ar' ? ar : en;

String _continueLabel(BuildContext context, String? coach) => coach == null
    ? _t(context, 'كمّل مع مدربك', 'Continue with your coach')
    : _t(context, 'كمّل مع كابتن $coach', 'Continue with Coach $coach');

/// The gym shows no packages in the app: the desk offers them, and the member can still say they want to go on.
class _NoPackages extends StatelessWidget {
  final String? coach;
  final String? trialPackageId;

  const _NoPackages({required this.coach, required this.trialPackageId});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(_t(context, 'الاستقبال هيعرض عليك الباقات.', 'The desk will walk you through the packages.'),
            key: const Key('trial_no_packages')),
        if (trialPackageId case final id?) ...[
          const SizedBox(height: 12),
          InterestButton(key: const Key('trial_continue'), packageId: id, label: _continueLabel(context, coach)),
        ],
      ]);
}

/// After the free trial: what it achieved, the coach's plan, the gym's packages (coach's pick
/// marked) and one button that tells the desk which package the member wants.
class TrialCompleteScreen extends ConsumerStatefulWidget {
  const TrialCompleteScreen({super.key});

  @override
  ConsumerState<TrialCompleteScreen> createState() => _TrialCompleteScreenState();
}

class _TrialCompleteScreenState extends ConsumerState<TrialCompleteScreen> {
  String? _selected;

  /// The coach may send the plan before the last free session: the trial is not over then.
  String _title({required bool renewing, required SessionPackageModel? trial}) {
    if (renewing) return _t(context, 'جدّد باقتك', 'Renew your package');
    if ((trial?.remainingSessions ?? 0) > 0) return _t(context, 'خطتك بعد التجربة', 'Your plan after the trial');
    return _t(context, 'خلصت التجربة 🎉', 'Trial complete 🎉');
  }

  static (DateTime?, int?, String?) _request(MyPackageInterest? mine) =>
      (mine?.createdAt, mine?.requestedSessions, mine?.requestedPackageName);

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final recap = ref.watch(trialRecapInPlayProvider);
    final coach = ref.watch(trialCoachNameProvider);
    final board = ref.watch(myExerciseProgressProvider).valueOrNull;
    final text = Theme.of(context).textTheme;
    // A member who already bought a package is renewing: nothing here says "trial" to them.
    final renewing = ref.watch(trialStageOverProvider);
    final trial = ref.watch(_trialProvider);
    // The desk has the request as it is now: the ring stands on that, not on an older press.
    ref.listen(myPackageInterestProvider, (before, now) {
      if (!now.isLoading && _request(before?.valueOrNull) != _request(now.valueOrNull)) setState(() => _selected = null);
    });

    return RtlScaffold(
      isArabic: isArabic,
      appBar: AppBar(
        title: Text(
          _title(renewing: renewing, trial: trial),
          key: const Key('trial_complete_title'),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (board != null && !renewing) _TrialSummary(board: board, trial: trial),
          if (recap != null) ...[
            const SizedBox(height: 12),
            _CoachPlan(recap: recap, coach: coach),
          ],
          if (board != null && board.exercises.isNotEmpty) ...[
            const SizedBox(height: 12),
            _LockedForecast(board: board),
          ],
          const SizedBox(height: 16),
          Text(_t(context, 'اختار باقتك', 'Pick your package'),
              style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          _packages(context),
          const SizedBox(height: 4),
          _AskCoachFirst(coach: coach),
          const SizedBox(height: 16),
          const _CarryOver(),
        ],
      ),
    );
  }

  Widget _packages(BuildContext context) => ref.watch(gymPackageTemplatesProvider).when(
        loading: () => const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator())),
        error: (_, __) => LoadFailed(
          message: "Couldn't load the packages",
          messageAr: 'ماقدرناش نحمّل الباقات',
          onRetry: () => ref.invalidate(gymPackageTemplatesProvider),
        ),
        data: (list) => _choices(context, list),
      );

  String _label(BuildContext context, String? coach, SessionPackageTemplateModel? chosen) {
    final base = _continueLabel(context, coach);
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return chosen == null ? base : '$base · ${packageDisplayName(chosen.name, isArabic)}';
  }

  Widget _choices(BuildContext context, List<SessionPackageTemplateModel> list) {
    final coach = ref.watch(trialCoachNameProvider);
    final source = ref.watch(trialSourcePackageIdProvider);
    final mine = ref.watch(myPackageInterestProvider).valueOrNull;
    final recommended = ref.watch(trialRecapInPlayProvider)?.recommendedSessions;
    final active = list.where((t) => t.isActive).toList()
      ..sort((a, b) => a.sessionCount.compareTo(b.sessionCount));
    if (active.isEmpty) {
      return _NoPackages(coach: coach, trialPackageId: source);
    }
    final pick = active.where((t) => t.sessionCount == recommended).firstOrNull;
    final asked = mine?.pending == true ? matchingTemplate(active, mine!) : null;
    final selected = _selected ?? asked?.id ?? pick?.id ?? active[active.length ~/ 2].id;
    return Column(children: [
      for (final t in active)
        GymPackageOption(
          keyPrefix: 'trial_package_',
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
          label: _label(context, coach, active.where((t) => t.id == selected).firstOrNull),
        ),
    ]);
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
    if (!chatOn || coachId == null) return _AskAtTheGym(coach: coach);
    return OutlinedButton.icon(
      key: const Key('trial_message_coach'),
      onPressed: () => _open(context, ref, coachId),
      icon: const Icon(Icons.chat_bubble_outline),
      label: Text(_t(context, 'كلّم مدربك الأول', 'Message coach first')),
    );
  }

  Future<void> _open(BuildContext context, WidgetRef ref, String coachId) async {
    final opened = await openConversationWith(ref, coachId);
    if (!context.mounted) return;
    if (opened) {
      context.push(AppRoutes.chat);
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(_t(context, 'المحادثة مافتحتش. جرّب تاني، أو اسأل الاستقبال في الجيم.',
          "The chat didn't open. Try again, or ask the desk at the gym.")),
    ));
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
  final SessionPackageModel? trial;

  const _TrialSummary({required this.board, required this.trial});

  /// Every session taken from the trial: the board holds only the ones with exercises written.
  int _done(int onTheBoard) => math.max(onTheBoard, (trial?.totalSessions ?? 0) - (trial?.remainingSessions ?? 0));

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final ids = {for (final s in board.sessions) if (s.isTrialSession) s.sessionId};
    final done = _done(ids.length);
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
          stat('$done', _t(context, ArabicCount.sessions.noun(done), done == 1 ? 'session' : 'sessions')),
          stat(kg > 0 ? strings.thousands(kg) : '-', _t(context, 'كجم رفعتها', 'kg lifted')),
          stat('$records', _t(context, ArabicCount.records.noun(records), records == 1 ? 'record' : 'records')),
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
            style: text.labelLarge?.copyWith(color: context.accentText, fontWeight: FontWeight.w700)),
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
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final lift = ([...board.exercises]..sort((a, b) => b.entries.length.compareTo(a.entries.length))).first;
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
            Column(mainAxisSize: MainAxisSize.min, children: [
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
      path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(path, done);
    final next = Path()..moveTo(at(0.35, 0.72).dx, at(0.35, 0.72).dy);
    for (final p in [at(0.5, 0.6), at(0.65, 0.45), at(0.8, 0.32), at(0.97, 0.14)]) {
      next.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(next, ahead);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
