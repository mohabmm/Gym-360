import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/reloads.dart';
import '../../../../core/router.dart';
import '../../domain/meal_groups.dart';
import '../providers/nutrition_providers.dart';
import '../widgets/add_food_sheet.dart';
import '../../../../core/friendly_error.dart';

class NutritionLogScreen extends ConsumerWidget {
  const NutritionLogScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final foodLogAsync = ref.watch(foodLogProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(isArabic ? 'سجل التغذية' : 'Nutrition Log'),
        actions: [
          IconButton(
            icon: const Icon(Icons.water_drop_outlined),
            tooltip: isArabic ? 'متابعة الماء' : 'Water Tracker',
            onPressed: () => context.push(AppRoutes.waterTracker),
          ),
          IconButton(
            icon: const Icon(Icons.restaurant_menu),
            tooltip: isArabic ? 'خطة الوجبات' : 'Meal Plan',
            onPressed: () => context.push(AppRoutes.mealPlan),
          ),
        ],
      ),
      body: TabletBody(child: RefreshIndicator(
        onRefresh: () => awaitReloads([ref.refresh(foodLogProvider.future)]),
        child: foodLogAsync.when(
          data: (log) => CustomScrollView(
            // Always pullable: a short day's log does not fill the screen.
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              // Daily macros summary
              SliverToBoxAdapter(
                child: _MacrosSummary(log: log, isArabic: isArabic),
              ),

              // Add food button
              SliverToBoxAdapter(
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: OutlinedButton.icon(
                    onPressed: () => _showAddFoodSheet(context, ref, isArabic),
                    icon: const Icon(Icons.add),
                    label:
                        Text(isArabic ? 'إضافة وجبة' : 'Add Food'),
                  ),
                ),
              ),

              // Food entries grouped by meal type
              ..._buildMealGroups(context, ref, log, isArabic),

              const SliverToBoxAdapter(child: SizedBox(height: 80)),
            ],
          ),
          loading: () =>
              const Center(child: CircularProgressIndicator()),
          error: (e, _) => AppErrorWidget(
            message: isArabic
                ? 'ماقدرناش نحمّل سجل التغذية. جرّب تاني.'
                : 'Could not load the nutrition log. Please try again.',
            onRetry: () => ref.invalidate(foodLogProvider),
          ),
        ),
      )),
    );
  }

  List<Widget> _buildMealGroups(BuildContext context, WidgetRef ref,
      FoodLogModel log, bool isArabic) {
    return [
      for (final meal in entriesByMeal(log.entries).entries)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  mealTypeLabel(meal.key, isArabic),
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                ...meal.value.map((entry) => _FoodEntryTile(entry: entry, isArabic: isArabic)),
                const Divider(height: 16),
              ],
            ),
          ),
        ),
    ];
  }

  void _showAddFoodSheet(
      BuildContext context, WidgetRef ref, bool isArabic) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => AddFoodSheet(isArabic: isArabic),
    );
  }
}

class _MacrosSummary extends StatelessWidget {
  final FoodLogModel log;
  final bool isArabic;

  const _MacrosSummary({required this.log, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      margin: const EdgeInsets.all(16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(
              '${log.totalCalories ?? 0} ${isArabic ? 'سعرة حرارية' : 'kcal'}',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).colorScheme.primary,
                  ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _MacroItem(
                  label: isArabic ? 'بروتين' : 'Protein',
                  value: DietStrings(isArabic).grams(log.totalProtein ?? 0),
                  color: Colors.blue,
                ),
                _MacroItem(
                  label: isArabic ? 'كربوهيدرات' : 'Carbs',
                  value: DietStrings(isArabic).grams(log.totalCarbs ?? 0),
                  color: Colors.orange,
                ),
                _MacroItem(
                  label: isArabic ? 'دهون' : 'Fats',
                  value: DietStrings(isArabic).grams(log.totalFat ?? 0),
                  color: Colors.red,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MacroItem extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _MacroItem(
      {required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    // A third of the row each, the label shrinking to fit: side by side at their natural
    // size the three ran off a small phone with large text.
    return Expanded(
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700, color: color),
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(label, style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}

/// A food is being removed. The server knows a food by its place in the meal, and the places
/// move up once one is gone: until the day is loaded again, another tap would remove the wrong one.
final _removingFoodProvider = StateProvider.autoDispose<bool>((ref) => false);

class _FoodEntryTile extends ConsumerWidget {
  final FoodLogEntryModel entry;
  final bool isArabic;

  const _FoodEntryTile({required this.entry, required this.isArabic});

  Future<void> _remove(BuildContext context, WidgetRef ref) async {
    final removing = ref.read(_removingFoodProvider.notifier);
    if (removing.state) return;
    removing.state = true;
    final app = appOf(context);
    try {
      await app.read(nutritionRepositoryProvider).deleteFoodEntry(entry.id);
      // Also when the member has left: a list that still holds it would remove the next food.
      app.invalidate(foodLogProvider);
      if (context.mounted) await awaitReloads([app.read(foodLogProvider.future)]);
    } catch (e) {
      if (context.mounted) showFriendlyError(context, e);
    } finally {
      if (removing.mounted) removing.state = false;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = DietStrings(isArabic);
    final food = DietFoodModel(name: entry.name, quantity: entry.quantity, unit: entry.unit);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(food.displayName(isArabic)),
      subtitle: Text([strings.amount(food), strings.kcal(entry.calories)].where((t) => t.isNotEmpty).join(' • ')),
      trailing: IconButton(
        icon: const Icon(Icons.delete_outline, size: 20),
        onPressed: ref.watch(_removingFoodProvider) ? null : () => _remove(context, ref),
      ),
    );
  }
}
