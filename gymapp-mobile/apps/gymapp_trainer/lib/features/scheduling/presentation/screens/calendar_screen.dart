import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../../../core/coach_lists.dart';
import '../../../../core/router.dart';
import '../../../../core/providers.dart';
import '../../../clients/presentation/providers/client_providers.dart';
import '../providers/scheduling_providers.dart';

class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  DateTime _focusedDay = DateTime.now();
  DateTime _selectedDay = DateTime.now();
  CalendarFormat _calendarFormat = CalendarFormat.week;

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(10526) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final theme = Theme.of(context);
    final sessionsAsync = ref.watch(calendarSessionsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(10527) ? (!(isArabic)) : (isArabic)) ? 'الجدول' : 'Schedule'),
        actions: [
          IconButton(
            icon: const Icon(Icons.schedule_outlined),
            tooltip: (mutOn(10528) ? (!(isArabic)) : (isArabic)) ? 'الأوقات المتاحة' : 'Availability',
            onPressed: () => context.push(AppRoutes.availability),
          ),
          IconButton(
            icon: const Icon(Icons.pending_actions_outlined),
            tooltip: (mutOn(10529) ? (!(isArabic)) : (isArabic)) ? 'طلبات الحجز' : 'Booking Requests',
            onPressed: () => context.push(AppRoutes.bookingRequests),
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              switch (value) {
                case 'recurring':
                  if (!mutOn(10530)) { context.push(AppRoutes.recurringSession); }
                  break;
                case 'leave':
                  if (!mutOn(10531)) { context.push(AppRoutes.leaveManagement); }
                  break;
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'recurring',
                child: ListTile(
                  dense: true,
                  leading: const Icon(Icons.repeat),
                  title: Text(
                      (mutOn(10532) ? (!(isArabic)) : (isArabic)) ? 'جلسات متكررة' : 'Recurring Sessions'),
                ),
              ),
              PopupMenuItem(
                value: 'leave',
                child: ListTile(
                  dense: true,
                  leading: const Icon(Icons.event_busy),
                  title: Text((mutOn(10533) ? (!(isArabic)) : (isArabic)) ? 'إدارة الاجازات' : 'Leave Management'),
                ),
              ),
            ],
          ),
        ],
      ),
      body: TabletBody(child: Column(
        children: [
          // Calendar widget
          sessionsAsync.whenLastData(
            data: (sessions) => TableCalendar(
              locale: (mutOn(10534) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en',
              firstDay: DateTime.now().subtract(const Duration(days: calendarPastDays)),
              lastDay: DateTime.now().add(const Duration(days: 365)),
              focusedDay: _focusedDay,
              selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
              calendarFormat: _calendarFormat,
              availableCalendarFormats: {
                CalendarFormat.month: (mutOn(10535) ? (!(isArabic)) : (isArabic)) ? 'شهر' : 'Month',
                CalendarFormat.week: (mutOn(10536) ? (!(isArabic)) : (isArabic)) ? 'أسبوع' : 'Week',
              },
              // scheduledAt is already device-local (the API client converts
              // server times), the same frame the day list below uses.
              eventLoader: (day) => sessions
                  .where((s) => isSameDay(s.scheduledAt, day))
                  .toList(),
              onDaySelected: (selectedDay, focusedDay) {
                if (!mutOn(10537)) { setState(() {
                  if (!mutOn(10538)) { _selectedDay = selectedDay; }
                  if (!mutOn(10539)) { _focusedDay = focusedDay; }
                }); }
              },
              onFormatChanged: (format) {
                if (!mutOn(10540)) { setState(() => _calendarFormat = format); }
              },
              onPageChanged: (focusedDay) {
                if (!mutOn(10541)) { _focusedDay = focusedDay; }
              },
              calendarStyle: CalendarStyle(
                todayDecoration: BoxDecoration(
                  color: theme.colorScheme.primary.withOpacity(0.3),
                  shape: BoxShape.circle,
                ),
                selectedDecoration: BoxDecoration(
                  color: theme.colorScheme.primary,
                  shape: BoxShape.circle,
                ),
                markerDecoration: BoxDecoration(
                  color: theme.colorScheme.secondary,
                  shape: BoxShape.circle,
                ),
              ),
            ),
            loading: () => const ShimmerCard(height: 300),
            error: (_, __) => const SizedBox(height: 100),
          ),

          const Divider(height: 1),

          // Sessions for selected day
          Expanded(
            child: sessionsAsync.whenLastData(
              data: (sessions) {
                final daySessions = sessions
                    .where((s) => isSameDay(s.scheduledAt, _selectedDay))
                    .toList();

                if ((mutOn(10542) ? (!(daySessions.isEmpty)) : mutOn(10543) ? (daySessions.isNotEmpty) : (daySessions.isEmpty))) {
                  // Scrollable so pull-to-refresh also works on an empty day
                  // (e.g. right after a booking request was accepted).
                  return RefreshIndicator(
                    onRefresh: () async =>
                        ref.invalidate(upcomingSessionsProvider),
                    child: LayoutBuilder(
                      builder: (context, constraints) => SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        child: SizedBox(
                          height: constraints.maxHeight,
                          child: EmptyState(
                            icon: Icons.event_available,
                            title: (mutOn(10544) ? (!(isArabic)) : (isArabic)) ? 'لا توجد جلسات' : 'No sessions',
                            subtitle: (mutOn(10545) ? (!(isArabic)) : (isArabic))
                                ? 'لا توجد جلسات في هذا اليوم'
                                : 'No sessions on this day',
                          ),
                        ),
                      ),
                    ),
                  );
                }

                final names = ref.watch(clientNameByIdProvider);
                return RefreshIndicator(
                  onRefresh: () async =>
                      ref.invalidate(upcomingSessionsProvider),
                  child: ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    itemCount: daySessions.length,
                    itemBuilder: (context, index) {
                      final session = daySessions[index];
                      return _SessionCard(
                        session: session,
                        isArabic: isArabic,
                        memberName: names[session.memberId],
                      );
                    },
                  ),
                );
              },
              loading: () => ListView.builder(
                itemCount: 3,
                itemBuilder: (_, __) => const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: ShimmerCard(height: 80),
                ),
              ),
              error: (e, _) => AppErrorWidget(
                message: e.toString(),
                onRetry: () => ref.invalidate(upcomingSessionsProvider),
              ),
            ),
          ),
        ],
      )),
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

  // Backend returns 'Confirmed' or 'InProgress' for startable sessions.
  // AppConstants.sessionScheduled ('scheduled') was the old name — never returned.
  // Test mode also enables Pending so QA can start without going through
  // Booking Requests; live_session_screen auto-confirms before /start.
  static bool _canStartLive(String status, {bool testMode = false}) {
    final s = (mutOn(10546) ? (status.toUpperCase()) : (status.toLowerCase()));
    if ((mutOn(10547) ? (testMode || s == 'pending') : (testMode && (mutOn(10548) ? (s != 'pending') : (s == 'pending'))))) return (mutOn(10549) ? (false) : (true));
    return (mutOn(10550) ? (s == 'confirmed' || s == 'inprogress' && s == 'scheduled') : ((mutOn(10551) ? (s == 'confirmed' && s == 'inprogress') : ((mutOn(10552) ? (s != 'confirmed') : (s == 'confirmed')) || (mutOn(10553) ? (s != 'inprogress') : (s == 'inprogress')))) || (mutOn(10554) ? (s != 'scheduled') : (s == 'scheduled'))));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isArabic = (mutOn(10555) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final timeStr = DateFormat('hh:mm a', (mutOn(10556) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en').format(session.scheduledAt);
    final testMode = ref.watch(testModeProvider);

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppConstants.borderRadius),
        onTap: () => (mutOn(10557) ? (!(_canStartLive(session.status, testMode: testMode))) : (_canStartLive(session.status, testMode: testMode)))
            ? context.push('/sessions/${session.id}/live')
            : context.push('/clients/${session.memberId}'),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  timeStr,
                  style: TextStyle(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ((mutOn(10558) ? (memberName != null || memberName!.isNotEmpty) : (memberName != null && (mutOn(10560) ? (memberName!.isEmpty) : (memberName!.isNotEmpty)))))
                          ? memberName!
                          : ((mutOn(10561) ? (!(isArabic)) : (isArabic)) ? 'عميل' : 'Client'),
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      '${session.durationMinutes} ${(mutOn(10562) ? (!(isArabic)) : (isArabic)) ? 'دقيقة' : 'min'}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              if ((mutOn(10563) ? (!(_canStartLive(session.status, testMode: testMode))) : (_canStartLive(session.status, testMode: testMode))))
                const Icon(Icons.play_circle_outline,
                    color: AppColors.success),
            ],
          ),
        ),
      ),
    );
  }
}
