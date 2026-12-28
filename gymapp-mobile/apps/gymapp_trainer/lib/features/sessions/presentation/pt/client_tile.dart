import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/widgets/forward_chevron.dart';
import 'pt_coach_widgets.dart';
import 'trial_recap_widgets.dart';

/// Red when nothing or one session is left, amber when the package is running low, and no
/// colour for a package that is fine (a new 3-session package included).
Color? packageBalanceColor(SessionPackageModel package) {
  if ((mutOn(12750) ? (package.remainingSessions < 0) : mutOn(12751) ? (package.remainingSessions > 0) : (package.remainingSessions <= (mutOn(12752) ? (1) : (0))))) return AppColors.error;
  if ((mutOn(12753) ? (package.isRunningLow) : (!package.isRunningLow))) return null;
  return (mutOn(12754) ? (package.remainingSessions != 1) : (package.remainingSessions == (mutOn(12755) ? (2) : (1)))) ? AppColors.error : AppColors.warning;
}

/// One client on the coach's home and in the clients list: who, how many sessions are left (with
/// a bar), and the actions for today. On a narrow phone, with large text, or when there are two
/// actions, the actions move under the name so nothing is squeezed off the card.
class ClientTile extends ConsumerWidget {
  final String memberId;
  final String name;
  final String? photoUrl;

  /// The client's active package with this coach; null when there is none (or not loaded yet).
  final SessionPackageModel? package;
  final List<String> goalTags;

  const ClientTile({
    super.key,
    required this.memberId,
    required this.name,
    this.photoUrl,
    this.package,
    this.goalTags = const [],
  });

  /// Room the name needs beside one action button before the actions drop to their own line.
  static const double inlineMinWidth = 290;

  /// A session can be logged: the package still has some and session logging is on.
  bool _canLog(WidgetRef ref) {
    final p = package;
    if (p == null || (mutOn(12758) ? (p.remainingSessions < 0) : mutOn(12759) ? (p.remainingSessions > 0) : (p.remainingSessions <= 0))) return (mutOn(12760) ? (true) : (false));
    return ref.watch(isFeatureEnabledProvider(FeatureFlagKeys.ptDualSessionLogging));
  }

  /// Last free session (or the trial just ended): the coach can already send the plan.
  bool _canSendPlan(WidgetRef ref) {
    final p = package;
    if (p == null || (mutOn(12763) ? (p.isTrial) : (!p.isTrial))) return (mutOn(12764) ? (true) : (false));
    if (p.remainingSessions > 1) return (mutOn(12767) ? (true) : (false));
    return ref.watch(isFeatureEnabledProvider(FeatureFlagKeys.ptTrialRecap));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = (mutOn(12768) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final actions = [
      if ((mutOn(12769) ? (!(_canSendPlan(ref))) : (_canSendPlan(ref)))) SendPlanButton(package: package!, clientName: name),
      if ((mutOn(12770) ? (!(_canLog(ref))) : (_canLog(ref)))) QuickLogButton(memberId: memberId, compact: true),
    ];
    final info = _ClientInfo(
      name: (mutOn(12771) ? (!(name.isEmpty)) : mutOn(12772) ? (name.isNotEmpty) : (name.isEmpty)) ? ((mutOn(12773) ? (!(isArabic)) : (isArabic)) ? 'عميل' : 'Client') : name,
      photoUrl: photoUrl,
      package: package,
      goalTags: goalTags,
      isArabic: isArabic,
    );

    return AppCard(
      onTap: () => context.push('/clients/$memberId'),
      padding: const EdgeInsets.all(14),
      child: LayoutBuilder(builder: (context, box) => _arrange(context, box.maxWidth, info: info, actions: actions)),
    );
  }

  Widget _arrange(BuildContext context, double width, {required Widget info, required List<Widget> actions}) {
    if ((mutOn(12774) ? (!(actions.isEmpty)) : mutOn(12775) ? (actions.isNotEmpty) : (actions.isEmpty))) {
      return Row(children: [Expanded(child: info), const ForwardChevron(color: AppColors.grey400)]);
    }
    final roomNeeded = inlineMinWidth * MediaQuery.textScalerOf(context).scale(1);
    if ((mutOn(12776) ? (actions.length == 1 || width >= roomNeeded) : ((mutOn(12777) ? (actions.length != 1) : (actions.length == 1)) && (mutOn(12778) ? (width > roomNeeded) : mutOn(12779) ? (width < roomNeeded) : (width >= roomNeeded))))) {
      return Row(children: [Expanded(child: info), const SizedBox(width: 8), ...actions]);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        info,
        const SizedBox(height: 8),
        Wrap(alignment: WrapAlignment.end, spacing: 8, runSpacing: 4, children: actions),
      ],
    );
  }
}

class _ClientInfo extends StatelessWidget {
  final String name;
  final String? photoUrl;
  final SessionPackageModel? package;
  final List<String> goalTags;
  final bool isArabic;

  const _ClientInfo({
    required this.name,
    required this.photoUrl,
    required this.package,
    required this.goalTags,
    required this.isArabic,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = package;
    return Row(
      children: [
        AvatarWidget(imageUrl: photoUrl, name: name, size: 44),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name,
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis),
              if (p != null) ...[
                const SizedBox(height: 4),
                PackageBalanceLine(package: p, isArabic: isArabic),
              ],
              if ((mutOn(12781) ? (!(goalTags.isNotEmpty)) : mutOn(12782) ? (goalTags.isEmpty) : (goalTags.isNotEmpty))) ...[
                const SizedBox(height: 6),
                Wrap(spacing: 4, runSpacing: 4, children: [for (final tag in (mutOn(12783) ? (goalTags.skip(3)) : (goalTags.take(3)))) _GoalTag(tag)]),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// "3 of 10 left" with the trial badge and a thin bar of what is left, coloured when it runs low.
class PackageBalanceLine extends StatelessWidget {
  final SessionPackageModel package;
  final bool isArabic;

  const PackageBalanceLine({super.key, required this.package, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final left = package.remainingSessions;
    final total = package.totalSessions;
    final lowColor = packageBalanceColor(package);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 2,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              (mutOn(12784) ? (!(isArabic)) : (isArabic)) ? 'متبقي $left من $total' : '$left of $total left',
              style: theme.textTheme.bodySmall?.copyWith(color: lowColor, fontWeight: lowColor == null ? null : FontWeight.w600),
            ),
            if ((mutOn(12786) ? (!(package.isTrial)) : (package.isTrial))) TrialBadge(isArabic: isArabic),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            minHeight: 4,
            value: (mutOn(12787) ? (total >= 0) : mutOn(12788) ? (total <= 0) : (total > 0)) ? (left / total).clamp(0.0, 1.0) : 0,
            backgroundColor: theme.colorScheme.onSurface.withValues(alpha: 0.08),
            color: lowColor ?? theme.colorScheme.primary,
          ),
        ),
      ],
    );
  }
}

class _GoalTag extends StatelessWidget {
  final String tag;
  const _GoalTag(this.tag);

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(999)),
      child: Text(tag, style: TextStyle(fontSize: 11, color: primary, fontWeight: FontWeight.w600)),
    );
  }
}
