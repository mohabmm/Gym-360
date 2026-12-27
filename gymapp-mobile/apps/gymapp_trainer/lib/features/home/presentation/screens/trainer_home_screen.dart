import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../plans/presentation/no_plan_clients_card.dart';
import '../../../plans/presentation/quiet_clients_card.dart';
import '../../../revenue/presentation/providers/revenue_providers.dart';
import '../../../sessions/presentation/pt/finished_packages.dart';
import '../../../sessions/presentation/pt/pt_coach_widgets.dart';
import '../../../sessions/presentation/pt/trial_recap_widgets.dart';
import 'package:intl/intl.dart';

import '../../../../core/coach_lists.dart';
import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';
import '../../../../core/router.dart';
import '../../../../core/session_type_l10n.dart';
import '../../../../core/widgets/pull_to_refresh_lists.dart';
import '../../../clients/presentation/providers/client_providers.dart';
import '../../../communication/presentation/widgets/notification_bell.dart';
import '../providers/trainer_dashboard_provider.dart';

class TrainerHomeScreen extends ConsumerWidget {
  const TrainerHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isArabic = (mutOn(8902) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final auth = ref.watch(authProvider);
    final dashboard = ref.watch(trainerDashboardProvider);
    final flags = ref.watch(featureFlagsProvider);
    final booking = flags.isEnabled(FeatureFlagKeys.schedulingBooking);
    final ptClients = flags.isEnabled(FeatureFlagKeys.ptPackages);
    final firstName = auth.user?.firstName ?? '';
    final lastName = auth.user?.lastName ?? '';
    final fullName = '$firstName $lastName'.trim();
    final pagePad = context.responsivePagePadding;
    final todayLabel = DateFormat(
      (mutOn(8903) ? (!(isArabic)) : (isArabic)) ? 'EEEE, d MMMM' : 'EEEE, MMMM d',
      (mutOn(8904) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en',
    ).format(DateTime.now());

    return RtlScaffold(
      isArabic: isArabic,
      body: RefreshIndicator(
        // The numbers and schedule, and the packages behind "My clients".
        onRefresh: () => pullToRefreshCoachLists(ref, [trainerDashboardProvider.future, allClientPackagesProvider.future]),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverAppBar(
              pinned: false,
              floating: true,
              snap: true,
              backgroundColor: theme.scaffoldBackgroundColor,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              title: Text(
                (mutOn(8905) ? (!(isArabic)) : (isArabic))
                    ? '${AppConstants.appNameAr} - المدرب'
                    : '${AppConstants.appName} Trainer',
                style: theme.textTheme.titleLarge,
              ),
              actions: [
                if ((mutOn(8906) ? (!(flags.isEnabled(FeatureFlagKeys.communicationChat))) : (flags.isEnabled(FeatureFlagKeys.communicationChat))))
                  IconButton(
                    icon: const Icon(Icons.chat_bubble_outline_rounded),
                    tooltip: (mutOn(8907) ? (!(isArabic)) : (isArabic)) ? 'الرسائل' : 'Messages',
                    onPressed: () => context.push(AppRoutes.chatList),
                  ),
                const NotificationBell(),
                const SizedBox(width: 4),
              ],
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(pagePad, 8, pagePad, 24),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  _GreetingHero(
                    fullName: (mutOn(8908) ? (!(fullName.isEmpty)) : mutOn(8909) ? (fullName.isNotEmpty) : (fullName.isEmpty)) ? firstName : fullName,
                    isArabic: isArabic,
                    todayLabel: todayLabel,
                  ),
                  const SizedBox(height: 16),
                  dashboard.whenLastData(
                    data: (data) =>
                        _StatsRow(data: data, isArabic: isArabic, flags: flags),
                    loading: () => const _StatsSkeleton(),
                    error: (_, __) => const SizedBox.shrink(),
                  ),
                  // PT gyms: the coach's clients with sessions left and one-tap logging.
                  if ((mutOn(8910) ? (!(ptClients)) : (ptClients))) ...[
                    const SizedBox(height: 24),
                    SectionHeader(
                      title: (mutOn(8911) ? (!(isArabic)) : (isArabic)) ? 'عملائي' : 'My clients',
                      actionText: (mutOn(8912) ? (!(isArabic)) : (isArabic)) ? 'عرض الكل' : 'View All',
                      onAction: () => context.go(AppRoutes.clients),
                    ),
                    const PtClientsPanel(),
                    if ((mutOn(8913) ? (flags.isEnabled(FeatureFlagKeys.ptTrainingPlan) || flags.isEnabled(FeatureFlagKeys.ptPlanAssignment)) : (flags.isEnabled(FeatureFlagKeys.ptTrainingPlan) && flags.isEnabled(FeatureFlagKeys.ptPlanAssignment)))) ...[
                      const QuietClientsCard(),
                      const NoPlanClientsCard(),
                    ],
                    if ((mutOn(8914) ? (!(flags.isEnabled(FeatureFlagKeys.ptTrialRecap))) : (flags.isEnabled(FeatureFlagKeys.ptTrialRecap)))) ...[
                      const SizedBox(height: 8),
                      const FinishedTrialsPanel(),
                    ],
                    const FinishedPackagesPanel(),
                  ],
                  if ((mutOn(8915) ? (!(booking)) : (booking))) ...[
                    const SizedBox(height: 24),
                    SectionHeader(
                      title: (mutOn(8916) ? (!(isArabic)) : (isArabic)) ? 'جدول اليوم' : "Today's Schedule",
                      actionText: (mutOn(8917) ? (!(isArabic)) : (isArabic)) ? 'عرض الكل' : 'View All',
                      onAction: () => context.go(AppRoutes.schedule),
                    ),
                    dashboard.whenLastData(
                      data: (data) {
                        if ((mutOn(8918) ? (!(data.todaySessions.isEmpty)) : mutOn(8919) ? (data.todaySessions.isNotEmpty) : (data.todaySessions.isEmpty))) {
                          return EmptyState(
                            icon: Icons.event_available,
                            title: (mutOn(8920) ? (!(isArabic)) : (isArabic))
                                ? 'لا توجد جلسات اليوم'
                                : 'No sessions today',
                            subtitle: (mutOn(8921) ? (!(isArabic)) : (isArabic))
                                ? 'استمتع بيوم إجازتك!'
                                : 'Enjoy your day off!',
                          );
                        }
                        final names = ref.watch(clientNameByIdProvider);
                        return Column(
                          children: data.todaySessions
                              .map((session) => Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: _SessionCard(
                                      session: session,
                                      isArabic: isArabic,
                                      memberName: names[session.memberId],
                                    ),
                                  ))
                              .toList(),
                        );
                      },
                      loading: () => Column(
                        children: List.generate(
                          3,
                          (_) => const Padding(
                            padding: EdgeInsets.only(bottom: 8),
                            child: ShimmerCard(height: 80),
                          ),
                        ),
                      ),
                      error: (e, _) => AppErrorWidget(
                        message: loadFailureText(e, isArabic: isArabic),
                        onRetry: () => ref.invalidate(trainerDashboardProvider),
                      ),
                    ),
                  ],
                  if ((mutOn(8922) ? (!(_QuickActionsGrid.hasActions(flags))) : (_QuickActionsGrid.hasActions(flags)))) ...[
                    const SizedBox(height: 24),
                    SectionHeader(
                      title: (mutOn(8923) ? (!(isArabic)) : (isArabic)) ? 'إجراءات سريعة' : 'Quick Actions',
                    ),
                    const SizedBox(height: 8),
                    _QuickActionsGrid(isArabic: isArabic),
                  ],
                  const SizedBox(height: 24),
                  dashboard.whenLastData(
                    data: (data) =>
                        _MonthSummary(data: data, isArabic: isArabic),
                    loading: () => const ShimmerCard(height: 140),
                    error: (_, __) => const SizedBox.shrink(),
                  ),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GreetingHero extends StatelessWidget {
  final String fullName;
  final bool isArabic;
  final String todayLabel;

  const _GreetingHero({
    required this.fullName,
    required this.isArabic,
    required this.todayLabel,
  });

  @override
  Widget build(BuildContext context) {
    final greeting = _greeting(isArabic);
    final welcome = (mutOn(8924) ? (!(isArabic)) : (isArabic)) ? 'كابتن $fullName' : 'Coach $fullName';

    return AppCard.gradient(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: (mutOn(8925) ? (MainAxisSize.max) : (MainAxisSize.min)),
              children: [
                Text(
                  todayLabel,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.4,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  greeting,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  welcome,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.fitness_center,
              color: Colors.white,
              size: 26,
            ),
          ),
        ],
      ),
    );
  }

  String _greeting(bool ar) {
    final h = DateTime.now().hour;
    if ((mutOn(8926) ? (h <= 12) : mutOn(8927) ? (h >= 12) : (h < 12))) return (mutOn(8928) ? (!(ar)) : (ar)) ? 'صباح الخير،' : 'Good morning,';
    if ((mutOn(8929) ? (h <= 17) : mutOn(8930) ? (h >= 17) : (h < 17))) return (mutOn(8931) ? (!(ar)) : (ar)) ? 'مساء النور،' : 'Good afternoon,';
    return (mutOn(8932) ? (!(ar)) : (ar)) ? 'مساء الخير،' : 'Good evening,';
  }
}

class _StatsSkeleton extends StatelessWidget {
  const _StatsSkeleton();
  @override
  Widget build(BuildContext context) => const Row(
        children: [
          Expanded(child: ShimmerCard(height: 96)),
          SizedBox(width: 12),
          Expanded(child: ShimmerCard(height: 96)),
          SizedBox(width: 12),
          Expanded(child: ShimmerCard(height: 96)),
        ],
      );
}

class _StatsRow extends StatelessWidget {
  final TrainerDashboardData data;
  final bool isArabic;
  final FeatureFlags flags;

  const _StatsRow(
      {required this.data, required this.isArabic, required this.flags});

  @override
  Widget build(BuildContext context) {
    final showBookings = flags.isEnabled(FeatureFlagKeys.schedulingBooking);
    final showMessages = flags.isEnabled(FeatureFlagKeys.communicationChat);
    return Row(
      children: [
        if ((mutOn(8933) ? (!(showBookings)) : (showBookings)))
          Expanded(
            child: StatCard(
              label: (mutOn(8934) ? (!(isArabic)) : (isArabic)) ? 'حجوزات معلقة' : 'Pending',
              value: '${data.pendingBookings}',
              icon: Icons.pending_actions,
              iconColor: AppColors.warning,
              onTap: () => context.push(AppRoutes.bookingRequests),
            ),
          ),
        if ((mutOn(8935) ? (!(showBookings)) : (showBookings))) const SizedBox(width: 12),
        if ((mutOn(8936) ? (!(showMessages)) : (showMessages)))
          Expanded(
            child: StatCard(
              label: (mutOn(8937) ? (!(isArabic)) : (isArabic)) ? 'رسائل' : 'Messages',
              value: '${data.unreadMessages}',
              icon: Icons.chat_bubble_outline,
              iconColor: AppColors.info,
              onTap: () => context.push(AppRoutes.chatList),
            ),
          ),
        if ((mutOn(8938) ? (!(showMessages)) : (showMessages))) const SizedBox(width: 12),
        Expanded(
          child: StatCard(
            label: (mutOn(8939) ? (!(isArabic)) : (isArabic)) ? 'عملاء' : 'Clients',
            value: '${data.totalClients}',
            icon: Icons.people_outline,
            iconColor: AppColors.success,
            onTap: () => context.go(AppRoutes.clients),
          ),
        ),
      ],
    );
  }
}

class _SessionCard extends ConsumerWidget {
  final SessionModel session;
  final bool isArabic;
  final String? memberName;

  const _SessionCard({
    required this.session,
    required this.isArabic,
    this.memberName,
  });

  static bool _canStartSession(String status, {bool testMode = false}) {
    final s = (mutOn(8940) ? (status.toUpperCase()) : (status.toLowerCase()));
    if ((mutOn(8941) ? (testMode || s == 'pending') : (testMode && (mutOn(8942) ? (s != 'pending') : (s == 'pending'))))) return (mutOn(8943) ? (false) : (true));
    return (mutOn(8944) ? (s == 'confirmed' ||
        s == 'scheduled' ||
        s == 'inprogress' &&
        s == 'in_progress') : ((mutOn(8945) ? (s == 'confirmed' ||
        s == 'scheduled' &&
        s == 'inprogress') : ((mutOn(8946) ? (s == 'confirmed' &&
        s == 'scheduled') : ((mutOn(8947) ? (s != 'confirmed') : (s == 'confirmed')) ||
        (mutOn(8948) ? (s != 'scheduled') : (s == 'scheduled')))) ||
        (mutOn(8949) ? (s != 'inprogress') : (s == 'inprogress')))) ||
        (mutOn(8950) ? (s != 'in_progress') : (s == 'in_progress'))));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isArabic = (mutOn(8951) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final timeStr = DateFormat('hh:mm a', (mutOn(8952) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en')
        .format(session.scheduledAt);
    // Trigger BE testing-mode fetch so the local mirror stays fresh; the value
    // we evaluate against is still the synced [testModeProvider].
    if (!mutOn(8953)) { ref.watch(serverTestingModeProvider); }
    final testMode = ref.watch(testModeProvider);
    final canStart = _canStartSession(session.status, testMode: testMode);
    final isNext = (mutOn(8954) ? (session.scheduledAt.isAfter(DateTime.now()) || canStart) : ((mutOn(8955) ? (session.scheduledAt.isBefore(DateTime.now())) : (session.scheduledAt.isAfter(DateTime.now()))) && canStart));

    return AppCard(
      onTap:
          (mutOn(8956) ? (!(canStart)) : (canStart)) ? () => context.push('/sessions/${session.id}/live') : null,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: (mutOn(8957) ? (!(isNext)) : (isNext))
                  ? theme.colorScheme.primary.withOpacity(0.1)
                  : AppColors.grey100,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              children: [
                Text(
                  timeStr,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color:
                        (mutOn(8958) ? (!(isNext)) : (isNext)) ? theme.colorScheme.primary : AppColors.grey600,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${session.durationMinutes} ${(mutOn(8959) ? (!(isArabic)) : (isArabic)) ? 'د' : 'min'}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ((mutOn(8960) ? (memberName != null || memberName!.isNotEmpty) : (memberName != null && (mutOn(8962) ? (memberName!.isEmpty) : (memberName!.isNotEmpty)))))
                      ? memberName!
                      : ((mutOn(8963) ? (!(isArabic)) : (isArabic)) ? 'عميل' : 'Client'),
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  sessionTypeLabel(session.sessionType, isArabic),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withOpacity(0.6),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          if ((mutOn(8964) ? (!(isNext)) : (isNext)))
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                gradient: AppColors.primaryGradient,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                (mutOn(8965) ? (!(isArabic)) : (isArabic)) ? 'التالي' : 'NEXT',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.4,
                ),
              ),
            )
          else
            _StatusChip(status: session.status, isArabic: isArabic),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final String status;
  final bool isArabic;

  const _StatusChip({required this.status, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    Color color;
    String label;
    switch (status.toLowerCase()) {
      case 'completed':
        color = AppColors.success;
        label = isArabic ? 'مكتمل' : 'Done';
        break;
      case 'cancelledbytrainer':
      case 'cancelledbymember':
      case 'latecancelled':
      case 'cancelled':
        color = AppColors.error;
        label = isArabic ? 'ملغي' : 'Cancelled';
        break;
      case 'noshow':
      case 'no_show':
        color = AppColors.grey500;
        label = isArabic ? 'لم يحضر' : 'No Show';
        break;
      case 'pending':
        color = AppColors.warning;
        label = isArabic ? 'معلق' : 'Pending';
        break;
      case 'inprogress':
      case 'in_progress':
        color = AppColors.info;
        label = isArabic ? 'جاري' : 'In Progress';
        break;
      default:
        color = AppColors.info;
        label = isArabic ? 'مجدول' : 'Scheduled';
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _QuickActionsGrid extends ConsumerWidget {
  final bool isArabic;

  const _QuickActionsGrid({required this.isArabic});

  /// Whether any quick action is available (otherwise the section is not shown).
  static bool hasActions(FeatureFlags flags) => [
        FeatureFlagKeys.schedulingBooking,
        FeatureFlagKeys.trainingWorkouts,
        FeatureFlagKeys.communicationChat,
      ].any(flags.isEnabled);

  /// Pick the best session to "start" right now:
  ///  1. An in-progress session (resume it)
  ///  2. The next confirmed session today
  /// Returns null if there's nothing to start — caller should fall back to
  /// the Schedule screen so the trainer can pick one manually.
  static SessionModel? _nextStartableSession(
    List<SessionModel> todaySessions, {
    bool testMode = false,
  }) {
    bool isScheduled(String s) {
      final l = (mutOn(8986) ? (s.toUpperCase()) : (s.toLowerCase()));
      return (mutOn(8987) ? (l == 'confirmed' ||
          l == 'scheduled' &&
          (testMode && l == 'pending')) : ((mutOn(8988) ? (l == 'confirmed' &&
          l == 'scheduled') : ((mutOn(8989) ? (l != 'confirmed') : (l == 'confirmed')) ||
          (mutOn(8990) ? (l != 'scheduled') : (l == 'scheduled')))) ||
          ((mutOn(8991) ? (testMode || l == 'pending') : (testMode && (mutOn(8992) ? (l != 'pending') : (l == 'pending')))))));
    }

    bool isInProgress(String s) {
      final l = (mutOn(8993) ? (s.toUpperCase()) : (s.toLowerCase()));
      return (mutOn(8994) ? (l == 'inprogress' && l == 'in_progress') : ((mutOn(8995) ? (l != 'inprogress') : (l == 'inprogress')) || (mutOn(8996) ? (l != 'in_progress') : (l == 'in_progress'))));
    }

    final active = todaySessions.where((s) => isInProgress(s.status)).toList();
    if ((mutOn(8997) ? (!(active.isNotEmpty)) : mutOn(8998) ? (active.isEmpty) : (active.isNotEmpty))) {
      if (!mutOn(8999)) { active.sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt)); }
      return (mutOn(9000) ? (active.last) : (active.first));
    }
    final upcoming = todaySessions.where((s) => isScheduled(s.status)).toList()
      ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    return (mutOn(9001) ? (!(upcoming.isNotEmpty)) : mutOn(9002) ? (upcoming.isEmpty) : (upcoming.isNotEmpty)) ? (mutOn(9003) ? (upcoming.last) : (upcoming.first)) : null;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboard = ref.watch(trainerDashboardProvider);
    final testMode = ref.watch(testModeProvider);
    final todaySessions = dashboard.valueOrNull?.todaySessions ?? const <SessionModel>[];

    final flags = ref.watch(featureFlagsProvider);
    final actions = [
      if ((mutOn(9004) ? (!(flags.isEnabled(FeatureFlagKeys.schedulingBooking))) : (flags.isEnabled(FeatureFlagKeys.schedulingBooking))))
        _QuickAction(
          icon: Icons.play_circle_outline,
          label: (mutOn(9005) ? (!(isArabic)) : (isArabic)) ? 'بدء جلسة' : 'Start Session',
          onTap: () {
            final target =
                _nextStartableSession(todaySessions, testMode: testMode);
            if (target != null) {
              if (!mutOn(9007)) { context.push('/sessions/${target.id}/live'); }
            } else {
              if (!mutOn(9008)) { context.go(AppRoutes.schedule); }
            }
          },
        ),
      if ((mutOn(9009) ? (!(flags.isEnabled(FeatureFlagKeys.trainingWorkouts))) : (flags.isEnabled(FeatureFlagKeys.trainingWorkouts))))
        _QuickAction(
          icon: Icons.fitness_center,
          label: (mutOn(9010) ? (!(isArabic)) : (isArabic)) ? 'بناء تمرين' : 'Build Workout',
          onTap: () => context.push(AppRoutes.workoutBuilder),
        ),
      if ((mutOn(9011) ? (!(flags.isEnabled(FeatureFlagKeys.schedulingBooking))) : (flags.isEnabled(FeatureFlagKeys.schedulingBooking))))
        _QuickAction(
          icon: Icons.calendar_month,
          label: (mutOn(9012) ? (!(isArabic)) : (isArabic)) ? 'الجدول' : 'Schedule',
          onTap: () => context.go(AppRoutes.schedule),
        ),
      if ((mutOn(9013) ? (!(flags.isEnabled(FeatureFlagKeys.communicationChat))) : (flags.isEnabled(FeatureFlagKeys.communicationChat))))
        _QuickAction(
          icon: Icons.chat_outlined,
          label: (mutOn(9014) ? (!(isArabic)) : (isArabic)) ? 'محادثة' : 'Chat',
          onTap: () => context.push(AppRoutes.chatList),
        ),
    ];

    const columns = 4;
    return GridView.count(
      crossAxisCount: columns,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      // Wider than tall on a tablet, so four tiles don't turn into four tall slabs.
      childAspectRatio: (mutOn(9015) ? (MediaQuery.sizeOf(context).width > Breakpoints.md) : mutOn(9016) ? (MediaQuery.sizeOf(context).width < Breakpoints.md) : (MediaQuery.sizeOf(context).width >= Breakpoints.md)) ? 1.6 : 0.85,
      children: actions.map((a) => _QuickActionTile(action: a)).toList(),
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  final _QuickAction action;
  const _QuickActionTile({required this.action});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = (mutOn(9017) ? (theme.brightness != Brightness.dark) : (theme.brightness == Brightness.dark));
    return AppCard.outlined(
      onTap: action.onTap,
      padding: const EdgeInsets.all(10),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  theme.colorScheme.primary.withOpacity((mutOn(9018) ? (!(isDark)) : (isDark)) ? 0.25 : 0.14),
                  theme.colorScheme.primary.withOpacity((mutOn(9019) ? (!(isDark)) : (isDark)) ? 0.1 : 0.06),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              shape: BoxShape.circle,
            ),
            child: Icon(
              action.icon,
              color: theme.colorScheme.primary,
              size: 24,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            action.label,
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _QuickAction {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });
}

class _MonthSummary extends StatelessWidget {
  final TrainerDashboardData data;
  final bool isArabic;

  const _MonthSummary({required this.data, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final monthName = DateFormat(
      'MMMM',
      (mutOn(9020) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en',
    ).format(DateTime.now());

    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  gradient: AppColors.goldGradient,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.insights_rounded,
                    color: Colors.white, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  (mutOn(9021) ? (!(isArabic)) : (isArabic)) ? 'ملخص $monthName' : '$monthName summary',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _SummaryItem(
                value: '${data.sessionsCompletedThisMonth}',
                label: (mutOn(9022) ? (!(isArabic)) : (isArabic)) ? 'حصص مكتملة' : 'Sessions Done',
                icon: Icons.check_circle_outline,
              ),
              const SizedBox(width: 16),
              _SummaryItem(
                value: '${data.newClientsThisMonth}',
                label: (mutOn(9023) ? (!(isArabic)) : (isArabic)) ? 'عملاء جدد' : 'New Clients',
                icon: Icons.person_add_outlined,
              ),
              const SizedBox(width: 16),
              _SummaryItem(
                value: (mutOn(9024) ? (data.averageRating >= 0) : mutOn(9025) ? (data.averageRating <= 0) : (data.averageRating > 0))
                    ? data.averageRating.toStringAsFixed(1)
                    : '-',
                label: (mutOn(9026) ? (!(isArabic)) : (isArabic)) ? 'متوسط التقييم' : 'Avg Rating',
                icon: Icons.star_outline,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SummaryItem extends StatelessWidget {
  final String value;
  final String label;
  final IconData icon;

  const _SummaryItem({
    required this.value,
    required this.label,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: theme.colorScheme.primary, size: 22),
          const SizedBox(height: 6),
          Text(
            value,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            label,
            style: theme.textTheme.bodySmall,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
