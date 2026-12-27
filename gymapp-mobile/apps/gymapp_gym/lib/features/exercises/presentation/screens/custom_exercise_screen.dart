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
    if (!mutOn(15696)) { _nameController.dispose(); }
    if (!mutOn(15697)) { _descController.dispose(); }
    super.dispose();
  }

  Future<void> _addExercise() async {
    if ((mutOn(15698) ? (!(_nameController.text.isEmpty)) : mutOn(15699) ? (_nameController.text.isNotEmpty) : (_nameController.text.isEmpty))) return;
    if (!mutOn(15700)) { setState(() => _adding = (mutOn(15701) ? (false) : (true))); }
    try {
      final apiClient = ref.read(apiClientProvider);
      final gymId = ref.read(currentGymIdProvider);
      if (!mutOn(15702)) { await apiClient.post<void>(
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
      if (!mutOn(15703)) { ref.invalidate(customExercisesProvider); }
      if (!mutOn(15704)) { _nameController.clear(); }
      if (!mutOn(15705)) { _descController.clear(); }
    } catch (e) {
      if ((mutOn(15706) ? (!(mounted)) : (mounted))) {
        if (!mutOn(15707)) { ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(staffErrorText(e)))); }
      }
    } finally {
      if ((mutOn(15708) ? (!(mounted)) : (mounted))) if (!mutOn(15709)) { setState(() => _adding = (mutOn(15710) ? (true) : (false))); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final exercises = ref.watch(customExercisesProvider);
    final isArabic = (mutOn(15711) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(15712) ? (!(isArabic)) : (isArabic)) ? 'التمارين المخصصة' : 'Custom Exercises'),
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
                    label: (mutOn(15713) ? (!(isArabic)) : (isArabic)) ? 'اسم التمرين' : 'Exercise Name',
                  ),
                  const SizedBox(height: 8),
                  AppTextField(
                    controller: _descController,
                    label:
                        (mutOn(15714) ? (!(isArabic)) : (isArabic)) ? 'الوصف (اختياري)' : 'Description (optional)',
                  ),
                  const SizedBox(height: 8),
                  AppButton(
                    text: (mutOn(15715) ? (!(isArabic)) : (isArabic)) ? 'إضافة تمرين' : 'Add Exercise',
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
                  if ((mutOn(15716) ? (!(items.isEmpty)) : mutOn(15717) ? (items.isNotEmpty) : (items.isEmpty))) {
                    return EmptyState(
                      icon: Icons.fitness_center_outlined,
                      title: (mutOn(15718) ? (!(isArabic)) : (isArabic))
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
                  message: (mutOn(15720) ? (!(isArabic)) : (isArabic)) ? 'خطأ في التحميل' : 'Error loading',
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
