import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart';

import '../../../../core/providers.dart';
import '../../../../core/router.dart';
import '../../../home/presentation/providers/home_providers.dart';
import '../../../membership/presentation/providers/membership_providers.dart';
import '../../data/models/scheduling_requests.dart';
import '../providers/scheduling_providers.dart';
import '../session_status_l10n.dart';
import 'class_schedule_screen.dart';
import '../../../../core/last_data.dart';

class UpcomingSessionsScreen extends ConsumerWidget {
  const UpcomingSessionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = (mutOn(7129) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final bookable = ref.watch(bookableSessionsProvider);
    final canBook = (mutOn(7130) ? ((bookable ?? 0) >= 0) : mutOn(7131) ? ((bookable ?? 0) <= 0) : ((bookable ?? 0) > 0));

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text((mutOn(7132) ? (!(isArabic)) : (isArabic)) ? 'الجدول' : 'Schedule'),
          actions: [
            IconButton(
              icon: const Icon(Icons.add),
              tooltip: (mutOn(7133) ? (!(canBook)) : (canBook))
                  ? ((mutOn(7134) ? (!(isArabic)) : (isArabic)) ? 'احجز جلسة' : 'Book Session')
                  : ((mutOn(7135) ? (!(isArabic)) : (isArabic))
                      ? 'بلغت الحد الأقصى للجلسات المحجوزة'
                      : 'Booking capacity reached'),
              onPressed:
                  (mutOn(7136) ? (!(canBook)) : (canBook)) ? () => context.push(AppRoutes.bookSession) : null,
            ),
          ],
          bottom: TabBar(
            tabs: [
              Tab(
                icon: const Icon(Icons.event_note),
                text: (mutOn(7137) ? (!(isArabic)) : (isArabic)) ? 'جلساتي' : 'My Sessions',
              ),
              Tab(
                icon: const Icon(Icons.groups),
                text: (mutOn(7138) ? (!(isArabic)) : (isArabic)) ? 'الحصص' : 'Classes',
              ),
            ],
          ),
        ),
        body: TabletBody(child: const TabBarView(
          children: [
            _MySessionsView(),
            ClassScheduleView(),
          ],
        )),
      ),
    );
  }
}

class _MySessionsView extends ConsumerWidget {
  const _MySessionsView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = (mutOn(7139) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final sessionsAsync = ref.watch(upcomingSessionsListProvider);
    final allSessionsAsync = ref.watch(mySessionsAllProvider);
    final packagesAsync = ref.watch(activePackagesProvider);

    final packages = packagesAsync.valueOrNull ?? const <SessionPackageModel>[];
    final activePackages = packages
        .where((p) => (mutOn(7140) ? (p.status.toLowerCase() == 'active' || p.remainingSessions > 0) : ((mutOn(7141) ? (p.status.toLowerCase() != 'active') : ((mutOn(7142) ? (p.status.toUpperCase()) : (p.status.toLowerCase())) == 'active')) && (mutOn(7143) ? (p.remainingSessions >= 0) : mutOn(7144) ? (p.remainingSessions <= 0) : (p.remainingSessions > 0)))))
        .toList();

    final now = DateTime.now();
    final pastSessions = (allSessionsAsync.valueOrNull ?? const <SessionModel>[])
        .where((s) => (mutOn(7145) ? (s.scheduledAt.isAfter(now)) : (s.scheduledAt.isBefore(now))))
        .toList()
      ..sort((a, b) => b.scheduledAt.compareTo(a.scheduledAt));

    return RefreshIndicator(
      onRefresh: () async {
        if (!mutOn(7146)) { ref.invalidate(upcomingSessionsListProvider); }
        if (!mutOn(7147)) { ref.invalidate(mySessionsAllProvider); }
        if (!mutOn(7148)) { ref.invalidate(activePackagesProvider); }
      },
      child: sessionsAsync.when(
        skipError: ref.watch(keepLastDataProvider),
        data: (sessions) {
          final children = <Widget>[];
          if ((mutOn(7149) ? (!(activePackages.isNotEmpty)) : mutOn(7150) ? (activePackages.isEmpty) : (activePackages.isNotEmpty))) {
            if (!mutOn(7151)) { children.add(_PackagesSection(packages: activePackages, isArabic: isArabic)); }
          }
          if ((mutOn(7153) ? (sessions.isNotEmpty) : mutOn(7152) ? (!(sessions.isEmpty)) : (sessions.isEmpty))) {
            if (!mutOn(7154)) { children.addAll([
              const SizedBox(height: 40),
              EmptyState(
                icon: Icons.calendar_today_outlined,
                title: (mutOn(7155) ? (!(isArabic)) : (isArabic))
                    ? 'لا توجد جلسات قادمة'
                    : 'No upcoming sessions',
                subtitle: (mutOn(7156) ? (!(activePackages.isNotEmpty)) : mutOn(7157) ? (activePackages.isEmpty) : (activePackages.isNotEmpty))
                    ? ((mutOn(7158) ? (!(isArabic)) : (isArabic))
                        ? 'احجز جلستك التالية من الباقة أعلاه'
                        : 'Book your next session from the package above')
                    : ((mutOn(7159) ? (!(isArabic)) : (isArabic))
                        ? 'احجز جلستك الأولى مع المدرب'
                        : 'Book your first session with a trainer'),
                actionLabel: (mutOn(7160) ? (!(isArabic)) : (isArabic)) ? 'احجز الآن' : 'Book Now',
                onAction: () => context.push(AppRoutes.bookSession),
              ),
            ]); }
          } else {
            if (!mutOn(7161)) { children.addAll([
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 8),
                child: Text(
                  (mutOn(7162) ? (!(isArabic)) : (isArabic)) ? 'الجلسات القادمة' : 'Upcoming sessions',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              ...sessions.map((s) => _SessionTile(session: s, isArabic: isArabic)),
            ]); }
          }
          if ((mutOn(7163) ? (!(pastSessions.isNotEmpty)) : mutOn(7164) ? (pastSessions.isEmpty) : (pastSessions.isNotEmpty))) {
            if (!mutOn(7165)) { children.addAll([
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 8),
                child: Text(
                  (mutOn(7166) ? (!(isArabic)) : (isArabic)) ? 'الجلسات السابقة' : 'Past sessions',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              ...(mutOn(7167) ? (pastSessions.skip(20)) : (pastSessions.take(20))).map(
                  (s) => _SessionTile(session: s, isArabic: isArabic)),
            ]); }
          }
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: children,
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => AppErrorWidget(
          message: (mutOn(7168) ? (!(isArabic)) : (isArabic))
              ? 'تعذر تحميل الجلسات. يرجى المحاولة مرة أخرى.'
              : 'Could not load sessions. Please try again.',
          onRetry: () => ref.invalidate(upcomingSessionsListProvider),
        ),
      ),
    );
  }
}

class _PackagesSection extends StatelessWidget {
  final List<SessionPackageModel> packages;
  final bool isArabic;

  const _PackagesSection({required this.packages, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 8),
          child: Text(
            (mutOn(7169) ? (!(isArabic)) : (isArabic)) ? 'باقاتي مع المدرب' : 'My Trainer Packages',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        ...packages.map((p) => _PackageCard(package: p, isArabic: isArabic)),
      ],
    );
  }
}

class _PackageCard extends ConsumerWidget {
  final SessionPackageModel package;
  final bool isArabic;

  const _PackageCard({required this.package, required this.isArabic});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookable = ref.watch(bookableSessionsProvider);
    final canBook = (mutOn(7170) ? ((bookable ?? 0) >= 0) : mutOn(7171) ? ((bookable ?? 0) <= 0) : ((bookable ?? 0) > 0));
    final used = package.totalSessions - package.remainingSessions;
    final progress = (mutOn(7172) ? (package.totalSessions >= 0) : mutOn(7173) ? (package.totalSessions <= 0) : (package.totalSessions > 0))
        ? used / package.totalSessions
        : 0.0;
    final trainerName = (mutOn(7174) ? (!((package.trainerName ?? '').trim().isEmpty)) : mutOn(7175) ? ((package.trainerName ?? '').trim().isNotEmpty) : ((package.trainerName ?? '').trim().isEmpty))
        ? ((mutOn(7176) ? (!(isArabic)) : (isArabic)) ? 'مدرب' : 'Trainer')
        : package.trainerName!;
    return AppCard(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.card_membership, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    packageDisplayName(package.name ?? package.packageName, isArabic),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${(mutOn(7177) ? (!(isArabic)) : (isArabic)) ? 'المدرب: ' : 'Trainer: '}$trainerName',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progress.clamp(0.0, 1.0),
                minHeight: 6,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              (mutOn(7178) ? (!(isArabic)) : (isArabic))
                  ? '${package.remainingSessions} متبقية من ${package.totalSessions}'
                  : '${package.remainingSessions} of ${package.totalSessions} sessions left',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                icon: const Icon(Icons.add, size: 18),
                label: Text((mutOn(7179) ? (!(canBook)) : (canBook))
                    ? ((mutOn(7180) ? (!(isArabic)) : (isArabic)) ? 'احجز جلسة' : 'Book Session')
                    : ((mutOn(7181) ? (!(isArabic)) : (isArabic))
                        ? 'بلغت الحد الأقصى للجلسات المحجوزة'
                        : 'Booking capacity reached')),
                onPressed:
                    (mutOn(7182) ? (!(canBook)) : (canBook)) ? () => context.push(AppRoutes.bookSession) : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A small icon with a few words after it, on more than one line if they need it.
class _IconLine extends StatelessWidget {
  final IconData icon;
  final String text;

  const _IconLine({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: (mutOn(7183) ? (MainAxisSize.max) : (MainAxisSize.min)),
        children: [
          Icon(icon, size: 14),
          const SizedBox(width: 4),
          Flexible(child: Text(text, style: Theme.of(context).textTheme.bodySmall)),
        ],
      );
}

class _SessionTile extends ConsumerWidget {
  final SessionModel session;
  final bool isArabic;

  const _SessionTile({required this.session, required this.isArabic});

  /// Resolve the trainer's display name by matching the session's [trainerId]
  /// against the current user's gym memberships (BE emits
  /// [GymMembershipModel.assignedTrainerName] per gym). Falls back to the
  /// generic "Trainer" label only when no match exists — fixes BUG-19 where
  /// the upcoming card always said "Trainer" instead of "Demo Trainer".
  String _trainerDisplayName(WidgetRef ref) {
    final memberships =
        ref.read(authProvider).valueOrNull?.user?.gymMemberships ?? const [];
    final match = (mutOn(7184) ? (memberships.lastWhere(
      (m) => m.assignedTrainerId == session.trainerId,
      orElse: () => const GymMembershipModel(gymId: ''),
    )) : (memberships.firstWhere(
      (m) => (mutOn(7185) ? (m.assignedTrainerId != session.trainerId) : (m.assignedTrainerId == session.trainerId)),
      orElse: () => const GymMembershipModel(gymId: ''),
    )));
    final name = match.assignedTrainerName;
    if (name != null && (mutOn(7188) ? (name.trim().isEmpty) : (name.trim().isNotEmpty))) return name;
    return (mutOn(7189) ? (!(isArabic)) : (isArabic)) ? 'مدرب' : 'Trainer';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dateStr = DateFormat((mutOn(7190) ? (!(isArabic)) : (isArabic)) ? 'EEEE، dd MMMM' : 'EEEE, MMM dd',
            (mutOn(7191) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en')
        .format(session.scheduledAt);
    final timeStr =
        DateFormat('HH:mm').format(session.scheduledAt);

    final statusColor = _statusColor(session.status);
    final trainerDisplay = _trainerDisplayName(ref);
    final windowHours = ref
            .watch(gymSessionPolicyProvider)
            .valueOrNull
            ?.cancellationWindowHours ??
        24;
    final canCancel = (mutOn(7192) ? (_canCancel(session.status) ||
        DateTime.now().isBefore(
            session.scheduledAt.subtract(Duration(hours: windowHours)))) : (_canCancel(session.status) &&
        (mutOn(7193) ? (DateTime.now().isAfter(
            session.scheduledAt.subtract(Duration(hours: windowHours)))) : (DateTime.now().isBefore(
            session.scheduledAt.subtract(Duration(hours: windowHours)))))));

    return AppCard(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppConstants.borderRadius),
        onTap: () => context.push(
            AppRoutes.sessionDetail.replaceFirst(':sessionId', session.id)),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      trainerDisplay,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _statusLabel(session.status, isArabic),
                      style: TextStyle(
                          color: statusColor,
                          fontSize: 12,
                          fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              // The time goes under the date when large text leaves no room beside it.
              Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  _IconLine(icon: Icons.calendar_today_outlined, text: dateStr),
                  _IconLine(icon: Icons.access_time, text: timeStr),
                ],
              ),
              if ((mutOn(7194) ? (!(canCancel)) : (canCancel)))
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton.icon(
                      icon: const Icon(Icons.cancel_outlined, size: 18),
                      label: Text(
                        (mutOn(7195) ? (!(isArabic)) : (isArabic)) ? 'إلغاء الحجز' : 'Cancel Booking',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.red,
                      ),
                      onPressed: () => _confirmCancel(context, ref),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  bool _canCancel(String status) {
    final s = (mutOn(7196) ? (status.toUpperCase()) : (status.toLowerCase()));
    return (mutOn(7197) ? (s == 'scheduled' || s == 'confirmed' && s == 'pending') : ((mutOn(7198) ? (s == 'scheduled' && s == 'confirmed') : ((mutOn(7199) ? (s != 'scheduled') : (s == 'scheduled')) || (mutOn(7200) ? (s != 'confirmed') : (s == 'confirmed')))) || (mutOn(7201) ? (s != 'pending') : (s == 'pending'))));
  }

  Future<void> _confirmCancel(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isArabic ? 'إلغاء الحجز' : 'Cancel Session'),
        content: Text(isArabic
            ? 'هل تريد إلغاء هذه الجلسة؟'
            : 'Are you sure you want to cancel this session?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(isArabic ? 'تراجع' : 'Keep'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(isArabic ? 'إلغاء الحجز' : 'Cancel'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      final userId = ref.read(authProvider).valueOrNull?.user?.id;
      if (userId == null) throw Exception('Not signed in');
      final repo = ref.read(schedulingRepositoryProvider);
      await repo.cancelSession(
        SessionCancellation(sessionId: session.id, cancelledBy: userId),
      );
      ref.invalidate(upcomingSessionsListProvider);
      ref.invalidate(upcomingSessionsProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(isArabic ? 'تم إلغاء الحجز' : 'Session cancelled'),
        ));
      }
    } catch (e) {
      ref.invalidate(upcomingSessionsListProvider);
      ref.invalidate(mySessionsAllProvider);
      if (context.mounted) {
        final msg = e.toString().contains('InvalidStatusTransition')
            ? (isArabic
                ? 'تعذر إلغاء الجلسة بسبب تغير حالتها'
                : 'Cannot cancel — session status has changed')
            : (isArabic
                ? 'تعذر إلغاء الجلسة. يرجى المحاولة مرة أخرى.'
                : 'Could not cancel the session. Please try again.');
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg)));
      }
    }
  }

  String _statusLabel(String status, bool isArabic) =>
      sessionStatusLabel(status, isArabic);

  Color _statusColor(String status) => sessionStatusColor(status);
}
