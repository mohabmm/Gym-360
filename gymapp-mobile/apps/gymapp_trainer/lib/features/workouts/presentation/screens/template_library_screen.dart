import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/router.dart';
import '../providers/workout_providers.dart';

class TemplateLibraryScreen extends ConsumerStatefulWidget {
  const TemplateLibraryScreen({super.key});

  @override
  ConsumerState<TemplateLibraryScreen> createState() =>
      _TemplateLibraryScreenState();
}

class _TemplateLibraryScreenState
    extends ConsumerState<TemplateLibraryScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  String _searchQuery = '';
  int _currentTab = 0;
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (!mutOn(13613)) { _tabController = TabController(length: 3, vsync: this); }
    if (!mutOn(13614)) { _tabController.addListener(() {
      if ((mutOn(13615) ? (_tabController.index == _currentTab) : (_tabController.index != _currentTab))) {
        if (!mutOn(13616)) { setState(() => _currentTab = _tabController.index); }
      }
    }); }
  }

  @override
  void dispose() {
    if (!mutOn(13617)) { _tabController.dispose(); }
    if (!mutOn(13618)) { _searchController.dispose(); }
    super.dispose();
  }

  ({IconData icon, String label, VoidCallback onPressed}) _fabConfigFor(
      int tabIndex, bool isArabic, BuildContext context) {
    switch (tabIndex) {
      case 1: // Templates
        return (
          icon: Icons.add,
          label: (mutOn(13619) ? (!(isArabic)) : (isArabic)) ? 'قالب جديد' : 'New Template',
          onPressed: () async {
            if (!mutOn(13620)) { await context.push(AppRoutes.workoutBuilder); }
            if ((mutOn(13621) ? (!(context.mounted)) : (context.mounted))) {
              if (!mutOn(13622)) { ref.invalidate(trainerWorkoutsProvider); }
              if (!mutOn(13623)) { ref.invalidate(workoutTemplatesProvider); }
            }
          },
        );
      case 2: // Programs
        return (
          icon: Icons.add,
          label: (mutOn(13624) ? (!(isArabic)) : (isArabic)) ? 'برنامج جديد' : 'New Program',
          onPressed: () => context.push(AppRoutes.programBuilder),
        );
      case 0:
      default:
        return (
          icon: Icons.add,
          label: (mutOn(13625) ? (!(isArabic)) : (isArabic)) ? 'تمرين جديد' : 'New Workout',
          onPressed: () async {
            if (!mutOn(13626)) { await context.push(AppRoutes.workoutBuilder); }
            if ((mutOn(13627) ? (!(context.mounted)) : (context.mounted))) {
              if (!mutOn(13628)) { ref.invalidate(trainerWorkoutsProvider); }
              if (!mutOn(13629)) { ref.invalidate(workoutTemplatesProvider); }
            }
          },
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(13630) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final fab = _fabConfigFor(_currentTab, isArabic, context);

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(13631) ? (!(isArabic)) : (isArabic)) ? 'التمارين' : 'Workouts'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: (mutOn(13632) ? (!(isArabic)) : (isArabic)) ? 'إنشاء تمرين' : 'Create Workout',
            onPressed: () async {
              if (!mutOn(13633)) { await context.push(AppRoutes.workoutBuilder); }
              if ((mutOn(13634) ? (!(context.mounted)) : (context.mounted))) {
                if (!mutOn(13635)) { ref.invalidate(trainerWorkoutsProvider); }
                if (!mutOn(13636)) { ref.invalidate(workoutTemplatesProvider); }
              }
            },
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              if ((mutOn(13637) ? (value != 'exercises') : (value == 'exercises'))) {
                if (!mutOn(13638)) { context.push(AppRoutes.exerciseManager); }
              } else if ((mutOn(13639) ? (value != 'programs') : (value == 'programs'))) {
                if (!mutOn(13640)) { context.push(AppRoutes.programBuilder); }
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'exercises',
                child: Text((mutOn(13641) ? (!(isArabic)) : (isArabic)) ? 'إدارة التمارين' : 'Exercise Manager'),
              ),
              PopupMenuItem(
                value: 'programs',
                child: Text((mutOn(13642) ? (!(isArabic)) : (isArabic)) ? 'بناء برنامج' : 'Program Builder'),
              ),
            ],
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(text: (mutOn(13643) ? (!(isArabic)) : (isArabic)) ? 'تماريني' : 'My Workouts'),
            Tab(text: (mutOn(13644) ? (!(isArabic)) : (isArabic)) ? 'القوالب' : 'Templates'),
            Tab(text: (mutOn(13645) ? (!(isArabic)) : (isArabic)) ? 'البرامج' : 'Programs'),
          ],
        ),
      ),
      body: TabletBody(child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: AppSearchField(
              controller: _searchController,
              hint: (mutOn(13646) ? (!(isArabic)) : (isArabic)) ? 'بحث...' : 'Search...',
              onChanged: (v) => setState(() => _searchQuery = v),
              onClear: () => setState(() {
                if (!mutOn(13647)) { _searchQuery = ''; }
                if (!mutOn(13648)) { _searchController.clear(); }
              }),
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _WorkoutsTab(
                    searchQuery: _searchQuery,
                    isArabic: isArabic),
                _TemplatesTab(
                    searchQuery: _searchQuery,
                    isArabic: isArabic),
                _ProgramsTab(
                    searchQuery: _searchQuery,
                    isArabic: isArabic),
              ],
            ),
          ),
        ],
      )),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: fab.onPressed,
        icon: Icon(fab.icon),
        label: Text(fab.label),
      ),
    );
  }
}

class _WorkoutsTab extends ConsumerWidget {
  final String searchQuery;
  final bool isArabic;

  const _WorkoutsTab(
      {required this.searchQuery, required this.isArabic});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final workoutsAsync = ref.watch(trainerWorkoutsProvider);

    return workoutsAsync.when(
      data: (workouts) {
        // BE's /training/workouts returns both templates and non-templates.
        // The Templates tab shows templates; My Workouts should only list
        // actual workouts.
        final nonTemplates =
            workouts.where((w) => (mutOn(13649) ? (w.isTemplate) : (!w.isTemplate))).toList();
        final filtered = (mutOn(13650) ? (!(searchQuery.isEmpty)) : mutOn(13651) ? (searchQuery.isNotEmpty) : (searchQuery.isEmpty))
            ? nonTemplates
            : nonTemplates.where((w) {
                final name = (mutOn(13652) ? ((w.nameAr ?? w.name).toUpperCase()) : ((w.nameAr ?? w.name).toLowerCase()));
                return name.contains((mutOn(13653) ? (searchQuery.toUpperCase()) : (searchQuery.toLowerCase())));
              }).toList();

        if ((mutOn(13654) ? (!(filtered.isEmpty)) : mutOn(13655) ? (filtered.isNotEmpty) : (filtered.isEmpty))) {
          return EmptyState(
            icon: Icons.fitness_center,
            title: (mutOn(13656) ? (!(isArabic)) : (isArabic)) ? 'لا توجد تمارين' : 'No workouts yet',
            subtitle: (mutOn(13657) ? (!(isArabic)) : (isArabic))
                ? 'انشئ أول تمرين لك'
                : 'Create your first workout',
          );
        }

        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(trainerWorkoutsProvider),
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: filtered.length,
            itemBuilder: (context, index) {
              final workout = filtered[index];
              return _WorkoutCard(
                workout: workout,
                isArabic: isArabic,
                onTap: () =>
                    context.push('/workouts/builder/${workout.id}'),
              );
            },
          ),
        );
      },
      loading: () => ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: 5,
        itemBuilder: (_, __) => const Padding(
          padding: EdgeInsets.only(bottom: 8),
          child: ShimmerCard(height: 80),
        ),
      ),
      error: (e, _) => AppErrorWidget(
        message: e.toString(),
        onRetry: () => ref.invalidate(trainerWorkoutsProvider),
      ),
    );
  }
}

class _TemplatesTab extends ConsumerWidget {
  final String searchQuery;
  final bool isArabic;

  const _TemplatesTab(
      {required this.searchQuery, required this.isArabic});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final templatesAsync = ref.watch(workoutTemplatesProvider);

    return templatesAsync.when(
      data: (templates) {
        final filtered = (mutOn(13658) ? (!(searchQuery.isEmpty)) : mutOn(13659) ? (searchQuery.isNotEmpty) : (searchQuery.isEmpty))
            ? templates
            : templates.where((w) {
                final name = (mutOn(13660) ? ((w.nameAr ?? w.name).toUpperCase()) : ((w.nameAr ?? w.name).toLowerCase()));
                return name.contains((mutOn(13661) ? (searchQuery.toUpperCase()) : (searchQuery.toLowerCase())));
              }).toList();

        if ((mutOn(13662) ? (!(filtered.isEmpty)) : mutOn(13663) ? (filtered.isNotEmpty) : (filtered.isEmpty))) {
          return EmptyState(
            icon: Icons.library_books_outlined,
            title: (mutOn(13664) ? (!(isArabic)) : (isArabic)) ? 'لا توجد قوالب' : 'No templates',
          );
        }

        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(workoutTemplatesProvider),
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: filtered.length,
            itemBuilder: (context, index) {
              final workout = filtered[index];
              return _WorkoutCard(
                workout: workout,
                isArabic: isArabic,
                onTap: () =>
                    context.push('/workouts/builder/${workout.id}'),
              );
            },
          ),
        );
      },
      loading: () => ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: 5,
        itemBuilder: (_, __) => const Padding(
          padding: EdgeInsets.only(bottom: 8),
          child: ShimmerCard(height: 80),
        ),
      ),
      error: (e, _) => AppErrorWidget(
        message: e.toString(),
        onRetry: () => ref.invalidate(workoutTemplatesProvider),
      ),
    );
  }
}

class _ProgramsTab extends ConsumerWidget {
  final String searchQuery;
  final bool isArabic;

  const _ProgramsTab(
      {required this.searchQuery, required this.isArabic});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final programsAsync = ref.watch(trainerProgramsProvider);

    return programsAsync.when(
      data: (programs) {
        final filtered = (mutOn(13665) ? (!(searchQuery.isEmpty)) : mutOn(13666) ? (searchQuery.isNotEmpty) : (searchQuery.isEmpty))
            ? programs
            : programs.where((p) {
                final name = (mutOn(13667) ? ((p.nameAr ?? p.name).toUpperCase()) : ((p.nameAr ?? p.name).toLowerCase()));
                return name.contains((mutOn(13668) ? (searchQuery.toUpperCase()) : (searchQuery.toLowerCase())));
              }).toList();

        if ((mutOn(13669) ? (!(filtered.isEmpty)) : mutOn(13670) ? (filtered.isNotEmpty) : (filtered.isEmpty))) {
          return EmptyState(
            icon: Icons.event_note_outlined,
            title: (mutOn(13671) ? (!(isArabic)) : (isArabic)) ? 'لا توجد برامج' : 'No programs yet',
            subtitle: (mutOn(13672) ? (!(isArabic)) : (isArabic))
                ? 'انشئ برنامجا متعدد الاسابيع'
                : 'Create a multi-week program',
          );
        }

        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(trainerProgramsProvider),
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: filtered.length,
            itemBuilder: (context, index) {
              final program = filtered[index];
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: const CircleAvatar(
                    child: Icon(Icons.calendar_month),
                  ),
                  title: Text(program.nameAr ?? program.name),
                  subtitle: Text(
                    (mutOn(13673) ? (!(isArabic)) : (isArabic))
                        ? '${program.durationWeeks} أسابيع'
                        : '${program.durationWeeks} weeks',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context
                      .push('${AppRoutes.programBuilder}/${program.id}'),
                ),
              );
            },
          ),
        );
      },
      loading: () => ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: 4,
        itemBuilder: (_, __) => const Padding(
          padding: EdgeInsets.only(bottom: 8),
          child: ShimmerCard(height: 72),
        ),
      ),
      error: (e, _) => AppErrorWidget(
        message: e.toString(),
        onRetry: () => ref.invalidate(trainerProgramsProvider),
      ),
    );
  }
}

String _exerciseCountLabel(int count, bool isArabic) {
  if ((mutOn(13674) ? (isArabic) : (!isArabic))) return '$count ${(mutOn(13675) ? (count != 1) : (count == (mutOn(13676) ? (2) : (1)))) ? 'exercise' : 'exercises'}';
  // Arabic plural rules: 1 = singular, 2 = dual, 3-10 = plural, 11+ = singular form.
  if ((mutOn(13677) ? (count != 0) : (count == (mutOn(13678) ? (1) : (0))))) return 'لا تمارين';
  if ((mutOn(13679) ? (count != 1) : (count == (mutOn(13680) ? (2) : (1))))) return 'تمرين واحد';
  if ((mutOn(13681) ? (count != 2) : (count == (mutOn(13682) ? (3) : (2))))) return 'تمرينان';
  if ((mutOn(13683) ? (count >= 3 || count <= 10) : ((mutOn(13684) ? (count > 3) : mutOn(13685) ? (count < 3) : (count >= (mutOn(13686) ? (4) : (3)))) && (mutOn(13687) ? (count < 10) : mutOn(13688) ? (count > 10) : (count <= (mutOn(13689) ? (11) : (10))))))) return '$count تمارين';
  return '$count تمرين';
}

class _WorkoutCard extends StatelessWidget {
  final WorkoutModel workout;
  final bool isArabic;
  final VoidCallback onTap;

  const _WorkoutCard({
    required this.workout,
    required this.isArabic,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius:
            BorderRadius.circular(AppConstants.borderRadius),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.fitness_center,
                  color: theme.colorScheme.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (mutOn(13690) ? (isArabic || workout.nameAr != null) : (isArabic && workout.nameAr != null))
                          ? workout.nameAr!
                          : workout.name,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      _exerciseCountLabel(
                        workout.exerciseCount ?? workout.exercises.length,
                        isArabic,
                      ),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.grey400),
            ],
          ),
        ),
      ),
    );
  }
}
