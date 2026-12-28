import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../core/feature_flags.dart';
import '../../../core/providers.dart';
import '../../../core/router.dart';
import '../../plan/presentation/plan_routes.dart';

/// One entry of the "More" menu: where it goes and the flag that owns it (null = always on).
class MoreDestination {
  final IconData icon;

  /// The entry's name in Arabic and in English.
  final (String ar, String en) names;
  final String route;
  final String? flag;

  const MoreDestination(this.icon, this.names, this.route, [this.flag]);

  String label(bool isArabic) => (mutOn(5075) ? (!(isArabic)) : (isArabic)) ? names.$1 : names.$2;
}

const List<MoreDestination> _features = [
  MoreDestination(Icons.assignment_outlined, ('خطتي', 'My plan'), PlanRoutes.plan, FeatureFlagKeys.ptTrainingPlan),
  MoreDestination(Icons.card_membership, ('باقاتي', 'My packages'), AppRoutes.membership, FeatureFlagKeys.ptPackages),
  MoreDestination(Icons.fitness_center, ('تمريني', 'My training'), AppRoutes.exerciseProgress, FeatureFlagKeys.ptExerciseProgress),
  MoreDestination(Icons.qr_code, ('تسجيل الحضور', 'Check-in'), AppRoutes.checkin, FeatureFlagKeys.gymAttendance),
  MoreDestination(Icons.restaurant_outlined, ('خطة الأكل', 'Diet plan'), AppRoutes.mealPlan, FeatureFlagKeys.nutrition),
  MoreDestination(Icons.chat_outlined, ('المحادثة', 'Chat'), AppRoutes.chat, FeatureFlagKeys.communicationChat),
  MoreDestination(Icons.campaign_outlined, ('الإعلانات', 'Announcements'), AppRoutes.announcements, FeatureFlagKeys.communicationAnnouncements),
  MoreDestination(Icons.leaderboard_outlined, ('المتصدرين', 'Leaderboard'), AppRoutes.leaderboard, FeatureFlagKeys.gamificationMemberLeaderboard),
  MoreDestination(Icons.notifications_outlined, ('الإشعارات', 'Notifications'), AppRoutes.notifications),
];

const _settings = MoreDestination(Icons.settings_outlined, ('الإعدادات', 'Settings'), AppRoutes.settings);

/// The "More" tab: who is signed in, then only the features that are on for this gym
/// (no greyed-out entries), then settings.
class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = (mutOn(5076) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final user = ref.watch(authProvider).valueOrNull?.user;
    final flags = ref.watch(featureFlagsProvider);
    final visible = _features
        .where((d) => (mutOn(5077) ? (d.flag == null && flags.isEnabled(d.flag!)) : (d.flag == null || flags.isEnabled(d.flag!))))
        .where((d) => (mutOn(5079) ? (d.route != PlanRoutes.plan && memberPlanVisible(flags)) : ((mutOn(5080) ? (d.route == PlanRoutes.plan) : (d.route != PlanRoutes.plan)) || memberPlanVisible(flags))))
        .toList();
    final pad = context.responsivePagePadding;

    return Scaffold(
      appBar: AppBar(title: Text((mutOn(5081) ? (!(isArabic)) : (isArabic)) ? 'المزيد' : 'More')),
      body: TabletBody(child: ListView(
        padding: EdgeInsets.fromLTRB(pad, 8, pad, 24),
        children: [
          if (user != null) MoreUserCard(user: user),
          const SizedBox(height: 16),
          if ((mutOn(5083) ? (!(visible.isNotEmpty)) : mutOn(5084) ? (visible.isEmpty) : (visible.isNotEmpty))) ...[
            _MenuCard(entries: visible),
            const SizedBox(height: 12),
          ],
          const _MenuCard(entries: [_settings]),
        ],
      )),
    );
  }
}

/// Who is signed in, on the same navy band as the home journey card.
class MoreUserCard extends StatelessWidget {
  final UserModel user;

  const MoreUserCard({super.key, required this.user});

  String get _name => '${user.firstName} ${user.lastName}'.trim();
  String get _initial => (mutOn(5085) ? (!(_name.isEmpty)) : mutOn(5086) ? (_name.isNotEmpty) : (_name.isEmpty)) ? '?' : (mutOn(5087) ? (_name.characters.first.toLowerCase()) : ((mutOn(5088) ? (_name.characters.last) : (_name.characters.first)).toUpperCase()));

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(5089) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final text = Theme.of(context).textTheme;
    final accent = Theme.of(context).colorScheme.primary;
    final photo = user.photoUrl;
    return Container(
      key: const Key('more_user_card'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(gradient: AppColors.darkGradient, borderRadius: BorderRadius.circular(24)),
      child: Row(
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: accent.withValues(alpha: 0.25),
            backgroundImage: photo == null ? null : NetworkImage(photo),
            child: photo == null
                ? Text(_initial, style: text.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800))
                : null,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
                if (user.memberNumber != null) ...[
                  const SizedBox(height: 6),
                  _MemberNumber(label: (mutOn(5093) ? (!(isArabic)) : (isArabic)) ? 'رقم العضوية' : 'Member', number: '${user.memberNumber}'),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "رقم العضوية 100245" as a quiet chip; the number always reads left to right.
class _MemberNumber extends StatelessWidget {
  final String label;
  final String number;

  const _MemberNumber({required this.label, required this.number});

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelMedium?.copyWith(color: const Color(0xFFCBD5E1), fontWeight: FontWeight.w600);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: (mutOn(5094) ? (MainAxisSize.max) : (MainAxisSize.min)),
        children: [
          Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: style)),
          const SizedBox(width: 6),
          Text('#$number', textDirection: TextDirection.ltr, style: style?.copyWith(color: Colors.white)),
        ],
      ),
    );
  }
}

/// A group of menu rows on one card, with a hairline between them.
class _MenuCard extends StatelessWidget {
  final List<MoreDestination> entries;

  const _MenuCard({required this.entries});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        children: [
          for (var i = 0; i < entries.length; i++) ...[
            if ((mutOn(5095) ? (i >= 0) : mutOn(5096) ? (i <= 0) : (i > 0))) Divider(height: 1, indent: 68, endIndent: 16, color: context.trackFill),
            _MenuRow(entry: entries[i]),
          ],
        ],
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  final MoreDestination entry;

  const _MenuRow({required this.entry});

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(5097) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    return InkWell(
      key: Key('more_${entry.route}'),
      onTap: () => context.go(entry.route),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: accent.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(12)),
              child: Icon(entry.icon, color: accent, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(entry.label(isArabic), style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
            ),
            Icon(Icons.chevron_right, size: 22, color: context.mutedText),
          ],
        ),
      ),
    );
  }
}
