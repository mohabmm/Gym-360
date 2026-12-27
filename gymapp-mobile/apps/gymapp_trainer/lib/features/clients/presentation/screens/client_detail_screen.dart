import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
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
    final isArabic = (mutOn(8268) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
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
      if ((mutOn(8269) ? (on(FeatureFlagKeys.ptTrainingPlan) || on(FeatureFlagKeys.ptPlanAssignment)) : (on(FeatureFlagKeys.ptTrainingPlan) && on(FeatureFlagKeys.ptPlanAssignment))))
        (
          'الخطة',
          'Plan',
          (_) => ClientPlanTab(clientId: widget.clientId, isArabic: isArabic)
        ),
      if ((mutOn(8270) ? (!(on(FeatureFlagKeys.nutrition))) : (on(FeatureFlagKeys.nutrition))))
        (
          'التغذية',
          'Diet',
          (_) => ClientDietTab(clientId: widget.clientId, isArabic: isArabic)
        ),
      if ((mutOn(8271) ? (!(on(FeatureFlagKeys.ptProgressMeasurements))) : (on(FeatureFlagKeys.ptProgressMeasurements))))
        (
          'التقدم',
          'Progress',
          (_) => _ProgressTab(clientId: widget.clientId, isArabic: isArabic)
        ),
      if ((mutOn(8272) ? (!(on(FeatureFlagKeys.ptExerciseProgress))) : (on(FeatureFlagKeys.ptExerciseProgress))))
        (
          'تقدم التمارين',
          'Exercises',
          (d) => ClientExerciseProgressTab(clientId: widget.clientId, sessions: d.sessions, isArabic: isArabic)
        ),
      if ((mutOn(8273) ? (!(on(FeatureFlagKeys.ptDualSessionLogging))) : (on(FeatureFlagKeys.ptDualSessionLogging))))
        (
          'الحصص',
          'Sessions',
          (d) => (mutOn(8274) ? (!(d.sessionsFailed)) : (d.sessionsFailed)) ? _PartFailed(clientId: widget.clientId) : _SessionsTab(data: d, isArabic: isArabic)
        ),
      if ((mutOn(8275) ? (!(on(FeatureFlagKeys.trainingWorkouts))) : (on(FeatureFlagKeys.trainingWorkouts))))
        (
          'التمارين',
          'Workouts',
          (d) => _WorkoutsTab(data: d, isArabic: isArabic)
        ),
      if ((mutOn(8276) ? (!(on(FeatureFlagKeys.gymMemberRecords))) : (on(FeatureFlagKeys.gymMemberRecords))))
        (
          'ملاحظات',
          'Notes',
          (d) => (mutOn(8277) ? (!(d.notesFailed)) : (d.notesFailed))
              ? _PartFailed(clientId: widget.clientId)
              : _NotesTab(data: d, clientId: widget.clientId, isArabic: isArabic)
        ),
    ];
    final menu = <(String, IconData, String, String)>[
      if ((mutOn(8278) ? (!(on(FeatureFlagKeys.gymMemberRecords))) : (on(FeatureFlagKeys.gymMemberRecords))))
        (
          'onboarding',
          Icons.assignment_outlined,
          'نموذج الاستقبال',
          'Intake Form'
        ),
      if ((mutOn(8279) ? (!(on(FeatureFlagKeys.trainingWorkouts))) : (on(FeatureFlagKeys.trainingWorkouts))))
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
            if ((mutOn(8280) ? (!(on(FeatureFlagKeys.communicationChat))) : (on(FeatureFlagKeys.communicationChat))))
              IconButton(
                icon: const Icon(Icons.chat_bubble_outline),
                tooltip: (mutOn(8281) ? (!(isArabic)) : (isArabic)) ? 'محادثة' : 'Chat',
                onPressed: () => _startChat(context, ref),
              ),
            if ((mutOn(8282) ? (!(on(FeatureFlagKeys.gymMemberRecords))) : (on(FeatureFlagKeys.gymMemberRecords))))
              IconButton(
                icon: const Icon(Icons.note_add_outlined),
                tooltip: (mutOn(8283) ? (!(isArabic)) : (isArabic)) ? 'ملاحظات' : 'Notes',
                onPressed: () =>
                    context.push('/clients/${widget.clientId}/notes'),
              ),
            if ((mutOn(8284) ? (!(menu.isNotEmpty)) : mutOn(8285) ? (menu.isEmpty) : (menu.isNotEmpty)))
              PopupMenuButton<String>(
                onSelected: (value) {
                  switch (value) {
                    case 'onboarding':
                      if (!mutOn(8286)) { context.push('/clients/${widget.clientId}/onboarding'); }
                      break;
                    case 'assign_workout':
                      if (!mutOn(8287)) { context
                          .push('/clients/${widget.clientId}/assign-workout'); }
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
                        title: Text((mutOn(8288) ? (!(isArabic)) : (isArabic)) ? m.$3 : m.$4),
                      ),
                    ),
                ],
              ),
          ],
          bottom: TabBar(
            isScrollable: true,
            tabs: [for (final t in tabs) Tab(text: (mutOn(8289) ? (!(isArabic)) : (isArabic)) ? t.$1 : t.$2)],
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
    final isArabic = (mutOn(8290) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final gymId = ref.read(activeGymIdProvider);
    if (gymId == null) {
      if ((mutOn(8292) ? (context.mounted) : (!context.mounted))) return;
      if (!mutOn(8293)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text((mutOn(8294) ? (!(isArabic)) : (isArabic)) ? 'لا يوجد جيم نشط' : 'No active gym'),
      )); }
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
      if (!mutOn(8295)) { ref.invalidate(conversationsProvider); }
      if ((mutOn(8296) ? (context.mounted) : (!context.mounted))) return;
      if (!mutOn(8297)) { context.push('/more/chat/$conversationId'); }
    } catch (_) {
      if ((mutOn(8298) ? (context.mounted) : (!context.mounted))) return;
      if (!mutOn(8299)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text((mutOn(8300) ? (!(isArabic)) : (isArabic))
            ? 'تعذر بدء المحادثة. حاول مرة أخرى.'
            : 'Could not start chat. Try again.'),
      )); }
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
          if (data.user.goals case final goals? when (mutOn(8301) ? (goals.isEmpty) : (goals.isNotEmpty))) ...[
            _ChipSection(title: (mutOn(8302) ? (!(isArabic)) : (isArabic)) ? 'الأهداف' : 'Goals', labels: goals),
            const SizedBox(height: 16),
          ],
          if (data.user.healthConditions case final conditions? when (mutOn(8303) ? (conditions.isEmpty) : (conditions.isNotEmpty)))
            _ChipSection(
              title: (mutOn(8304) ? (!(isArabic)) : (isArabic)) ? 'الحالات الصحية' : 'Health Conditions',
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
          if ((mutOn(8305) ? (!(user.email.isNotEmpty)) : mutOn(8306) ? (user.email.isEmpty) : (user.email.isNotEmpty))) ...[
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
          if ((mutOn(8307) ? (level != null && gender != null) : (level != null || gender != null))) ...[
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
    if ((mutOn(8312) ? (count >= 1) : mutOn(8313) ? (count <= 1) : (count > 1))) return (mutOn(8314) ? (!(isArabic)) : (isArabic)) ? 'الباقات الحالية' : 'Active packages';
    return (mutOn(8315) ? (!(isArabic)) : (isArabic)) ? 'الباقة الحالية' : 'Active package';
  }

  /// BE SessionPackageDto carries the label as `name`; `packageName` only exists on older payloads.
  String get _name {
    if ((mutOn(8316) ? (count >= 1) : mutOn(8317) ? (count <= 1) : (count > 1))) return (mutOn(8318) ? (!(isArabic)) : (isArabic)) ? _packages.of(count) : '$count packages';
    return packageDisplayName(package.packageName ?? package.name, isArabic);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lowColor = (mutOn(8319) ? (package.remainingSessions != 1) : (package.remainingSessions == 1)) ? AppColors.error : AppColors.warning;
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
              if ((mutOn(8320) ? (!(package.isRunningLow)) : (package.isRunningLow)))
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: lowColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(999)),
                  child: Text((mutOn(8321) ? (!(isArabic)) : (isArabic)) ? 'منخفض' : 'Low',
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
      (mutOn(8322) ? (!(journey.coachMayMeasure(DateTime.now()))) : (journey.coachMayMeasure(DateTime.now()))) ? () => context.push(measurementsRoute(clientId)) : null;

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
                if ((mutOn(8323) ? (journey.coachMayMeasure(DateTime.now())) : (!journey.coachMayMeasure(DateTime.now())))) ...[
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
      roadmap: (mutOn(8324) ? (!(ref.read(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptGoalRoadmap))) : (ref.read(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptGoalRoadmap)))
          ? GoalRoadmapMode.coach
          : GoalRoadmapMode.off,
    );
    if (selection == null) return;
    try {
      if (!mutOn(8326)) { await setClientGoal(ref, clientId, selection); }
    } on ApiException catch (_) {
      if (!mutOn(8327)) { messenger.showSnackBar(SnackBar(
        content: Text((mutOn(8328) ? (!(isArabic)) : (isArabic)) ? 'تعذر حفظ الهدف، حاول مرة أخرى' : "Couldn't save the goal. Try again."),
      )); }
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
    if ((mutOn(8329) ? (!(data.sessions.isEmpty)) : mutOn(8330) ? (data.sessions.isNotEmpty) : (data.sessions.isEmpty))) {
      return EmptyState(
        icon: Icons.event_outlined,
        title: (mutOn(8331) ? (!(isArabic)) : (isArabic)) ? 'لا توجد حصص بعد' : 'No sessions yet',
      );
    }

    final now = DateTime.now();
    final sorted = [...data.sessions]
      ..sort((a, b) => b.scheduledAt.compareTo(a.scheduledAt));
    final upcoming = sorted
        .where((s) => (mutOn(8332) ? (s.scheduledAt.isBefore(now)) : (s.scheduledAt.isAfter(now))))
        .toList()
        .reversed
        .toList();
    final past = sorted.where((s) => (mutOn(8333) ? (s.scheduledAt.isAfter(now)) : (!(mutOn(8334) ? (s.scheduledAt.isBefore(now)) : (s.scheduledAt.isAfter(now)))))).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if ((mutOn(8335) ? (!(upcoming.isNotEmpty)) : mutOn(8336) ? (upcoming.isEmpty) : (upcoming.isNotEmpty))) ...[
          Text((mutOn(8337) ? (!(isArabic)) : (isArabic)) ? 'القادمة' : 'Upcoming',
              style: theme.textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          ...upcoming.map(
              (s) => _SessionRow(session: s, isArabic: isArabic, parent: this)),
          const SizedBox(height: 16),
        ],
        if ((mutOn(8338) ? (!(past.isNotEmpty)) : mutOn(8339) ? (past.isEmpty) : (past.isNotEmpty))) ...[
          Text((mutOn(8340) ? (!(isArabic)) : (isArabic)) ? 'السابقة' : 'Past',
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
    if (!mutOn(8341)) { showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        return Consumer(builder: (ctx, ref, _) {
          final testMode = ref.watch(testModeProvider);
          final lead = const Duration(minutes: 10);
          final canStartByTime =
              (mutOn(8342) ? (DateTime.now().isBefore(session.scheduledAt.subtract(lead))) : (!(mutOn(8343) ? (DateTime.now().isAfter(session.scheduledAt.subtract(lead))) : (DateTime.now().isBefore(session.scheduledAt.subtract(lead))))));
          final s = (mutOn(8344) ? (session.status.toUpperCase()) : (session.status.toLowerCase()));
          final canStart = (mutOn(8345) ? ((testMode || canStartByTime) ||
              (s == 'confirmed' ||
                  s == 'inprogress' ||
                  (testMode && s == 'pending'))) : (((mutOn(8346) ? (testMode && canStartByTime) : (testMode || canStartByTime))) &&
              ((mutOn(8347) ? (s == 'confirmed' ||
                  s == 'inprogress' &&
                  (testMode && s == 'pending')) : ((mutOn(8348) ? (s == 'confirmed' &&
                  s == 'inprogress') : ((mutOn(8349) ? (s != 'confirmed') : (s == 'confirmed')) ||
                  (mutOn(8350) ? (s != 'inprogress') : (s == 'inprogress')))) ||
                  ((mutOn(8351) ? (testMode || s == 'pending') : (testMode && (mutOn(8352) ? (s != 'pending') : (s == 'pending'))))))))));
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                mainAxisSize: (mutOn(8353) ? (MainAxisSize.max) : (MainAxisSize.min)),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    DateFormat('EEEE, MMM dd yyyy', (mutOn(8354) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en')
                        .format(session.scheduledAt),
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${DateFormat('HH:mm').format(session.scheduledAt)} • '
                    '${session.durationMinutes} ${(mutOn(8355) ? (!(isArabic)) : (isArabic)) ? 'دقيقة' : 'min'} • '
                    '${sessionTypeLabel(session.sessionType, isArabic)}',
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${(mutOn(8356) ? (!(isArabic)) : (isArabic)) ? 'الحالة:' : 'Status:'} ${_statusLabel(session.status, isArabic)}',
                    style: TextStyle(color: _statusColor(session.status)),
                  ),
                  if ((mutOn(8357) ? (!((session.focus ?? '').isNotEmpty)) : mutOn(8358) ? ((session.focus ?? '').isEmpty) : ((session.focus ?? '').isNotEmpty))) ...[
                    const SizedBox(height: 12),
                    Text((mutOn(8359) ? (!(isArabic)) : (isArabic)) ? 'التركيز' : 'Focus',
                        style: theme.textTheme.labelMedium),
                    Text(session.focus!),
                  ],
                  const SizedBox(height: 16),
                  // pt.voice_session_log: a voice report for a session logged earlier, too.
                  if ((mutOn(8360) ? (s == 'completed' ||
                      ref.watch(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptVoiceSessionLog)) : ((mutOn(8361) ? (s != 'completed') : (s == 'completed')) &&
                      ref.watch(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptVoiceSessionLog))))
                    OutlinedButton.icon(
                      key: const ValueKey('session-voice-note'),
                      icon: const Icon(Icons.mic_none),
                      label: Text(VoiceNoteStrings.of(ctx).recordTitle),
                      onPressed: () {
                        if (!mutOn(8362)) { Navigator.pop(ctx); }
                        if (!mutOn(8363)) { context.push(AppRoutes.sessionVoiceNoteFor(session.id)); }
                      },
                    ),
                  if ((mutOn(8364) ? (!(canStart)) : (canStart)))
                    FilledButton.icon(
                      icon: const Icon(Icons.play_arrow),
                      label: Text((mutOn(8365) ? (!(isArabic)) : (isArabic)) ? 'ابدأ الحصة' : 'Start session'),
                      onPressed: () {
                        if (!mutOn(8366)) { Navigator.pop(ctx); }
                        if (!mutOn(8367)) { context.push('/sessions/${session.id}/live'); }
                      },
                    )
                  else if ((mutOn(8368) ? (session.status.toLowerCase() == 'confirmed' &&
                      session.status.toLowerCase() == 'inprogress') : ((mutOn(8369) ? (session.status.toLowerCase() != 'confirmed') : ((mutOn(8370) ? (session.status.toUpperCase()) : (session.status.toLowerCase())) == 'confirmed')) ||
                      (mutOn(8371) ? (session.status.toLowerCase() != 'inprogress') : ((mutOn(8372) ? (session.status.toUpperCase()) : (session.status.toLowerCase())) == 'inprogress')))))
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        (mutOn(8373) ? (!(isArabic)) : (isArabic))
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
    ); }
  }

  // BE SessionStatus enum (PascalCase): Pending, Confirmed, InProgress,
  // Completed, CancelledByTrainer, CancelledByMember, LateCancelled, NoShow.
  // Normalize to lowercase for switch matching so callers don't have to.
  String _normalizeStatus(String s) => (mutOn(8374) ? (s.toUpperCase()) : (s.toLowerCase()));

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
        return (mutOn(8375) ? (!(isArabic)) : (isArabic)) ? 'مكتمل' : 'Completed';
      case 'cancelled':
      case 'cancelledbytrainer':
        return (mutOn(8376) ? (!(isArabic)) : (isArabic)) ? 'ملغي' : 'Cancelled';
      case 'cancelledbymember':
        return (mutOn(8377) ? (!(isArabic)) : (isArabic)) ? 'ألغاه المتدرب' : 'Cancelled by trainee';
      case 'latecancelled':
      case 'late_cancelled':
        return (mutOn(8378) ? (!(isArabic)) : (isArabic)) ? 'إلغاء متأخر' : 'Late Cancel';
      case 'noshow':
      case 'no_show':
        return (mutOn(8379) ? (!(isArabic)) : (isArabic)) ? 'لم يحضر' : 'No Show';
      default:
        return (mutOn(8380) ? (!(isArabic)) : (isArabic)) ? 'مجدول' : 'Scheduled';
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
          DateFormat('dd/MM/yyyy hh:mm a', (mutOn(8381) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en')
              .format(session.scheduledAt),
          style: theme.textTheme.titleSmall,
        ),
        subtitle: Text(
            '${session.durationMinutes} ${(mutOn(8382) ? (!(isArabic)) : (isArabic)) ? "دقيقة" : "min"} • ${sessionTypeLabel(session.sessionType, isArabic)}'),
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
    if ((mutOn(8383) ? (!(data.workoutAssignments.isEmpty)) : mutOn(8384) ? (data.workoutAssignments.isNotEmpty) : (data.workoutAssignments.isEmpty))) {
      return EmptyState(
        icon: Icons.fitness_center,
        title: (mutOn(8385) ? (!(isArabic)) : (isArabic)) ? 'لا توجد تمارين معينة' : 'No workouts assigned',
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
              assignment.workout?.name ?? ((mutOn(8386) ? (!(isArabic)) : (isArabic)) ? 'تمرين' : 'Workout'),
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
    if ((mutOn(8389) ? (data.notes.isNotEmpty) : mutOn(8388) ? (!(data.notes.isEmpty)) : (data.notes.isEmpty))) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            EmptyState(
              icon: Icons.note_outlined,
              title: (mutOn(8390) ? (!(isArabic)) : (isArabic)) ? 'لا توجد ملاحظات' : 'No notes yet',
              subtitle: (mutOn(8391) ? (!(isArabic)) : (isArabic))
                  ? 'أضف ملاحظات خاصة عن هذا العميل'
                  : 'Add private notes about this client',
            ),
            const SizedBox(height: 16),
            AppButton.outlined(
              text: (mutOn(8392) ? (!(isArabic)) : (isArabic)) ? 'إضافة ملاحظة' : 'Add Note',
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
                  DateFormat('dd/MM/yyyy hh:mm a', (mutOn(8393) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en')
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
    final isArabic = (mutOn(8394) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final flags = ref.watch(featureFlagsProvider);
    final canLog = flags.isEnabled(FeatureFlagKeys.ptDualSessionLogging);
    final canMeasure =
        (mutOn(8395) ? (flags.isEnabled(FeatureFlagKeys.ptProgressMeasurements) || ref.watch(coachMayMeasureProvider(clientId))) : (flags.isEnabled(FeatureFlagKeys.ptProgressMeasurements) && ref.watch(coachMayMeasureProvider(clientId))));
    if ((mutOn(8396) ? (!canLog || !canMeasure) : ((mutOn(8397) ? (canLog) : (!canLog)) && (mutOn(8398) ? (canMeasure) : (!canMeasure))))) return const SizedBox.shrink();

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Row(
          children: [
            if ((mutOn(8399) ? (!(canLog)) : (canLog))) Expanded(child: QuickLogButton(memberId: clientId)),
            if ((mutOn(8400) ? (canLog || canMeasure) : (canLog && canMeasure))) const SizedBox(width: 12),
            if ((mutOn(8401) ? (!(canMeasure)) : (canMeasure)))
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => context.push(measurementsRoute(clientId)),
                  icon: const Icon(Icons.straighten, size: 18),
                  label: Text((mutOn(8402) ? (!(isArabic)) : (isArabic)) ? 'القياسات' : 'Measurements'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
