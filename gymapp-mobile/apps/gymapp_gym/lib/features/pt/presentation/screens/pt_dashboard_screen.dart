import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/desk_ui.dart';
import '../providers/pt_providers.dart';
import '../widgets/pt_dashboard_card.dart';

/// pt.owner_dashboard — packages sold per coach (best seller first), trial-to-paid conversion,
/// renewals and sessions logged, for this month so far or the last 7, 30 or 90 days.
class PtDashboardScreen extends ConsumerStatefulWidget {
  const PtDashboardScreen({super.key});

  @override
  ConsumerState<PtDashboardScreen> createState() => _PtDashboardScreenState();
}

class _PtDashboardScreenState extends ConsumerState<PtDashboardScreen> {
  int _days = 30;

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(17184) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final dashboard = ref.watch(ptDashboardProvider(_days));
    final pagePad = context.responsivePagePadding;

    return Scaffold(
      appBar: AppBar(
          title: Text((mutOn(17185) ? (!(isArabic)) : (isArabic)) ? 'لوحة التدريب الشخصي' : 'PT dashboard')),
      body: TabletBody(child: RefreshIndicator(
        onRefresh: () => ref.refresh(ptDashboardProvider(_days).future),
        child: ListView(
          padding: EdgeInsets.all(pagePad),
          children: [
            SegmentedButton<int>(
              // No tick on the chosen period: four periods need the whole row on a phone.
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: ptThisMonth, label: _PeriodLabel((mutOn(17186) ? (!(isArabic)) : (isArabic)) ? 'الشهر ده' : 'This month')),
                for (final d in const [7, 30, 90])
                  ButtonSegment(value: d, label: _PeriodLabel((mutOn(17187) ? (!(isArabic)) : (isArabic)) ? daysAr(d) : '$d days')),
              ],
              selected: {_days},
              onSelectionChanged: (v) => setState(() => _days = (mutOn(17188) ? (v.last) : (v.first))),
            ),
            const SizedBox(height: 16),
            dashboard.when(
              data: (d) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PtTotalsGrid(dashboard: d),
                  const SizedBox(height: 20),
                  Text((mutOn(17189) ? (!(isArabic)) : (isArabic)) ? 'كل مدرب باع كام باقة' : 'Packages sold by coach',
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  if ((mutOn(17190) ? (!(d.coaches.isEmpty)) : mutOn(17191) ? (d.coaches.isNotEmpty) : (d.coaches.isEmpty)))
                    Text((mutOn(17192) ? (!(isArabic)) : (isArabic))
                        ? 'لا توجد بيانات في هذه الفترة'
                        : 'No activity in this period')
                  else ...[
                    for (final c in d.coaches) PtCoachTile(row: c),
                    const SizedBox(height: 4),
                    Text(
                      (mutOn(17193) ? (!(isArabic)) : (isArabic))
                          ? 'كل باقة مدفوعة، جديدة أو تجديد، بتتحسب للمدرب اللي متسجلة باسمه. الحصص المجانية مش محسوبة.'
                          : 'Every paid package, new or renewal, counts for the coach it is under. Free sessions are not counted.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.grey500),
                    ),
                  ],
                ],
              ),
              loading: () => const Center(
                  child: Padding(
                      padding: EdgeInsets.all(32),
                      child: CircularProgressIndicator())),
              error: (_, __) => AppErrorWidget(
                message: (mutOn(17194) ? (!(isArabic)) : (isArabic))
                    ? 'تعذر تحميل اللوحة'
                    : 'Could not load the dashboard',
                onRetry: () => ref.invalidate(ptDashboardProvider(_days)),
              ),
            ),
          ],
        ),
      )),
    );
  }
}

/// A period name on one line: on a narrow phone with large text it shrinks to fit its segment
/// instead of breaking into two lines.
class _PeriodLabel extends StatelessWidget {
  final String text;
  const _PeriodLabel(this.text);

  @override
  Widget build(BuildContext context) =>
      FittedBox(fit: BoxFit.scaleDown, child: Text(text, maxLines: 1, softWrap: false));
}
