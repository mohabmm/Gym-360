import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';
import '../../../../core/router.dart';
import '../../../../core/session_type_l10n.dart';
import '../../../communication/presentation/providers/communication_providers.dart';
import '../providers/client_providers.dart';
import '../../../sessions/presentation/pt/client_tile.dart';
import '../../../sessions/presentation/pt/finished_packages.dart';
import '../../../sessions/presentation/pt/pt_coach_widgets.dart';
import '../widgets/client_exercise_progress_tab.dart';
import '../widgets/client_profile_labels.dart';
import '../widgets/client_whatsapp_button.dart';
import '../../../plans/presentation/client_plan_tab.dart';
import '../../../nutrition/diet/client_diet_tab.dart';

/// Client detail screen: Overview, then a tab per feature that is on (plan, diet, progress, …).
class ClientDetailScreen extends ConsumerStatefulWidget {
  final String clientId;

  const ClientDetailScreen({super.key, required this.clientId});

  @override
  ConsumerState<ClientDetailScreen> createState() => _ClientDetailScreenState();
}

class _ClientDetailScreenState extends ConsumerState<ClientDetailScreen> {
  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final clientAsync = ref.watch(clientDetailProvider(widget.clientId));
    final flags = ref.watch(featureFlagsProvider);
    bool on(String key) => flags.isEnabled(key);

    // Tabs, actions and menu items exist only for features that are on (no gaps).
    final tabs = <(String, String, Widget Function(ClientDetailData))>[
      (
        'نظرة عامة',
        'Overview',
        (d) => _OverviewTab(data: d, isArabic: isArabic)
      ),
      // pt.plan_assignment off: plans are the coach's library only, members get none.
      if (on(FeatureFlagKeys.ptTrainingPlan) && on(FeatureFlagKeys.ptPlanAssignment))
        (
          'الخطة',
          'Plan',
          (_) => ClientPlanTab(clientId: widget.clientId, isArabic: isArabic)
        ),
      if (on(FeatureFlagKeys.nutrition))
        (
          'التغذية',
          'Diet',
          (_) => ClientDietTab(clientId: widget.clientId, isArabic: isArabic)
        ),
      if (on(FeatureFlagKeys.ptProgressMeasurements))
        (
          'التقدم',
          'Progress',
          (_) => _ProgressTab(clientId: widget.clientId, isArabic: isArabic)
        ),
      if (on(FeatureFlagKeys.ptExerciseProgress))
        (
          'تقدم التمارين',
          'Exercises',
          (d) => ClientExerciseProgressTab(clientId: widget.clientId, sessions: d.sessions, isArabic: isArabic)
        ),
      if (on(FeatureFlagKeys.ptDualSessionLogging))
        (
          'الحصص',
          'Sessions',
          (d) => d.sessionsFailed ? _PartFailed(clientId: widget.clientId) : _SessionsTab(data: d, isArabic: isArabic)
        ),
      if (on(FeatureFlagKeys.trainingWorkouts))
        (
          'التمارين',
          'Workouts',
          (d) => _WorkoutsTab(data: d, isArabic: isArabic)
        ),
      if (on(FeatureFlagKeys.gymMemberRecords))
        (
          'ملاحظات',
          'Notes',
          (d) => d.notesFailed
              ? _PartFailed(clientId: widget.clientId)
              : _NotesTab(data: d, clientId: widget.clientId, isArabic: isArabic)
        ),
    ];
    final menu = <(String, IconData, String, String)>[
      if (on(FeatureFlagKeys.gymMemberRecords))
        (
          'onboarding',
          Icons.assignment_outlined,
          'نموذج الاستقبال',
          'Intake Form'
        ),
      if (on(FeatureFlagKeys.trainingWorkouts))
        (
          'assign_workout',
          Icons.fitness_center,
          'تعيين تمرين',
          'Assign Workout'
        ),
    ];

    return DefaultTabController(
      key: ValueKey(tabs.length),
      length: tabs.length,
      child: Scaffold(
        bottomNavigationBar: TabletBar(child: _PtActionBar(clientId: widget.clientId)),
        appBar: AppBar(
          title: clientAsync.whenOrNull(
            data: (data) => Text(
              '${data.user.firstName} ${data.user.lastName}',
            ),
          ),
          actions: [
            ClientWhatsAppButton(phone: clientAsync.valueOrNull?.user.phone),
            if (on(FeatureFlagKeys.communicationChat))
              IconButton(
                icon: const Icon(Icons.chat_bubble_outline),
                tooltip: isArabic ? 'محادثة' : 'Chat',
                onPressed: () => _startChat(context, ref),
              ),
            if (on(FeatureFlagKeys.gymMemberRecords))
              IconButton(
                icon: const Icon(Icons.note_add_outlined),
                tooltip: isArabic ? 'ملاحظات' : 'Notes',
                onPressed: () =>
                    context.push('/clients/${widget.clientId}/notes'),
              ),
            if (menu.isNotEmpty)
              PopupMenuButton<String>(
                onSelected: (value) {
                  switch (value) {
                    case 'onboarding':
                      context.push('/clients/${widget.clientId}/onboarding');
                      break;
                    case 'assign_workout':
                      context
                          .push('/clients/${widget.clientId}/assign-workout');
                      break;
                  }
                },
                itemBuilder: (context) => [
                  for (final m in menu)
                    PopupMenuItem(
                      value: m.$1,
                      child: ListTile(
                        dense: true,
                        leading: Icon(m.$2),
                        title: Text(isArabic ? m.$3 : m.$4),
                      ),
                    ),
                ],
              ),
          ],
          bottom: TabBar(
            isScrollable: true,
            // From the screen edge: the last tab shows enough of itself to be noticed.
            tabAlignment: TabAlignment.start,
            tabs: [for (final t in tabs) Tab(text: isArabic ? t.$1 : t.$2)],
          ),
        ),
        body: TabletBody(child: clientAsync.when(
          data: (data) => TabBarView(
            children: [for (final t in tabs) t.$3(data)],
          ),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => AppErrorWidget(
            message: loadFailureText(e, isArabic: isArabic),
            onRetry: () =>
                ref.invalidate(clientDetailProvider(widget.clientId)),
          ),
        )),
      ),
    );
  }

  Future<void> _startChat(BuildContext context, WidgetRef ref) async {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final gymId = ref.read(activeGymIdProvider);
    if (gymId == null) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(isArabic ? 'لا يوجد جيم نشط' : 'No active gym'),
      ));
      return;
    }
    try {
      final apiClient = ref.read(apiClientProvider);
      final conversationId = await apiClient.post<String>(
        ApiEndpoints.conversations,
        data: {
          'gymId': gymId,
          'participant2': widget.clientId,
        },
        parser: (data) => data.toString(),
      );
      ref.invalidate(conversationsProvider);
      if (!context.mounted) return;
      context.push('/more/chat/$conversationId');
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(isArabic
            ? 'تعذر بدء المحادثة. حاول مرة أخرى.'
            : 'Could not start chat. Try again.'),
      ));
    }
  }
}

/// A tab whose own list could not be loaded while the rest of the page was: says so instead of
/// "none yet", and loads the client again.
class _PartFailed extends ConsumerWidget {
  final String clientId;

  const _PartFailed({required this.clientId});

  @override
  Widget build(BuildContext context, WidgetRef ref) => AppErrorWidget(
        message: "Couldn't load this. Try again.",
        messageAr: 'ماقدرناش نحمّل البيانات. جرّب تاني.',
        onRetry: () => ref.invalidate(clientDetailProvider(clientId)),
      );
}

class _OverviewTab extends StatelessWidget {
  final ClientDetailData data;
  final bool isArabic;

  const _OverviewTab({required this.data, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Package or trial used up: say so before the coach tries to log a session.
          PackageFinishedNotice(memberId: data.user.id),
          _ClientHeaderCard(user: data.user, isArabic: isArabic),
          const SizedBox(height: 16),
          if (data.activePackage case final package?) ...[
            _ActivePackageCard(package: package, count: data.runningPackages, isArabic: isArabic),
            const SizedBox(height: 16),
          ],
          if (data.user.goals case final goals? when goals.isNotEmpty) ...[
            _ChipSection(title: isArabic ? 'الأهداف' : 'Goals', labels: goals),
            const SizedBox(height: 16),
          ],
          if (data.user.healthConditions case final conditions? when conditions.isNotEmpty)
            _ChipSection(
              title: isArabic ? 'الحالات الصحية' : 'Health Conditions',
              labels: conditions,
              color: AppColors.warning.withValues(alpha: 0.1),
            ),
        ],
      ),
    );
  }
}

/// Who the client is: photo, name, email (always left to right) and level / gender in the
/// coach's language.
class _ClientHeaderCard extends StatelessWidget {
  final UserModel user;
  final bool isArabic;

  const _ClientHeaderCard({required this.user, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = '${user.firstName} ${user.lastName}'.trim();
    final level = user.fitnessLevel;
    final gender = user.gender;
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          AvatarWidget(imageUrl: user.photoUrl, name: name, size: 72),
          const SizedBox(height: 12),
          Text(name, textAlign: TextAlign.center, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
          if (user.email.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              user.email,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall,
            ),
          ],
          if (level != null || gender != null) ...[
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                if (level != null)
                  Chip(label: Text(fitnessLevelLabel(level, isArabic)), avatar: const Icon(Icons.fitness_center, size: 16)),
                if (gender != null)
                  Chip(label: Text(genderLabel(gender, isArabic)), avatar: const Icon(Icons.person, size: 16)),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// The package the client trains on now: its name, sessions left with a bar, and a "low" tag.
class _ActivePackageCard extends StatelessWidget {
  final SessionPackageModel package;

  /// How many running packages [package] adds up; their sessions are shown together.
  final int count;
  final bool isArabic;

  const _ActivePackageCard({required this.package, required this.count, required this.isArabic});

  static const _packages = ArabicNoun(one: 'باقة واحدة', two: 'باقتين', few: 'باقات', many: 'باقة');

  String get _label {
    if (count > 1) return isArabic ? 'الباقات الحالية' : 'Active packages';
    return isArabic ? 'الباقة الحالية' : 'Active package';
  }

  /// BE SessionPackageDto carries the label as `name`; `packageName` only exists on older payloads.
  String get _name {
    if (count > 1) return isArabic ? _packages.of(count) : '$count packages';
    return packageDisplayName(package.packageName ?? package.name, isArabic);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lowColor = package.remainingSessions == 1 ? AppColors.error : AppColors.warning;
    return AppCard(
      key: const ValueKey('active-package-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_label, style: theme.textTheme.labelMedium?.copyWith(color: AppColors.grey500)),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Text(_name, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              ),
              if (package.isRunningLow)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: lowColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(999)),
                  child: Text(isArabic ? 'منخفض' : 'Low',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: lowColor)),
                ),
            ],
          ),
          const SizedBox(height: 10),
          PackageBalanceLine(package: package, isArabic: isArabic),
        ],
      ),
    );
  }
}

/// A titled group of chips (goals, health conditions).
class _ChipSection extends StatelessWidget {
  final String title;
  final List<String> labels;
  final Color? color;

  const _ChipSection({required this.title, required this.labels, this.color});

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final label in labels) Chip(label: Text(label), backgroundColor: color)],
          ),
        ],
      );
}

/// pt.progress_measurements: the client's progress since day one (same view as the member's).
class _ProgressTab extends ConsumerWidget {
  final String clientId;
  final bool isArabic;

  const _ProgressTab({required this.clientId, required this.isArabic});

  /// Opens Record measurements while the coach may still measure (first check-in); else null.
  VoidCallback? _record(BuildContext context, ProgressJourney journey) =>
      journey.coachMayMeasure(DateTime.now()) ? () => context.push(measurementsRoute(clientId)) : null;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final coachId = ref.watch(authProvider).user?.id ?? '';
    return RefreshIndicator(
      onRefresh: () => ref.refresh(clientJourneyProvider(clientId).future),
      child: ref.watch(clientJourneyProvider(clientId)).when(
            data: (journey) => ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // After the first check-in the member logs measurements, not the coach.
                if (!journey.coachMayMeasure(DateTime.now())) ...[
                  Text(ProgressJourneyStrings(isArabic).memberLogsNext,
                      key: const ValueKey('member-logs-next'), style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 12),
                ],
                ProgressJourneyView(
                  journey: journey,
                  isArabic: isArabic,
                  viewer: CoachViewer(coachId: coachId),
                  onEditGoal: () => _editGoal(context, ref, journey),
                  onRecordMeasurements: _record(context, journey),
                ),
              ],
            ),
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => AppErrorWidget(
              message: "Couldn't load this client's progress",
              messageAr: 'تعذر تحميل تقدم العميل',
              onRetry: () => ref.invalidate(clientJourneyProvider(clientId)),
            ),
          ),
    );
  }

  Future<void> _editGoal(BuildContext context, WidgetRef ref, ProgressJourney journey) async {
    final messenger = ScaffoldMessenger.of(context);
    final selection = await showGoalPicker(
      context,
      strings: CoachJourneyStrings(isArabic),
      current: journey.goal,
      roadmap: ref.read(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptGoalRoadmap)
          ? GoalRoadmapMode.coach
          : GoalRoadmapMode.off,
    );
    if (selection == null) return;
    try {
      await setClientGoal(ref, clientId, selection);
    } on ApiException catch (_) {
      messenger.showSnackBar(SnackBar(
        content: Text(isArabic ? 'تعذر حفظ الهدف، حاول مرة أخرى' : "Couldn't save the goal. Try again."),
      ));
    }
  }
}

class _SessionsTab extends StatelessWidget {
  final ClientDetailData data;
  final bool isArabic;

  const _SessionsTab({required this.data, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (data.sessions.isEmpty) {
      return EmptyState(
        icon: Icons.event_outlined,
        title: isArabic ? 'لا توجد حصص بعد' : 'No sessions yet',
      );
    }

    final now = DateTime.now();
    final sorted = [...data.sessions]
      ..sort((a, b) => b.scheduledAt.compareTo(a.scheduledAt));
    final upcoming = sorted
        .where((s) => s.scheduledAt.isAfter(now))
        .toList()
        .reversed
        .toList();
    final past = sorted.where((s) => !s.scheduledAt.isAfter(now)).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (upcoming.isNotEmpty) ...[
          Text(isArabic ? 'القادمة' : 'Upcoming',
              style: theme.textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          ...upcoming.map(
              (s) => _SessionRow(session: s, isArabic: isArabic, parent: this)),
          const SizedBox(height: 16),
        ],
        if (past.isNotEmpty) ...[
          Text(isArabic ? 'السابقة' : 'Past',
              style: theme.textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          ...past.map(
              (s) => _SessionRow(session: s, isArabic: isArabic, parent: this)),
        ],
      ],
    );
  }

  void showDetailSheet(BuildContext context, SessionModel session) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        return Consumer(builder: (ctx, ref, _) {
          final testMode = ref.watch(testModeProvider);
          final lead = const Duration(minutes: 10);
          final canStartByTime =
              !DateTime.now().isBefore(session.scheduledAt.subtract(lead));
          final s = session.status.toLowerCase();
          final canStart = (testMode || canStartByTime) &&
              (s == 'confirmed' ||
                  s == 'inprogress' ||
                  (testMode && s == 'pending'));
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    DateFormat('EEEE, MMM dd yyyy', isArabic ? 'ar' : 'en')
                        .format(session.scheduledAt),
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${DateFormat('h:mm a', isArabic ? 'ar' : 'en').format(session.scheduledAt)} • '
                    '${session.durationMinutes} ${isArabic ? 'دقيقة' : 'min'} • '
                    '${sessionTypeLabel(session.sessionType, isArabic)}',
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${isArabic ? 'الحالة:' : 'Status:'} ${_statusLabel(session.status, isArabic)}',
                    style: TextStyle(color: _statusColor(session.status)),
                  ),
                  if ((session.focus ?? '').isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(isArabic ? 'التركيز' : 'Focus',
                        style: theme.textTheme.labelMedium),
                    Text(session.focus!),
                  ],
                  const SizedBox(height: 16),
                  // pt.voice_session_log: a voice report for a session logged earlier, too.
                  if (s == 'completed' &&
                      ref.watch(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptVoiceSessionLog))
                    OutlinedButton.icon(
                      key: const ValueKey('session-voice-note'),
                      icon: const Icon(Icons.mic_none),
                      label: Text(VoiceNoteStrings.of(ctx).recordTitle),
                      onPressed: () {
                        Navigator.pop(ctx);
                        context.push(AppRoutes.sessionVoiceNoteFor(session.id));
                      },
                    ),
                  if (canStart)
                    FilledButton.icon(
                      icon: const Icon(Icons.play_arrow),
                      label: Text(isArabic ? 'ابدأ الحصة' : 'Start session'),
                      onPressed: () {
                        Navigator.pop(ctx);
                        context.push('/sessions/${session.id}/live');
                      },
                    )
                  else if (session.status.toLowerCase() == 'confirmed' ||
                      session.status.toLowerCase() == 'inprogress')
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        isArabic
                            ? 'لا يمكن بدء الحصة قبل موعدها'
                            : 'Session cannot start before its scheduled time',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                ],
              ),
            ),
          );
        });
      },
    );
  }

  // BE SessionStatus enum (PascalCase): Pending, Confirmed, InProgress,
  // Completed, CancelledByTrainer, CancelledByMember, LateCancelled, NoShow.
  // Normalize to lowercase for switch matching so callers don't have to.
  String _normalizeStatus(String s) => s.toLowerCase();

  Color _statusColor(String status) {
    switch (_normalizeStatus(status)) {
      case 'completed':
        return AppColors.success;
      case 'cancelled':
      case 'cancelledbytrainer':
      case 'cancelledbymember':
      case 'latecancelled':
      case 'late_cancelled':
        return AppColors.error;
      case 'noshow':
      case 'no_show':
        return AppColors.grey500;
      default:
        return AppColors.info;
    }
  }

  IconData _statusIcon(String status) {
    switch (_normalizeStatus(status)) {
      case 'completed':
        return Icons.check_circle;
      case 'cancelled':
      case 'cancelledbytrainer':
      case 'cancelledbymember':
      case 'latecancelled':
      case 'late_cancelled':
        return Icons.cancel;
      case 'noshow':
      case 'no_show':
        return Icons.person_off;
      default:
        return Icons.schedule;
    }
  }

  String _statusLabel(String status, bool isArabic) {
    switch (_normalizeStatus(status)) {
      case 'completed':
        return isArabic ? 'مكتملة' : 'Completed';
      case 'cancelled':
      case 'cancelledbytrainer':
        return isArabic ? 'ملغية' : 'Cancelled';
      case 'cancelledbymember':
        return isArabic ? 'ألغاه المتدرب' : 'Cancelled by trainee';
      case 'latecancelled':
      case 'late_cancelled':
        return isArabic ? 'إلغاء متأخر' : 'Late Cancel';
      case 'noshow':
      case 'no_show':
        return isArabic ? 'لم يحضر' : 'No Show';
      default:
        return isArabic ? 'مجدولة' : 'Scheduled';
    }
  }
}

class _SessionRow extends StatelessWidget {
  final SessionModel session;
  final bool isArabic;
  final _SessionsTab parent;

  const _SessionRow({
    required this.session,
    required this.isArabic,
    required this.parent,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        onTap: () => parent.showDetailSheet(context, session),
        leading: CircleAvatar(
          backgroundColor: parent._statusColor(session.status).withOpacity(0.1),
          child: Icon(
            parent._statusIcon(session.status),
            color: parent._statusColor(session.status),
          ),
        ),
        title: Text(
          DateFormat('dd/MM/yyyy hh:mm a', isArabic ? 'ar' : 'en')
              .format(session.scheduledAt),
          style: theme.textTheme.titleSmall,
        ),
        subtitle: Text(
            '${session.durationMinutes} ${isArabic ? "دقيقة" : "min"} • ${sessionTypeLabel(session.sessionType, isArabic)}'),
        trailing: Text(
          parent._statusLabel(session.status, isArabic),
          style: TextStyle(
            color: parent._statusColor(session.status),
            fontWeight: FontWeight.w600,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}

class _WorkoutsTab extends StatelessWidget {
  final ClientDetailData data;
  final bool isArabic;

  const _WorkoutsTab({required this.data, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (data.workoutAssignments.isEmpty) {
      return EmptyState(
        icon: Icons.fitness_center,
        title: isArabic ? 'لا توجد تمارين معينة' : 'No workouts assigned',
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: data.workoutAssignments.length,
      itemBuilder: (context, index) {
        final assignment = data.workoutAssignments[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: const CircleAvatar(
              child: Icon(Icons.fitness_center),
            ),
            title: Text(
              assignment.workout?.name ?? (isArabic ? 'تمرين' : 'Workout'),
              style: theme.textTheme.titleSmall,
            ),
            subtitle: Text(
              assignment.scheduledDate != null
                  ? DateFormat('dd/MM/yyyy').format(assignment.scheduledDate!)
                  : (assignment.status ?? ''),
            ),
            trailing: const Icon(Icons.chevron_right),
          ),
        );
      },
    );
  }
}

class _NotesTab extends ConsumerWidget {
  final ClientDetailData data;
  final String clientId;
  final bool isArabic;

  const _NotesTab({
    required this.data,
    required this.clientId,
    required this.isArabic,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    if (data.notes.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            EmptyState(
              icon: Icons.note_outlined,
              title: isArabic ? 'لا توجد ملاحظات' : 'No notes yet',
              subtitle: isArabic
                  ? 'أضف ملاحظات خاصة عن هذا العميل'
                  : 'Add private notes about this client',
            ),
            const SizedBox(height: 16),
            AppButton.outlined(
              text: isArabic ? 'إضافة ملاحظة' : 'Add Note',
              onPressed: () => context.push('/clients/$clientId/notes'),
              width: 200,
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: data.notes.length,
      itemBuilder: (context, index) {
        final note = data.notes[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  note.content,
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  DateFormat('dd/MM/yyyy hh:mm a', isArabic ? 'ar' : 'en')
                      .format(DateFormatter.apiUtcToLocal(note.createdAt)),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.grey400,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// PT actions for this client: one-tap session log and measurements.
class _PtActionBar extends ConsumerWidget {
  final String clientId;
  const _PtActionBar({required this.clientId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final flags = ref.watch(featureFlagsProvider);
    final canLog = flags.isEnabled(FeatureFlagKeys.ptDualSessionLogging);
    final canMeasure =
        flags.isEnabled(FeatureFlagKeys.ptProgressMeasurements) && ref.watch(coachMayMeasureProvider(clientId));
    if (!canLog && !canMeasure) return const SizedBox.shrink();

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Row(
          children: [
            if (canLog) Expanded(child: QuickLogButton(memberId: clientId)),
            if (canLog && canMeasure) const SizedBox(width: 12),
            if (canMeasure)
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => context.push(measurementsRoute(clientId)),
                  icon: const Icon(Icons.straighten, size: 18),
                  label: Text(isArabic ? 'القياسات' : 'Measurements'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
