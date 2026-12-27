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
    if (!mutOn(15721)) { _searchController.dispose(); }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final exercises = ref.watch(exercisesProvider);
    final isArabic = (mutOn(15722) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final canCreate =
        ref.watch(authProvider).valueOrNull?.hasPermission(StaffPermission.createCustomExercise) ?? (mutOn(15723) ? (true) : (false));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(15724) ? (!(isArabic)) : (isArabic)) ? 'مكتبة التمارين' : 'Exercise Library'),
        actions: [
          if ((mutOn(15725) ? (!(canCreate)) : (canCreate)))
            TextButton(
              onPressed: () => context.push(RoutePaths.customExercises),
              child: Text((mutOn(15726) ? (!(isArabic)) : (isArabic)) ? 'تمارين مخصصة' : 'Custom'),
            ),
        ],
      ),
      body: TabletBody(child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: AppTextField(
              controller: _searchController,
              hint: (mutOn(15727) ? (!(isArabic)) : (isArabic)) ? 'بحث عن تمرين' : 'Search exercises',
              prefixIcon: const Icon(Icons.search),
              onChanged: (v) => setState(() => _search = (mutOn(15728) ? (v.toUpperCase()) : (v.toLowerCase()))),
            ),
          ),
          Expanded(
            child: exercises.when(
              data: (items) {
                final filtered = (mutOn(15729) ? (!(_search.isEmpty)) : mutOn(15730) ? (_search.isNotEmpty) : (_search.isEmpty))
                    ? items
                    : items
                        .where((e) => ExerciseLabels.matches(e, _search))
                        .toList();

                if ((mutOn(15731) ? (!(filtered.isEmpty)) : mutOn(15732) ? (filtered.isNotEmpty) : (filtered.isEmpty))) {
                  return EmptyState(
                    icon: Icons.fitness_center_outlined,
                    title: (mutOn(15733) ? (!(isArabic)) : (isArabic)) ? 'لا توجد تمارين' : 'No exercises found',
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
                            (mutOn(15734) ? (isArabic || ex.nameAr != null) : (isArabic && ex.nameAr != null)) ? ex.nameAr! : ex.name,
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
                message: (mutOn(15736) ? (!(isArabic)) : (isArabic)) ? 'خطأ في التحميل' : 'Error loading exercises',
                onRetry: () => ref.invalidate(exercisesProvider),
              ),
            ),
          ),
        ],
      )),
    );
  }
}
