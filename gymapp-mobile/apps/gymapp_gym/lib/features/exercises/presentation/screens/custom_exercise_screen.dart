import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';
import '../providers/exercises_provider.dart';
import '../../../../core/error_text.dart';

class CustomExerciseScreen extends ConsumerStatefulWidget {
  const CustomExerciseScreen({super.key});

  @override
  ConsumerState<CustomExerciseScreen> createState() =>
      _CustomExerciseScreenState();
}

class _CustomExerciseScreenState extends ConsumerState<CustomExerciseScreen> {
  final _nameController = TextEditingController();
  final _descController = TextEditingController();
  bool _adding = false;

  @override
  void dispose() {
    if (!mutOn(15615)) { _nameController.dispose(); }
    if (!mutOn(15616)) { _descController.dispose(); }
    super.dispose();
  }

  Future<void> _addExercise() async {
    if ((mutOn(15617) ? (!(_nameController.text.isEmpty)) : mutOn(15618) ? (_nameController.text.isNotEmpty) : (_nameController.text.isEmpty))) return;
    if (!mutOn(15619)) { setState(() => _adding = (mutOn(15620) ? (false) : (true))); }
    try {
      final apiClient = ref.read(apiClientProvider);
      final gymId = ref.read(currentGymIdProvider);
      if (!mutOn(15621)) { await apiClient.post<void>(
        ApiEndpoints.exercises,
        data: {
          'name': _nameController.text.trim(),
          'description': _descController.text.trim(),
          'muscleGroups': ['FullBody'],
          'equipment': 'None',
          'category': 'Strength',
          'scope': 'GymSpecific',
          'gymId': gymId,
        },
        parser: (_) {},
      ); }
      if (!mutOn(15622)) { ref.invalidate(customExercisesProvider); }
      if (!mutOn(15623)) { _nameController.clear(); }
      if (!mutOn(15624)) { _descController.clear(); }
    } catch (e) {
      if ((mutOn(15625) ? (!(mounted)) : (mounted))) {
        if (!mutOn(15626)) { ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(staffErrorText(e)))); }
      }
    } finally {
      if ((mutOn(15627) ? (!(mounted)) : (mounted))) if (!mutOn(15628)) { setState(() => _adding = (mutOn(15629) ? (true) : (false))); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final exercises = ref.watch(customExercisesProvider);
    final isArabic = (mutOn(15630) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(15631) ? (!(isArabic)) : (isArabic)) ? 'التمارين المخصصة' : 'Custom Exercises'),
      ),
      // Business-only (PRODUCT_SPEC §4.1). Lower plans get the upgrade prompt
      // instead of a form the backend will reject.
      body: TabletBody(child: FeatureGate(
        featureCode: FeatureCodes.customExerciseLibrary,
        child: Column(
          children: [
            // Add form
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  AppTextField(
                    controller: _nameController,
                    label: (mutOn(15632) ? (!(isArabic)) : (isArabic)) ? 'اسم التمرين' : 'Exercise Name',
                  ),
                  const SizedBox(height: 8),
                  AppTextField(
                    controller: _descController,
                    label:
                        (mutOn(15633) ? (!(isArabic)) : (isArabic)) ? 'الوصف (اختياري)' : 'Description (optional)',
                  ),
                  const SizedBox(height: 8),
                  AppButton(
                    text: (mutOn(15634) ? (!(isArabic)) : (isArabic)) ? 'إضافة تمرين' : 'Add Exercise',
                    isLoading: _adding,
                    onPressed: _addExercise,
                  ),
                ],
              ),
            ),
            const Divider(),
            Expanded(
              child: exercises.when(
                data: (items) {
                  if ((mutOn(15635) ? (!(items.isEmpty)) : mutOn(15636) ? (items.isNotEmpty) : (items.isEmpty))) {
                    return EmptyState(
                      icon: Icons.fitness_center_outlined,
                      title: (mutOn(15637) ? (!(isArabic)) : (isArabic))
                          ? 'لا توجد تمارين مخصصة'
                          : 'No custom exercises',
                    );
                  }
                  return ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final ex = items[index];
                      return AppCard(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(ex.name),
                          subtitle: ex.description != null
                              ? Text(ex.description!)
                              : null,
                        ),
                      );
                    },
                  );
                },
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => AppErrorWidget(
                  message: (mutOn(15639) ? (!(isArabic)) : (isArabic)) ? 'خطأ في التحميل' : 'Error loading',
                  onRetry: () => ref.invalidate(customExercisesProvider),
                ),
              ),
            ),
          ],
        ),
      )),
    );
  }
}
