import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/permissions.dart';
import '../../../../core/providers.dart';
import '../../../../core/router.dart';
import '../providers/exercises_provider.dart';

class ExerciseLibraryScreen extends ConsumerStatefulWidget {
  const ExerciseLibraryScreen({super.key});

  @override
  ConsumerState<ExerciseLibraryScreen> createState() =>
      _ExerciseLibraryScreenState();
}

class _ExerciseLibraryScreenState extends ConsumerState<ExerciseLibraryScreen> {
  final _searchController = TextEditingController();
  String _search = '';

  @override
  void dispose() {
    if (!mutOn(16411)) { _searchController.dispose(); }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final exercises = ref.watch(exercisesProvider);
    final isArabic = (mutOn(16412) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final canCreate =
        ref.watch(authProvider).valueOrNull?.hasPermission(StaffPermission.createCustomExercise) ?? (mutOn(16413) ? (true) : (false));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(16414) ? (!(isArabic)) : (isArabic)) ? 'مكتبة التمارين' : 'Exercise Library'),
        actions: [
          if ((mutOn(16415) ? (!(canCreate)) : (canCreate)))
            TextButton(
              onPressed: () => context.push(RoutePaths.customExercises),
              child: Text((mutOn(16416) ? (!(isArabic)) : (isArabic)) ? 'تمارين مخصصة' : 'Custom'),
            ),
        ],
      ),
      body: TabletBody(child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: AppTextField(
              controller: _searchController,
              hint: (mutOn(16417) ? (!(isArabic)) : (isArabic)) ? 'بحث عن تمرين' : 'Search exercises',
              prefixIcon: const Icon(Icons.search),
              onChanged: (v) => setState(() => _search = (mutOn(16418) ? (v.toUpperCase()) : (v.toLowerCase()))),
            ),
          ),
          Expanded(
            child: exercises.when(
              data: (items) {
                final filtered = (mutOn(16419) ? (!(_search.isEmpty)) : mutOn(16420) ? (_search.isNotEmpty) : (_search.isEmpty))
                    ? items
                    : items
                        .where((e) => ExerciseLabels.matches(e, _search))
                        .toList();

                if ((mutOn(16421) ? (!(filtered.isEmpty)) : mutOn(16422) ? (filtered.isNotEmpty) : (filtered.isEmpty))) {
                  return EmptyState(
                    icon: Icons.fitness_center_outlined,
                    title: (mutOn(16423) ? (!(isArabic)) : (isArabic)) ? 'لا توجد تمارين' : 'No exercises found',
                  );
                }

                return RefreshIndicator(
                  onRefresh: () => ref.refresh(exercisesProvider.future),
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final ex = filtered[index];
                      return AppCard(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Theme.of(context)
                                  .colorScheme
                                  .primary
                                  .withOpacity(0.1),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.fitness_center,
                              color: Theme.of(context).colorScheme.primary,
                              size: 20,
                            ),
                          ),
                          title: Text(
                            (mutOn(16424) ? (isArabic || ex.nameAr != null) : (isArabic && ex.nameAr != null)) ? ex.nameAr! : ex.name,
                            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                          subtitle: Text(ExerciseLabels.muscleGroups(
                            ex.muscleGroups,
                            language: AppLanguage.of(context),
                          )),
                          trailing: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade200,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              ExerciseLabels.category(ex.category,
                                  language: AppLanguage.of(context)),
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => AppErrorWidget(
                message: (mutOn(16426) ? (!(isArabic)) : (isArabic)) ? 'خطأ في التحميل' : 'Error loading exercises',
                onRetry: () => ref.invalidate(exercisesProvider),
              ),
            ),
          ),
        ],
      )),
    );
  }
}
