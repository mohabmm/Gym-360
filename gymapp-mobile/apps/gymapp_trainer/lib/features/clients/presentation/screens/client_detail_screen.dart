import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';
import '../../../../core/router.dart';
import '../../../../core/session_status.dart';
import '../../../../core/session_type_l10n.dart';
import '../../../communication/presentation/providers/communication_providers.dart';
import '../providers/client_providers.dart';
import '../../../sessions/presentation/pt/client_tile.dart';
import '../../../sessions/presentation/pt/finished_packages.dart';
import '../../../sessions/presentation/pt/pt_coach_widgets.dart';
import '../widgets/client_exercise_progress_tab.dart';
import '../widgets/client_intake_card.dart';
import '../widgets/client_profile_labels.dart';
import '../widgets/client_whatsapp_button.dart';
import '../widgets/client_workouts_tab.dart';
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
  TabBar _tabBar(List<String> names) => TabBar(
        isScrollable: true,
        // From the screen edge: the last tab shows enough of itself to be noticed.
        tabAlignment: TabAlignment.start,
        tabs: [for (final name in names) Tab(text: name)],
      );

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
          (d) => d.workoutsFailed
              ? _PartFailed(clientId: widget.clientId)
              : ClientWorkoutsTab(assignments: d.workoutAssignments, isArabic: isArabic)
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
          bottom: _tabBar([for (final t in tabs) isArabic ? t.$1 : t.$2]),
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

/// In place of the package card: with nothing there, the client would look like one with no package.
class _PackageFailed extends ConsumerWidget {
  final String clientId;

  const _PackageFailed({required this.clientId});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: AppErrorWidget(
          compact: true,
          message: "Couldn't load the package. Try again.",
          messageAr: 'ماقدرناش نحمّل الباقة. جرّب تاني.',
          onRetry: () => ref.invalidate(clientDetailProvider(clientId)),
        ),
      );
}

/// In place of the intake form: with nothing there, the coach would think the client has no injuries.
class _IntakeFailed extends ConsumerWidget {
  final String clientId;

  const _IntakeFailed({required this.clientId});

  @override
  Widget build(BuildContext context, WidgetRef ref) => AppErrorWidget(
        compact: true,
        message: "Couldn't load the client's injuries and health notes. Try again.",
        messageAr: 'ماقدرناش نحمّل إصابات العميل وحالته الصحية. جرّب تاني.',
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
          _ClientHeaderCard(user: data.user, fitnessLevel: data.intake?.fitnessLevel, isArabic: isArabic),
          const SizedBox(height: 16),
          if (data.activePackage case final package?) ...[
            _ActivePackageCard(package: package, count: data.runningPackages, isArabic: isArabic),
            const SizedBox(height: 16),
          ],
          if (data.packageFailed) _PackageFailed(clientId: data.user.id),
          if (data.intake case final intake?) ClientIntakeCard(form: intake, isArabic: isArabic),
          if (data.intakeFailed) _IntakeFailed(clientId: data.user.id),
        ],
      ),
    );
  }
}

/// Who the client is: photo, name, email (always left to right) and level in the coach's language.
class _ClientHeaderCard extends StatelessWidget {
  final UserModel user;
  final String? fitnessLevel;
  final bool isArabic;

  const _ClientHeaderCard({required this.user, required this.fitnessLevel, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = '${user.firstName} ${user.lastName}'.trim();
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
          if (fitnessLevel case final level?) ...[
            const SizedBox(height: 12),
            Chip(label: Text(fitnessLevelLabel(level, isArabic)), avatar: const Icon(Icons.fitness_center, size: 16)),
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
                  child: Text(isArabic ? 'قرّبت تخلص' : 'Running low',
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

  /// Between two packages the coach still reads the client's progress, but changes nothing.
  String _goalNotSaved(ApiException e) => e.statusCode == 403
      ? (isArabic ? 'هذا العميل ليس لديه باقة معك' : 'This client has no package with you')
      : (isArabic ? 'تعذر حفظ الهدف، حاول مرة أخرى' : "Couldn't save the goal. Try again.");

  Future<void> _editGoal(BuildContext context, WidgetRef ref, ProgressJourney journey) async {
    final messenger = ScaffoldMessenger.of(context);
    final selection = await showGoalPicker(
      context,
      strings: CoachJourneyStrings(isArabic),
      current: journey.goal,
      roadmap: ref.read(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptGoalRoadmap)
          ? GoalRoadmapMode.coach
          : GoalRoadmapMode.off,
      currentWeight: journey.currentWeight,
    );
    if (selection == null) return;
    try {
      await setClientGoal(ref, clientId, selection);
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(_goalNotSaved(e))));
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

  bool _isReady(String status) => status == 'confirmed' || status == 'inprogress';

  /// From ten minutes before its time; while the gym is testing, at any time and before it is confirmed too.
  bool _canStart(String status, DateTime scheduledAt, {required bool testMode}) => testMode
      ? _isReady(status) || status == 'pending'
      : _isReady(status) && !DateTime.now().isBefore(scheduledAt.subtract(const Duration(minutes: 10)));

  void showDetailSheet(BuildContext context, SessionModel session) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        return Consumer(builder: (ctx, ref, _) {
          final testMode = ref.watch(testModeProvider);
          final s = shownStatusOf(session);
          final canStart = _canStart(s, session.scheduledAt, testMode: testMode);
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    DateFormat(isArabic ? 'EEEE، d MMMM yyyy' : 'EEEE, MMM dd yyyy', isArabic ? 'ar' : 'en')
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
                    '${isArabic ? 'الحالة:' : 'Status:'} ${_statusLabel(s, isArabic)}',
                    style: TextStyle(color: _statusColor(s)),
                  ),
                  if ((session.focus ?? '').isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(isArabic ? 'التركيز' : 'Focus',
                        style: theme.textTheme.labelMedium),
                    Text(session.focus!),
                  ],
                  const SizedBox(height: 8),
                  SessionAnswerView(exertion: session.memberExertion, note: session.memberNote),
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
                  else if (_isReady(s))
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

  // The spelling differs by server version ("LateCancelled", "late_cancelled"): both read the same.
  _StatusLook _look(String status) => _statusLooks[status.toLowerCase().replaceAll('_', '')] ?? _planned;

  Color _statusColor(String status) => _look(status).color;

  IconData _statusIcon(String status) => _look(status).icon;

  String _statusLabel(String status, bool isArabic) => isArabic ? _look(status).ar : _look(status).en;
}

typedef _StatusLook = ({Color color, IconData icon, String ar, String en});

const _StatusLook _planned = (color: AppColors.info, icon: Icons.schedule, ar: 'مجدولة', en: 'Scheduled');
const _StatusLook _cancelled = (color: AppColors.error, icon: Icons.cancel, ar: 'ملغية', en: 'Cancelled');

/// How a session's state reads to the coach, by its name in small letters. Any other state is still planned.
const Map<String, _StatusLook> _statusLooks = {
  'completed': (color: AppColors.success, icon: Icons.check_circle, ar: 'مكتملة', en: 'Completed'),
  kSessionUnderReview: (color: AppColors.warning, icon: Icons.help_outline, ar: 'قيد المراجعة', en: 'Under review'),
  kSessionTakenBack: (color: AppColors.error, icon: Icons.cancel, ar: 'لم تُحتسب', en: 'Taken back'),
  'pending': (color: AppColors.info, icon: Icons.schedule, ar: 'في انتظار الرد', en: 'Waiting for an answer'),
  'inprogress': (color: AppColors.info, icon: Icons.schedule, ar: 'جارية', en: 'In progress'),
  'cancelled': _cancelled,
  'cancelledbytrainer': _cancelled,
  'cancelledbymember': (color: AppColors.error, icon: Icons.cancel, ar: 'ألغاها المتدرب', en: 'Cancelled by trainee'),
  'latecancelled': (color: AppColors.error, icon: Icons.cancel, ar: 'إلغاء متأخر', en: 'Late Cancel'),
  'noshow': (color: AppColors.grey500, icon: Icons.person_off, ar: 'لم يحضر', en: 'No Show'),
};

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
    final status = shownStatusOf(session);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        onTap: () => parent.showDetailSheet(context, session),
        leading: CircleAvatar(
          backgroundColor: parent._statusColor(status).withOpacity(0.1),
          child: Icon(
            parent._statusIcon(status),
            color: parent._statusColor(status),
          ),
        ),
        title: Text(
          DateFormat('dd/MM/yyyy hh:mm a', isArabic ? 'ar' : 'en')
              .format(session.scheduledAt),
          style: theme.textTheme.titleSmall,
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${session.durationMinutes} ${isArabic ? "دقيقة" : "min"} • ${sessionTypeLabel(session.sessionType, isArabic)}'),
            SessionAnswerView(exertion: session.memberExertion, note: session.memberNote),
          ],
        ),
        trailing: Text(
          parent._statusLabel(status, isArabic),
          style: TextStyle(
            color: parent._statusColor(status),
            fontWeight: FontWeight.w600,
            fontSize: 12,
          ),
        ),
      ),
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
