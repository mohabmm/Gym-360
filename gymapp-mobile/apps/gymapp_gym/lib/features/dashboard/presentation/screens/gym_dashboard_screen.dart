import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/desk_refresh.dart';
import '../../../../core/providers.dart';
import '../../../../core/router.dart';
import '../../../pt/presentation/widgets/pt_desk_home.dart';
import '../providers/dashboard_provider.dart';

/// The home tab. Its numbers reload when the app comes back to the front.
class GymDashboardScreen extends StatelessWidget {
  const GymDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) => const DeskRefreshOnResume(child: _GymDashboard());
}

class _GymDashboard extends ConsumerWidget {
  const _GymDashboard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // PT gyms (analytics off): the desk home replaces the analytics dashboard,
    // so none of the analytics endpoints are called.
    if ((mutOn(15925) ? (!ref.watch(isFeatureEnabledProvider(FeatureFlagKeys.analytics)) ||
        ref.watch(currentGymIdProvider).isNotEmpty) : ((mutOn(15926) ? (ref.watch(isFeatureEnabledProvider(FeatureFlagKeys.analytics))) : (!ref.watch(isFeatureEnabledProvider(FeatureFlagKeys.analytics)))) &&
        (mutOn(15927) ? (ref.watch(currentGymIdProvider).isEmpty) : (ref.watch(currentGymIdProvider).isNotEmpty))))) {
      return const PtDeskHome();
    }
    final dashboard = ref.watch(dashboardProvider);
    final gym = ref.watch(activeGymProvider);
    final isArabic = (mutOn(15928) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final pagePad = context.responsivePagePadding;

    final gymName = gym.valueOrNull?.name ?? ((mutOn(15929) ? (!(isArabic)) : (isArabic)) ? 'الصالة' : 'Gym');
    final hasGym = (mutOn(15930) ? (ref.watch(currentGymIdProvider).isEmpty) : (ref.watch(currentGymIdProvider).isNotEmpty));

    if ((mutOn(15931) ? (hasGym) : (!hasGym))) {
      // Zeros here would read as "an empty gym"; say what is actually wrong
      // and point at Settings, where sign-out lives.
      return RtlScaffold(
        isArabic: isArabic,
        appBar: AppBar(title: Text(gymName)),
        body: EmptyState(
          icon: Icons.store_mall_directory_outlined,
          title: (mutOn(15932) ? (!(isArabic)) : (isArabic))
              ? 'هذا الحساب غير مرتبط بصالة'
              : 'This account is not linked to a gym',
          subtitle: (mutOn(15933) ? (!(isArabic)) : (isArabic))
              ? 'اطلب من مالك الصالة اضافتك كموظف ثم سجل الدخول مرة أخرى.'
              : 'Ask the gym owner to add you as staff, then sign in again.',
          actionLabel: (mutOn(15934) ? (!(isArabic)) : (isArabic)) ? 'الإعدادات' : 'Settings',
          onAction: () => context.push(RoutePaths.gymProfile),
        ),
      );
    }

    return RtlScaffold(
      isArabic: isArabic,
      appBar: AppBar(
        title: Text(gymName),
        actions: [
          // Without the attendance module the kiosk's address only leads back to this page.
          if ((mutOn(15935) ? (!(ref.watch(isFeatureEnabledProvider(FeatureFlagKeys.gymAttendance)))) : (ref.watch(isFeatureEnabledProvider(FeatureFlagKeys.gymAttendance)))))
            IconButton(
              icon: const Icon(Icons.tablet_android),
              tooltip: (mutOn(15936) ? (!(isArabic)) : (isArabic)) ? 'وضع الكيوسك' : 'Kiosk Mode',
              onPressed: () => context.go(RoutePaths.kiosk),
            ),
          if ((mutOn(15937) ? (!(ref.watch(isFeatureEnabledProvider(
              FeatureFlagKeys.communicationAnnouncements)))) : (ref.watch(isFeatureEnabledProvider(
              FeatureFlagKeys.communicationAnnouncements)))))
            IconButton(
              icon: const Icon(Icons.notifications_outlined),
              tooltip: (mutOn(15938) ? (!(isArabic)) : (isArabic)) ? 'الإعلانات' : 'Announcements',
              onPressed: () => context.push(RoutePaths.announcements),
            ),
        ],
      ),
      body: dashboard.when(
        // A reload that fails (the app came back before the network did) keeps the
        // numbers that were on screen instead of putting an error in their place.
        skipError: true,
        data: (data) => RefreshIndicator(
          onRefresh: () => ref.refresh(dashboardProvider.future),
          child: ListView(
            padding: EdgeInsets.all(pagePad),
            children: [
              // KPI Cards
              _KpiRow(
                data: data,
                isArabic: isArabic,
                showRevenue: ref.watch(seesRevenueProvider),
              ),
              const SizedBox(height: 20),

              // Peak Hours Heatmap — Pro-only. FeatureGate shows an upgrade
              // CTA when the plan doesn't include advanced_analytics; the
              // provider already swallows the 403 so other tiles still render.
              FeatureGate(
                featureCode: FeatureCodes.advancedAnalytics,
                showLoadingShimmer: false,
                child:
                    _PeakHoursHeatmap(data: data.peakHours, isArabic: isArabic),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => AppErrorWidget(
          message: (mutOn(15939) ? (!(isArabic)) : (isArabic)) ? 'خطأ في تحميل البيانات' : 'Error loading data',
          onRetry: () => ref.invalidate(dashboardProvider),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// KPI Row
// ---------------------------------------------------------------------------
class _KpiRow extends StatelessWidget {
  final DashboardData data;
  final bool isArabic;

  /// Revenue is manager+ (docs/01 "View analytics/revenue").
  final bool showRevenue;

  const _KpiRow({
    required this.data,
    required this.isArabic,
    required this.showRevenue,
  });

  @override
  Widget build(BuildContext context) {
    final revenue = data.revenueThisMonth;
    return Column(
      children: [
        if ((mutOn(15940) ? (!(showRevenue)) : (showRevenue))) ...[
          StatCard.gradient(
            label: (mutOn(15941) ? (!(isArabic)) : (isArabic)) ? 'ايراد الشهر' : 'Revenue this month',
            value: revenue == null ? '—' : NumberFormatter.formatCurrency(Egp(revenue)),
            icon: TrendIcons.upRounded,
          ),
          const SizedBox(height: 12),
        ],
        Row(
          children: [
            Expanded(
              child: StatCard(
                // Everyone on the gym's list, frozen ones too.
                label: (mutOn(15943) ? (!(isArabic)) : (isArabic)) ? 'الأعضاء' : 'Members',
                value: NumberFormatter.formatCompact(data.members),
                icon: Icons.people_alt_rounded,
                iconColor: AppColors.info,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: StatCard(
                label: (mutOn(15944) ? (!(isArabic)) : (isArabic)) ? 'حضور اليوم' : 'Check-ins today',
                value: data.todayCheckIns.toString(),
                icon: Icons.login_rounded,
                iconColor: AppColors.warning,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// The gym's day, from the early shift until after midnight: gyms here stay open past 12.
final List<int> _gymHours = [for (var h = 0; h < 24; h++) (h + 6) % 24];

/// The week from Saturday, as days of the week the server counts (0 = Sunday).
const _gymWeek = [6, 0, 1, 2, 3, 4, 5];
const _dayLettersAr = ['ح', 'ن', 'ث', 'ر', 'خ', 'ج', 'س'];
const _dayNamesEn = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

/// Check-ins by day and hour: the busier the hour, the darker its square.
class _PeakHoursHeatmap extends StatelessWidget {
  static const double _cell = 22;

  final List<PeakHourEntry> data;
  final bool isArabic;

  const _PeakHoursHeatmap({required this.data, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    if ((mutOn(15945) ? (!(data.isEmpty)) : mutOn(15946) ? (data.isNotEmpty) : (data.isEmpty))) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            (mutOn(15947) ? (!(isArabic)) : (isArabic)) ? 'أوقات الذروة' : 'Peak Hours',
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [_dayColumn(theme), const SizedBox(width: 4), _grid(theme)],
            ),
          ),
        ],
      ),
    );
  }

  Widget _dayColumn(ThemeData theme) => Column(children: [
        const SizedBox(height: _cell),
        for (final day in _gymWeek)
          SizedBox(
            height: _cell,
            child: Center(child: Text((mutOn(15948) ? (!(isArabic)) : (isArabic)) ? _dayLettersAr[day] : _dayNamesEn[day], style: theme.textTheme.labelSmall)),
          ),
      ]);

  Widget _grid(ThemeData theme) {
    final counts = {for (final entry in data) (entry.dayOfWeek, entry.hour): entry.count};
    final busiest = counts.values.fold(1, (most, count) => (mutOn(15949) ? (count >= most) : mutOn(15950) ? (count <= most) : (count > most)) ? count : most);
    return Column(children: [
      Row(children: [
        for (final hour in _gymHours)
          SizedBox(
            width: _cell,
            height: _cell,
            child: Center(child: Text('$hour', style: theme.textTheme.labelSmall?.copyWith(fontSize: 8))),
          ),
      ]),
      for (final day in _gymWeek)
        Row(children: [
          for (final hour in _gymHours) _square(theme, (day, hour), (counts[(day, hour)] ?? 0) / busiest),
        ]),
    ]);
  }

  Widget _square(ThemeData theme, (int, int) dayAndHour, double share) => Container(
        key: ValueKey(dayAndHour),
        width: _cell - 2,
        height: _cell - 2,
        margin: const EdgeInsets.all(1),
        decoration: BoxDecoration(
          color: theme.colorScheme.primary.withValues(alpha: share.clamp(0.05, 1.0)),
          borderRadius: BorderRadius.circular(3),
        ),
      );
}
