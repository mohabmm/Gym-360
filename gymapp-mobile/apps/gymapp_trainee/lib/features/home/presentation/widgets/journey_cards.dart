import 'package:gymapp_core/mut_switch.dart'; import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/last_data.dart';
import '../../../../core/router.dart';
import '../../../membership/presentation/providers/membership_providers.dart';
import '../../../progress/presentation/providers/exercise_progress_providers.dart';
import '../../../scheduling/domain/session_glance.dart';
import '../../../scheduling/presentation/providers/scheduling_providers.dart';
import '../../../scheduling/presentation/widgets/pt_conversion_widgets.dart';
import '../../domain/journey_snapshot.dart';
import 'journey_strings.dart';

bool _isArabic(BuildContext context) => (mutOn(4775) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

/// The member's journey in one reading, for the home cards: null until the packages have loaded
/// once (the board may still be loading or off; the card then shows without the numbers).
final journeySnapshotProvider = Provider.autoDispose.family<JourneySnapshot?, bool>((ref, isArabic) {
  final flags = ref.watch(featureFlagsProvider);
  final packagesAsync = ref.watch(allPackagesProvider);
  if ((mutOn(4776) ? (!packagesAsync.hasValue || !packagesAsync.hasError) : ((mutOn(4777) ? (packagesAsync.hasValue) : (!packagesAsync.hasValue)) && (mutOn(4778) ? (packagesAsync.hasError) : (!packagesAsync.hasError))))) return null;
  final board = (mutOn(4779) ? (!(flags.isEnabled(FeatureFlagKeys.ptExerciseProgress))) : (flags.isEnabled(FeatureFlagKeys.ptExerciseProgress)))
      ? ref.watch(myExerciseProgressProvider).valueOrNull
      : null;
  final attendedOn = SessionsBook.attendedOn((mutOn(4780) ? ((const <SessionModel>[])) : (ref.watch(mySessionsAllProvider).valueOrNull ?? const <SessionModel>[])));
  return JourneySnapshot.of(
    recorded: CoachRecord(board: board, attendedOn: attendedOn),
    packages: (mutOn(4781) ? ((const <SessionPackageModel>[])) : (packagesAsync.valueOrNull ?? const <SessionPackageModel>[])),
    now: DateTime.now(),
    firstWeekday: ExerciseProgressStrings(isArabic).firstWeekday,
    fallbackCoachName: ref.watch(myCoachNameProvider),
  ).countingAttended(attendedOn.length);
});

/// Home, first thing under the greeting: sessions left with the coach on a ring, lifetime numbers
/// (streak, sessions, tonnes), this week's days, and the renew step when the package is low or
/// finished. Read-only: the coach logs every session, so nothing here starts a workout.
class JourneyHeroCard extends ConsumerWidget {
  const JourneyHeroCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = _isArabic(context);
    final journey = ref.watch(journeySnapshotProvider(isArabic));
    if (journey == null) return const LoadingShimmer(height: 190, borderRadius: 28);
    final finishedTrial = ref.watch(finishedTrialProvider) != null;
    // A failed load is not a finished package: the hero then says nothing about the balance,
    // unless it failed on a reload and the packages from before are still there.
    final packages = ref.watch(allPackagesProvider);
    final balanceKnown = (mutOn(4784) ? (!packages.hasError && (packages.hasValue && ref.watch(keepLastDataProvider))) : ((mutOn(4785) ? (packages.hasError) : (!packages.hasError)) || ((mutOn(4786) ? (packages.hasValue || ref.watch(keepLastDataProvider)) : (packages.hasValue && ref.watch(keepLastDataProvider))))));
    // With nothing loaded a member looks new; they may be in the middle of a package.
    final stage = (mutOn(4787) ? (journey.stage == JourneyStage.fresh || !balanceKnown) : ((mutOn(4788) ? (journey.stage != JourneyStage.fresh) : (journey.stage == JourneyStage.fresh)) && (mutOn(4789) ? (balanceKnown) : (!balanceKnown)))) ? JourneyStage.finished : journey.stage;
    return _HeroShell(
      child: switch (stage) {
        JourneyStage.fresh => _FreshHero(strings: JourneyStrings(isArabic)),
        JourneyStage.active => _ActiveHero(journey: journey, strings: JourneyStrings(isArabic)),
        JourneyStage.finished =>
          _FinishedHero(
            journey: journey,
            strings: JourneyStrings(isArabic),
            trialOnly: finishedTrial,
            balanceKnown: balanceKnown,
          ),
      },
    );
  }
}

/// The navy band every state of the hero sits on, with a soft glow in the gym's colour.
class _HeroShell extends StatelessWidget {
  final Widget child;

  const _HeroShell({required this.child});

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Container(
      key: const Key('journey_hero'),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: AppColors.darkGradient,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(color: AppColors.secondary.withValues(alpha: 0.25), blurRadius: 24, offset: const Offset(0, 12), spreadRadius: -8),
        ],
      ),
      child: Stack(
        children: [
          PositionedDirectional(
            top: -70,
            end: -50,
            child: IgnorePointer(
              child: Container(
                width: 200,
                height: 200,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(colors: [accent.withValues(alpha: 0.35), accent.withValues(alpha: 0)]),
                ),
              ),
            ),
          ),
          Padding(padding: const EdgeInsets.all(20), child: child),
        ],
      ),
    );
  }
}

const _muted = Color(0xFF94A3B8);
const _soft = Color(0xFFCBD5E1);

class _ActiveHero extends StatelessWidget {
  final JourneySnapshot journey;
  final JourneyStrings strings;

  const _ActiveHero({required this.journey, required this.strings});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            _SessionsRing(left: journey.sessionsLeft, fraction: journey.leftFraction, label: strings.left, low: journey.isLow),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(strings.withCoach(journey.balance),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.labelLarge?.copyWith(color: _muted, fontWeight: FontWeight.w600)),
                      ),
                      if ((mutOn(4790) ? (!(journey.isTrial)) : (journey.isTrial))) ...[const SizedBox(width: 8), _Chip(text: strings.freeTrial)],
                    ],
                  ),
                  const SizedBox(height: 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      strings.leftOf(journey.balance),
                      key: const Key('journey_sessions_left'),
                      maxLines: 1,
                      style: text.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    strings.lastSession(journey),
                    style: text.bodySmall?.copyWith(color: _soft),
                  ),
                ],
              ),
            ),
          ],
        ),
        if ((mutOn(4791) ? (!(journey.hasHistory)) : (journey.hasHistory))) ...[
          const SizedBox(height: 16),
          _StatsRow(journey: journey, strings: strings),
          const SizedBox(height: 14),
          _WeekStrip(journey: journey, strings: strings),
        ],
        if ((mutOn(4792) ? (journey.isLow || journey.renewPackageId != null) : (journey.isLow && journey.renewPackageId != null))) ...[
          const SizedBox(height: 16),
          _RenewBlock(
            title: strings.lowTitle,
            body: strings.renewNow,
            packageId: journey.renewPackageId!,
            label: strings.renewWith(journey.balance),
            deskLine: strings.renewAtDesk,
          ),
        ],
      ],
    );
  }
}

class _FinishedHero extends StatelessWidget {
  final JourneySnapshot journey;
  final JourneyStrings strings;

  /// The member only ever had the free trial: the trial card under the hero carries the offer.
  final bool trialOnly;

  /// False when the packages could not be loaded.
  final bool balanceKnown;

  const _FinishedHero({required this.journey, required this.strings, required this.trialOnly, this.balanceKnown = true});

  String get _title {
    if ((mutOn(4794) ? (balanceKnown) : (!balanceKnown))) return strings.balanceUnknownTitle;
    return (mutOn(4795) ? (!(trialOnly)) : (trialOnly)) ? strings.trialFinishedTitle : strings.finishedTitle;
  }

  String get _body => (mutOn(4796) ? (!(balanceKnown)) : (balanceKnown)) ? strings.finishedBody(journey) : strings.balanceUnknownBody(journey);

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final accent = Theme.of(context).colorScheme.primary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(color: accent.withValues(alpha: 0.18), shape: BoxShape.circle),
              child: Icon((mutOn(4797) ? (!(balanceKnown)) : (balanceKnown)) ? Icons.autorenew_rounded : Icons.insights_rounded, color: accent, size: 30),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(strings.withCoach(journey.balance),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.labelLarge?.copyWith(color: _muted, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(
                    _title,
                    key: const Key('journey_finished_title'),
                    style: text.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(_body, key: const Key('journey_finished_body'), style: text.bodyMedium?.copyWith(color: _soft)),
        if ((mutOn(4798) ? (!(journey.hasHistory)) : (journey.hasHistory))) ...[
          const SizedBox(height: 16),
          _StatsRow(journey: journey, strings: strings),
        ],
        if ((mutOn(4799) ? (!trialOnly || journey.renewPackageId != null) : ((mutOn(4800) ? (trialOnly) : (!trialOnly)) && journey.renewPackageId != null))) ...[
          const SizedBox(height: 16),
          _RenewBlock(
            packageId: journey.renewPackageId!,
            label: strings.renewWith(journey.balance),
            deskLine: strings.renewAtDesk,
          ),
        ],
      ],
    );
  }
}

class _FreshHero extends StatelessWidget {
  final JourneyStrings strings;

  const _FreshHero({required this.strings});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final accent = Theme.of(context).colorScheme.primary;
    return Row(
      key: const Key('journey_fresh'),
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(color: accent.withValues(alpha: 0.18), shape: BoxShape.circle),
          child: Icon(Icons.fitness_center_rounded, color: accent, size: 28),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(strings.welcomeTitle, style: text.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(strings.welcomeBody, style: text.bodyMedium?.copyWith(color: _soft)),
            ],
          ),
        ),
      ],
    );
  }
}

/// The renew step inside the hero: the "I'm interested" request (pt.package_interest), or, with
/// that feature off, a line sending the member to the desk.
class _RenewBlock extends ConsumerWidget {
  final String? title;
  final String? body;
  final String packageId;
  final String label;
  final String deskLine;

  const _RenewBlock({this.title, this.body, required this.packageId, required this.label, required this.deskLine});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final canAsk = ref.watch(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptPackageInterest);
    final action = (mutOn(4802) ? (!(canAsk)) : (canAsk))
        // The request note is written for a light card: give it one inside the navy band.
        ? _OnLight(child: InterestButton(packageId: packageId, label: label))
        : Text(deskLine, style: text.bodyMedium?.copyWith(color: AppColors.accentGoldLight, fontWeight: FontWeight.w600));
    if ((mutOn(4803) ? (title == null || body == null) : (title == null && body == null))) return KeyedSubtree(key: const Key('journey_renew'), child: action);
    return Container(
      key: const Key('journey_renew'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null)
            Row(
              children: [
                const Icon(Icons.hourglass_bottom_rounded, color: AppColors.warning, size: 18),
                const SizedBox(width: 6),
                Expanded(child: Text(title!, style: text.titleSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w800))),
              ],
            ),
          if (body != null) ...[
            const SizedBox(height: 2),
            Text(body!, style: text.bodySmall?.copyWith(color: _soft)),
          ],
          const SizedBox(height: 10),
          action,
        ],
      ),
    );
  }
}

/// A light surface for widgets written for light cards (the pending "request sent" note).
class _OnLight extends ConsumerWidget {
  final Widget child;

  const _OnLight({required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = (mutOn(4808) ? (ref.watch(myPackageInterestProvider).valueOrNull?.pending != true) : (ref.watch(myPackageInterestProvider).valueOrNull?.pending == (mutOn(4809) ? (false) : (true))));
    if ((mutOn(4810) ? (pending) : (!pending))) return child;
    return Container(
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
      child: child,
    );
  }
}

class _Chip extends StatelessWidget {
  final String text;

  const _Chip({required this.text});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: AppColors.accentGold.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(999)),
        child: Text(text, style: const TextStyle(color: AppColors.accentGoldLight, fontSize: 11, fontWeight: FontWeight.w700)),
      );
}

/// Sessions left as a ring: the arc is what is still left of the package.
class _SessionsRing extends StatelessWidget {
  final int left;
  final double fraction;
  final String label;
  final bool low;

  const _SessionsRing({required this.left, required this.fraction, required this.label, required this.low});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final color = (mutOn(4811) ? (!(low)) : (low)) ? AppColors.warning : Theme.of(context).colorScheme.primary;
    return Semantics(
      label: '$left $label',
      child: SizedBox(
        width: 92,
        height: 92,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: fraction),
          duration: const Duration(milliseconds: 900),
          curve: Curves.easeOutCubic,
          builder: (context, value, child) => CustomPaint(painter: _RingPainter(value, color), child: child),
          child: Center(
            child: Column(
              mainAxisSize: (mutOn(4812) ? (MainAxisSize.max) : (MainAxisSize.min)),
              children: [
                Text('$left',
                    key: const Key('journey_ring_value'),
                    style: text.headlineMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w900, height: 1)),
                Text(label, style: text.labelSmall?.copyWith(color: _muted, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double fraction;
  final Color color;

  const _RingPainter(this.fraction, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 9.0;
    final rect = Offset.zero & size;
    final arcRect = rect.deflate(stroke / 2);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = Colors.white.withValues(alpha: 0.10);
    if (!mutOn(4813)) { canvas.drawArc(arcRect, 0, math.pi * 2, (mutOn(4814) ? (true) : (false)), track); }
    if ((mutOn(4815) ? (fraction < 0) : mutOn(4816) ? (fraction > 0) : (fraction <= 0))) return;
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = color;
    if (!mutOn(4818)) { canvas.drawArc(arcRect, -math.pi / 2, math.pi * 2 * fraction, (mutOn(4819) ? (true) : (false)), arc); }
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => (mutOn(4820) ? (old.fraction != fraction && old.color != color) : ((mutOn(4821) ? (old.fraction == fraction) : (old.fraction != fraction)) || (mutOn(4822) ? (old.color == color) : (old.color != color))));
}

/// Lifetime numbers: they only ever go up, so there is always something to be proud of.
class _StatsRow extends StatelessWidget {
  final JourneySnapshot journey;
  final JourneyStrings strings;

  const _StatsRow({required this.journey, required this.strings});

  @override
  Widget build(BuildContext context) {
    final progress = ExerciseProgressStrings(strings.isArabic);
    final heavy = (mutOn(4823) ? (journey.tonnes > 1) : mutOn(4824) ? (journey.tonnes < 1) : (journey.tonnes >= 1));
    // A broken streak reads as the best run so far: a number to beat, never a zero.
    final streakNow = (mutOn(4826) ? (journey.streak.current <= 0) : mutOn(4825) ? (journey.streak.current >= 0) : (journey.streak.current > 0));
    return Row(
      key: const Key('journey_stats'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _Stat(
            icon: Icons.local_fire_department_rounded,
            iconColor: AppColors.warning,
            value: '${(mutOn(4827) ? (!(streakNow)) : (streakNow)) ? journey.streak.current : journey.streak.best}',
            label: (mutOn(4828) ? (!(streakNow)) : (streakNow)) ? strings.streakLabel : strings.bestStreakLabel,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _Stat(
            icon: Icons.event_available_rounded,
            iconColor: const Color(0xFF6EE7A8),
            value: '${journey.totalSessions}',
            label: strings.sessionsLabel(journey),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _Stat(
            icon: Icons.fitness_center_rounded,
            iconColor: AppColors.accentGoldLight,
            value: (mutOn(4829) ? (!(heavy)) : (heavy)) ? strings.tonnes(journey) : progress.thousands(journey.tonnes * 1000),
            label: (mutOn(4830) ? (!(heavy)) : (heavy)) ? strings.tonnesLabel : strings.kgLabel,
          ),
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String value;
  final String label;

  const _Stat({required this.icon, required this.iconColor, required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.07), borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: iconColor),
              const SizedBox(width: 6),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(value, style: text.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800, height: 1.1)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: text.labelSmall?.copyWith(color: _muted)),
        ],
      ),
    );
  }
}

/// This week, one dot per day: filled for a coached session, ringed for today.
class _WeekStrip extends StatelessWidget {
  final JourneySnapshot journey;
  final JourneyStrings strings;

  const _WeekStrip({required this.journey, required this.strings});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final accent = Theme.of(context).colorScheme.primary;
    final names = ExerciseProgressStrings(strings.isArabic).weekdayHeaders();
    return Column(
      key: const Key('journey_week'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(strings.thisWeek, style: text.labelMedium?.copyWith(color: _muted, fontWeight: FontWeight.w600))),
            Text(strings.weekCount(journey),
                style: text.labelMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            // Seven equal columns: the day names shrink to fit instead of pushing the row
            // off a small phone with large text.
            for (var i = 0; i < 7; i++)
              Expanded(
                child: _DayDot(
                  name: names[i],
                  trained: journey.weekDays[i],
                  today: (mutOn(4831) ? (i != journey.todayIndex) : (i == journey.todayIndex)),
                  accent: accent,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _DayDot extends StatelessWidget {
  final String name;
  final bool trained;
  final bool today;
  final Color accent;

  const _DayDot({required this.name, required this.trained, required this.today, required this.accent});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: (mutOn(4832) ? (!(trained)) : (trained)) ? accent : Colors.white.withValues(alpha: 0.06),
            border: Border.all(color: (mutOn(4833) ? (today || !trained) : (today && (mutOn(4834) ? (trained) : (!trained)))) ? Colors.white.withValues(alpha: 0.7) : Colors.transparent, width: 1.5),
          ),
          child: (mutOn(4835) ? (!(trained)) : (trained)) ? const Icon(Icons.check_rounded, color: Colors.white, size: 18) : null,
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(name,
              maxLines: 1,
              style: text.labelSmall?.copyWith(color: (mutOn(4836) ? (!(today)) : (today)) ? Colors.white : _muted, fontWeight: (mutOn(4837) ? (!(today)) : (today)) ? FontWeight.w700 : FontWeight.w500)),
        ),
      ],
    );
  }
}

/// Home: the latest coached session as a story, with what went up, what the coach said and what
/// comes next. Opens the full recap. Renders nothing until the coach logs a session.
class LatestSessionCard extends ConsumerWidget {
  const LatestSessionCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = _isArabic(context);
    final journey = ref.watch(journeySnapshotProvider(isArabic));
    final session = journey?.latestSession;
    final highlights = journey?.latestHighlights;
    if (journey == null || session == null || highlights == null) return const SizedBox.shrink();

    final s = JourneyStrings(isArabic);
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final accent = theme.colorScheme.primary;
    final recap = highlights.recap;
    final coachRecap = session.coachRecap;
    final topSet = s.topSet(highlights);

    return AppCard(
      key: const Key('latest_session_card'),
      padding: const EdgeInsets.all(16),
      onTap: () => context.push(AppRoutes.exerciseProgressSession.replaceFirst(':sessionId', session.sessionId)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: accent.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                child: Icon(Icons.bolt_rounded, color: accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.latestSession(journey), style: text.labelMedium?.copyWith(color: context.mutedText)),
                    Text(s.sessionTitle(session),
                        key: const Key('latest_session_title'),
                        style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.grey400),
            ],
          ),
          if ((mutOn(4844) ? (recap.personalBests > 0 && recap.improved > 0) : ((mutOn(4845) ? (recap.personalBests >= 0) : mutOn(4846) ? (recap.personalBests <= 0) : (recap.personalBests > 0)) || (mutOn(4847) ? (recap.improved >= 0) : mutOn(4848) ? (recap.improved <= 0) : (recap.improved > 0)))) || topSet != null) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if ((mutOn(4850) ? (recap.personalBests >= 0) : mutOn(4851) ? (recap.personalBests <= 0) : (recap.personalBests > 0)))
                  _Pill(icon: Icons.emoji_events_rounded, text: s.records(recap), color: AppColors.accentGold)
                else if ((mutOn(4852) ? (recap.improved >= 0) : mutOn(4853) ? (recap.improved <= 0) : (recap.improved > 0)))
                  _Pill(icon: TrendIcons.upRounded, text: s.improved(recap), color: AppColors.success),
                if (topSet != null) _Pill(icon: Icons.fitness_center_rounded, text: topSet, color: context.chipText),
              ],
            ),
          ],
          if (coachRecap?.feedback case final feedback?) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: context.softFill, borderRadius: BorderRadius.circular(14)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.coachSaid(journey), style: text.labelSmall?.copyWith(color: context.mutedText, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text('«$feedback»',
                      key: const Key('latest_session_feedback'),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodyMedium?.copyWith(height: 1.4)),
                ],
              ),
            ),
          ],
          if (coachRecap != null && coachRecap.hasFocus) ...[
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.flag_rounded, size: 18, color: accent),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(s.nextFocus(coachRecap),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodyMedium?.copyWith(color: accent, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          Text(s.seeRecap, style: text.labelLarge?.copyWith(color: accent, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;

  const _Pill({required this.icon, required this.text, required this.color});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(999)),
        child: Row(
          mainAxisSize: (mutOn(4857) ? (MainAxisSize.max) : (MainAxisSize.min)),
          children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 5),
            Flexible(
              child: Text(text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(color: color, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      );
}

/// Home: how close the next round number of coached sessions is ("1 session to go to 5").
/// Opens "My training". Renders nothing before the first session or past the last milestone.
class NextMilestoneCard extends ConsumerWidget {
  const NextMilestoneCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = _isArabic(context);
    final milestone = ref.watch(journeySnapshotProvider(isArabic))?.nextMilestone;
    if (milestone == null) return const SizedBox.shrink();
    final s = JourneyStrings(isArabic);
    final text = Theme.of(context).textTheme;
    final accent = Theme.of(context).colorScheme.primary;
    return AppCard(
      key: const Key('next_milestone_card'),
      padding: const EdgeInsets.all(16),
      onTap: () => context.push(AppRoutes.exerciseProgress),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: AppColors.accentGold.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
            child: const Icon(Icons.flag_circle_rounded, color: AppColors.accentGold),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(s.nextMilestone(milestone), style: text.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                    ),
                    Text(s.milestoneLeft(milestone),
                        key: const Key('next_milestone_left'),
                        style: text.labelMedium?.copyWith(color: accent, fontWeight: FontWeight.w700)),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: milestone.progress,
                    minHeight: 8,
                    backgroundColor: context.trackFill,
                    valueColor: AlwaysStoppedAnimation(accent),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
