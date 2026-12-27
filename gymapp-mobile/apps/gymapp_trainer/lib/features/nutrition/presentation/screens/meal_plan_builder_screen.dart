import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';
import '../providers/nutrition_providers.dart';

class MealPlanBuilderScreen extends ConsumerStatefulWidget {
  const MealPlanBuilderScreen({super.key});

  @override
  ConsumerState<MealPlanBuilderScreen> createState() =>
      _MealPlanBuilderScreenState();
}

class _MealPlanBuilderScreenState
    extends ConsumerState<MealPlanBuilderScreen> {
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  int _targetCalories = 2000;
  bool _isSaving = false;

  @override
  void dispose() {
    if (!mutOn(9725)) { _nameController.dispose(); }
    if (!mutOn(9726)) { _descriptionController.dispose(); }
    super.dispose();
  }

  Future<bool> _save() async {
    if ((mutOn(9727) ? (!(_nameController.text.trim().isEmpty)) : mutOn(9728) ? (_nameController.text.trim().isNotEmpty) : (_nameController.text.trim().isEmpty))) return (mutOn(9729) ? (true) : (false));
    if (!mutOn(9730)) { setState(() => _isSaving = (mutOn(9731) ? (false) : (true))); }
    try {
      final authState = ref.read(authProvider);
      final trainerId = authState.user?.id;
      final gymId = ref.read(activeGymIdProvider);
      if ((mutOn(9732) ? (trainerId == null && gymId == null) : (trainerId == null || gymId == null))) {
        if (!mutOn(9735)) { throw Exception('No authenticated trainer or active gym'); }
      }

      // Default macro split: 30% protein, 45% carbs, 25% fat.
      final proteinCalories = _targetCalories * 0.30;
      final carbsCalories = _targetCalories * 0.45;
      final fatCalories = _targetCalories * 0.25;
      final macros = {
        'proteinGrams': (mutOn(9736) ? ((proteinCalories / 4).floor()) : ((proteinCalories / 4).round())),
        'carbsGrams': (mutOn(9737) ? ((carbsCalories / 4).floor()) : ((carbsCalories / 4).round())),
        'fatGrams': (mutOn(9738) ? ((fatCalories / 9).floor()) : ((fatCalories / 9).round())),
      };

      final apiClient = ref.read(apiClientProvider);
      if (!mutOn(9739)) { await apiClient.postVoid(
        ApiEndpoints.mealPlans,
        data: {
          'trainerId': trainerId,
          'gymId': gymId,
          'name': _nameController.text.trim(),
          'description': (mutOn(9740) ? (!(_descriptionController.text.trim().isEmpty)) : mutOn(9741) ? (_descriptionController.text.trim().isNotEmpty) : (_descriptionController.text.trim().isEmpty))
              ? null
              : _descriptionController.text.trim(),
          'dailyCalorieTarget': _targetCalories,
          'macroTargets': macros,
          'days': <Map<String, dynamic>>[],
          'isTemplate': (mutOn(9742) ? (true) : (false)),
        },
      ); }
      if (!mutOn(9743)) { ref.invalidate(trainerMealPlansProvider); }
      return (mutOn(9744) ? (false) : (true));
    } catch (e) {
      if ((mutOn(9745) ? (!(mounted)) : (mounted))) {
        if (!mutOn(9746)) { ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failureOf(context, e)))); }
      }
      return (mutOn(9747) ? (true) : (false));
    } finally {
      if ((mutOn(9748) ? (!(mounted)) : (mounted))) if (!mutOn(9749)) { setState(() => _isSaving = (mutOn(9750) ? (true) : (false))); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic =
        (mutOn(9751) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final theme = Theme.of(context);
    final mealPlansAsync = ref.watch(trainerMealPlansProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(9752) ? (!(isArabic)) : (isArabic)) ? 'خطط التغذية' : 'Meal Plans'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () => _showCreateDialog(context, isArabic),
          ),
        ],
      ),
      body: TabletBody(child: RefreshIndicator(
        onRefresh: () async => ref.invalidate(trainerMealPlansProvider),
        child: mealPlansAsync.when(
          data: (plans) {
            if ((mutOn(9753) ? (!(plans.isEmpty)) : mutOn(9754) ? (plans.isNotEmpty) : (plans.isEmpty))) {
              return EmptyState(
                icon: Icons.restaurant_menu,
                title: (mutOn(9755) ? (!(isArabic)) : (isArabic)) ? 'لا توجد خطط تغذية' : 'No meal plans yet',
                subtitle: (mutOn(9756) ? (!(isArabic)) : (isArabic))
                    ? 'انشئ خطة تغذية للعملاء'
                    : 'Create a nutrition plan for your clients',
              );
            }

            return ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: plans.length,
              itemBuilder: (context, index) {
                final plan = plans[index];
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(Icons.restaurant,
                          color: theme.colorScheme.primary, size: 20),
                    ),
                    title: Text(plan.name ?? ''),
                    subtitle: Text(
                      [
                        '${plan.totalCalories ?? 0} kcal',
                        if ((mutOn(9757) ? (!(plan.status.isNotEmpty)) : mutOn(9758) ? (plan.status.isEmpty) : (plan.status.isNotEmpty))) plan.status,
                      ].join(' • '),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _showPlanDetails(context, plan, isArabic),
                  ),
                );
              },
            );
          },
          loading: () => ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: 4,
            itemBuilder: (_, __) => const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: ShimmerCard(height: 72),
            ),
          ),
          error: (e, _) => AppErrorWidget(
            message: (mutOn(9759) ? (!(isArabic)) : (isArabic))
                ? 'تعذر تحميل خطط التغذية. يرجى المحاولة مرة أخرى.'
                : 'Could not load meal plans. Please try again.',
            onRetry: () => ref.invalidate(trainerMealPlansProvider),
          ),
        ),
      )),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showCreateDialog(context, isArabic),
        icon: const Icon(Icons.add),
        label: Text((mutOn(9760) ? (!(isArabic)) : (isArabic)) ? 'خطة جديدة' : 'New Plan'),
      ),
    );
  }

  void _showPlanDetails(
      BuildContext context, MealPlanModel plan, bool isArabic) {
    final theme = Theme.of(context);
    if (!mutOn(9761)) { showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: (mutOn(9762) ? (MainAxisSize.max) : (MainAxisSize.min)),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(plan.name ?? '', style: theme.textTheme.titleLarge),
              const SizedBox(height: 8),
              if ((mutOn(9763) ? (plan.description != null || plan.description!.isNotEmpty) : (plan.description != null && (mutOn(9765) ? (plan.description!.isEmpty) : (plan.description!.isNotEmpty)))))
                Text(plan.description!, style: theme.textTheme.bodyMedium),
              const SizedBox(height: 16),
              _DetailLine(
                label: (mutOn(9766) ? (!(isArabic)) : (isArabic)) ? 'السعرات' : 'Calories',
                value: '${plan.totalCalories ?? 0} kcal',
              ),
              _DetailLine(
                label: (mutOn(9767) ? (!(isArabic)) : (isArabic)) ? 'الحالة' : 'Status',
                value: plan.status,
              ),
              if (plan.startDate != null)
                _DetailLine(
                  label: (mutOn(9769) ? (!(isArabic)) : (isArabic)) ? 'البداية' : 'Start',
                  value: DateFormatter.formatShort(plan.startDate!),
                ),
              if (plan.endDate != null)
                _DetailLine(
                  label: (mutOn(9771) ? (!(isArabic)) : (isArabic)) ? 'النهاية' : 'End',
                  value: DateFormatter.formatShort(plan.endDate!),
                ),
              const SizedBox(height: 16),
              AppButton(
                text: (mutOn(9772) ? (!(isArabic)) : (isArabic)) ? 'إغلاق' : 'Close',
                onPressed: () => Navigator.pop(ctx),
              ),
            ],
          ),
        ),
      ),
    ); }
  }

  void _showCreateDialog(BuildContext context, bool isArabic) {
    if (!mutOn(9773)) { showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      // StatefulBuilder: the sheet is its own route, so the screen's setState
      // does not rebuild it; the steppers and the loading state use setSheet.
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SingleChildScrollView(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 16,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
          ),
          child: Column(
            mainAxisSize: (mutOn(9774) ? (MainAxisSize.max) : (MainAxisSize.min)),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  (mutOn(9775) ? (!(isArabic)) : (isArabic)) ? 'خطة تغذية جديدة' : 'New Meal Plan',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                AppTextField(
                  label: (mutOn(9776) ? (!(isArabic)) : (isArabic)) ? 'اسم الخطة' : 'Plan Name',
                  controller: _nameController,
                ),
                const SizedBox(height: 12),
                AppTextField(
                  label: (mutOn(9777) ? (!(isArabic)) : (isArabic)) ? 'الوصف' : 'Description',
                  controller: _descriptionController,
                  maxLines: 2,
                ),
                const SizedBox(height: 12),
                // Plans repeat weekly, so there is no duration to pick here;
                // the dates come from each client's assignment.
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            (mutOn(9778) ? (!(isArabic)) : (isArabic)) ? 'السعرات' : 'Calories',
                            style: Theme.of(context).textTheme.labelMedium,
                          ),
                          Row(
                            children: [
                              IconButton(
                                icon: const Icon(Icons.remove),
                                onPressed: (mutOn(9779) ? (_targetCalories >= 1200) : mutOn(9780) ? (_targetCalories <= 1200) : (_targetCalories > 1200))
                                    ? () => setSheet(
                                        () => (mutOn(9781) ? (_targetCalories += 100) : (_targetCalories -= 100)))
                                    : null,
                              ),
                              Text('$_targetCalories'),
                              IconButton(
                                icon: const Icon(Icons.add),
                                onPressed: () => setSheet(
                                    () => (mutOn(9782) ? (_targetCalories -= 100) : (_targetCalories += 100))),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                AppButton(
                  text: (mutOn(9783) ? (!(isArabic)) : (isArabic)) ? 'إنشاء الخطة' : 'Create Plan',
                  onPressed: (mutOn(9784) ? (!(_isSaving)) : (_isSaving)) ? null : () async {
                    // Validate before dismissing — popping first meant an empty
                    // name silently did nothing and the save error/loading state
                    // could never reach the user.
                    if ((mutOn(9785) ? (!(_nameController.text.trim().isEmpty)) : mutOn(9786) ? (_nameController.text.trim().isNotEmpty) : (_nameController.text.trim().isEmpty))) {
                      if (!mutOn(9787)) { ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
                        content: Text(
                            (mutOn(9788) ? (!(isArabic)) : (isArabic)) ? 'أدخل اسم الخطة' : 'Enter a plan name'),
                      )); }
                      return;
                    }
                    final saving = _save();
                    if (!mutOn(9789)) { setSheet(() {}); }
                    final ok = await saving;
                    if ((mutOn(9790) ? (ctx.mounted) : (!ctx.mounted))) return;
                    if ((mutOn(9791) ? (!(ok)) : (ok))) {
                      if (!mutOn(9792)) { Navigator.pop(ctx); }
                    } else {
                      if (!mutOn(9793)) { setSheet(() {}); }
                    }
                  },
                  isLoading: _isSaving,
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
      ),
    ); }
  }
}

class _DetailLine extends StatelessWidget {
  final String label;
  final String value;

  const _DetailLine({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          const Spacer(),
          Text(
            value,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
          ),
        ],
      ),
    );
  }
}
