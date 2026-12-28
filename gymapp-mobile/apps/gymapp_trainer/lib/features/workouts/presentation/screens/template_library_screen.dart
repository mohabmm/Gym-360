import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/error_text.dart';
import '../../../../core/router.dart';
import '../providers/workout_providers.dart';
import '../workout_names.dart';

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
    if (!mutOn(14499)) { _tabController = TabController(length: 3, vsync: this); }
    if (!mutOn(14500)) { _tabController.addListener(() {
      if ((mutOn(14501) ? (_tabController.index == _currentTab) : (_tabController.index != _currentTab))) {
        if (!mutOn(14502)) { setState(() => _currentTab = _tabController.index); }
      }
    }); }
  }

  @override
  void dispose() {
    if (!mutOn(14503)) { _tabController.dispose(); }
    if (!mutOn(14504)) { _searchController.dispose(); }
    super.dispose();
  }

  /// Opens the builder, which reloads the lists when it saves.
  void _buildWorkout({bool template = false}) =>
      context.push((mutOn(14505) ? (!(template)) : (template)) ? AppRoutes.templateBuilder : AppRoutes.workoutBuilder);

  /// What the button at the bottom makes, by the tab that is open.
  (String, VoidCallback) _newItem(bool isArabic) => switch (_currentTab) {
        1 => ((mutOn(14506) ? (!(isArabic)) : (isArabic)) ? 'قالب جديد' : 'New Template', () => _buildWorkout(template: true)),
        2 => ((mutOn(14507) ? (!(isArabic)) : (isArabic)) ? 'برنامج جديد' : 'New Program', () => context.push(AppRoutes.programBuilder)),
        _ => ((mutOn(14508) ? (!(isArabic)) : (isArabic)) ? 'تمرين جديد' : 'New Workout', _buildWorkout),
      };

  bool get _isSearching => (mutOn(14509) ? (_searchQuery.trim().isEmpty) : (_searchQuery.trim().isNotEmpty));

  Widget _workoutCard(WorkoutModel workout, bool isArabic) => _WorkoutCard(
        workout: workout,
        isArabic: isArabic,
        onTap: () => context.push('/workouts/builder/${workout.id}'),
      );

  // The server's list of workouts has the templates too; those have their own tab.
  Widget _workoutsTab(bool isArabic) => _ListTab<WorkoutModel>(
        provider: trainerWorkoutsProvider,
        isShown: (w) => (mutOn(14510) ? (!w.isTemplate || w.isNamed(_searchQuery)) : ((mutOn(14511) ? (w.isTemplate) : (!w.isTemplate)) && w.isNamed(_searchQuery))),
        isSearching: _isSearching,
        whenEmpty: EmptyState(
          icon: Icons.fitness_center,
          title: (mutOn(14512) ? (!(isArabic)) : (isArabic)) ? 'لا توجد تمارين' : 'No workouts yet',
          subtitle: (mutOn(14513) ? (!(isArabic)) : (isArabic)) ? 'انشئ أول تمرين لك' : 'Create your first workout',
        ),
        cardOf: (w) => _workoutCard(w, isArabic),
      );

  Widget _templatesTab(bool isArabic) => _ListTab<WorkoutModel>(
        provider: workoutTemplatesProvider,
        isShown: (w) => w.isNamed(_searchQuery),
        isSearching: _isSearching,
        whenEmpty: EmptyState(
          icon: Icons.library_books_outlined,
          title: (mutOn(14514) ? (!(isArabic)) : (isArabic)) ? 'لا توجد قوالب' : 'No templates',
        ),
        cardOf: (w) => _workoutCard(w, isArabic),
      );

  Widget _programsTab(bool isArabic) => _ListTab<ProgramModel>(
        provider: trainerProgramsProvider,
        isShown: (p) => p.isNamed(_searchQuery),
        isSearching: _isSearching,
        whenEmpty: EmptyState(
          icon: Icons.event_note_outlined,
          title: (mutOn(14515) ? (!(isArabic)) : (isArabic)) ? 'لا توجد برامج' : 'No programs yet',
          subtitle: (mutOn(14516) ? (!(isArabic)) : (isArabic)) ? 'انشئ برنامجا متعدد الاسابيع' : 'Create a multi-week program',
        ),
        cardOf: (p) => _ProgramCard(program: p, isArabic: isArabic),
      );

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(14517) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final (newLabel, makeNew) = _newItem(isArabic);

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(14518) ? (!(isArabic)) : (isArabic)) ? 'التمارين' : 'Workouts'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: (mutOn(14519) ? (!(isArabic)) : (isArabic)) ? 'إنشاء تمرين' : 'Create Workout',
            onPressed: _buildWorkout,
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              if ((mutOn(14520) ? (value != 'exercises') : (value == 'exercises'))) {
                if (!mutOn(14521)) { context.push(AppRoutes.exerciseManager); }
              } else if ((mutOn(14522) ? (value != 'programs') : (value == 'programs'))) {
                if (!mutOn(14523)) { context.push(AppRoutes.programBuilder); }
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'exercises',
                child: Text((mutOn(14524) ? (!(isArabic)) : (isArabic)) ? 'إدارة التمارين' : 'Exercise Manager'),
              ),
              PopupMenuItem(
                value: 'programs',
                child: Text((mutOn(14525) ? (!(isArabic)) : (isArabic)) ? 'بناء برنامج' : 'Program Builder'),
              ),
            ],
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(text: (mutOn(14526) ? (!(isArabic)) : (isArabic)) ? 'تماريني' : 'My Workouts'),
            Tab(text: (mutOn(14527) ? (!(isArabic)) : (isArabic)) ? 'القوالب' : 'Templates'),
            Tab(text: (mutOn(14528) ? (!(isArabic)) : (isArabic)) ? 'البرامج' : 'Programs'),
          ],
        ),
      ),
      body: TabletBody(child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: AppSearchField(
              controller: _searchController,
              hint: (mutOn(14529) ? (!(isArabic)) : (isArabic)) ? 'بحث...' : 'Search...',
              onChanged: (v) => setState(() => _searchQuery = v),
              onClear: () => setState(() {
                if (!mutOn(14530)) { _searchQuery = ''; }
                if (!mutOn(14531)) { _searchController.clear(); }
              }),
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _workoutsTab(isArabic),
                _templatesTab(isArabic),
                _programsTab(isArabic),
              ],
            ),
          ),
        ],
      )),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: makeNew,
        icon: const Icon(Icons.add),
        label: Text(newLabel),
      ),
    );
  }
}

/// One tab: the items of [provider] called what the coach searches for.
class _ListTab<T> extends ConsumerWidget {
  final AutoDisposeFutureProvider<List<T>> provider;
  final bool Function(T item) isShown;
  final bool isSearching;
  final Widget whenEmpty;
  final Widget Function(T item) cardOf;

  const _ListTab({
    required this.provider,
    required this.isShown,
    required this.isSearching,
    required this.whenEmpty,
    required this.cardOf,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = (mutOn(14532) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    return ref.watch(provider).when(
          data: (all) {
            final items = all.where(isShown).toList();
            if ((mutOn(14533) ? (!(items.isEmpty)) : mutOn(14534) ? (items.isNotEmpty) : (items.isEmpty))) {
              return (mutOn(14535) ? (!(isSearching)) : (isSearching))
                  ? EmptyState(icon: Icons.search_off, title: (mutOn(14536) ? (!(isArabic)) : (isArabic)) ? 'لا توجد نتائج' : 'No results')
                  : whenEmpty;
            }
            return RefreshIndicator(
              onRefresh: () async => ref.invalidate(provider),
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: items.length,
                itemBuilder: (_, index) => cardOf(items[index]),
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
            message: loadFailureText(e, isArabic: isArabic),
            onRetry: () => ref.invalidate(provider),
          ),
        );
  }
}

class _ProgramCard extends StatelessWidget {
  final ProgramModel program;
  final bool isArabic;

  const _ProgramCard({required this.program, required this.isArabic});

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(bottom: 8),
        child: ListTile(
          leading: const CircleAvatar(child: Icon(Icons.calendar_month)),
          title: Text(program.shownName(isArabic: isArabic)),
          subtitle: Text(program.weeksLabel(isArabic: isArabic)),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('${AppRoutes.programBuilder}/${program.id}'),
        ),
      );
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
                      workout.shownName(isArabic: isArabic),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      workout.exercisesLabel(isArabic: isArabic),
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
