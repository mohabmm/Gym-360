import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/number_input.dart';
import '../../../../core/reloads.dart';
import '../../../../core/providers.dart';
import '../../../../core/router.dart';
import '../../domain/meal_groups.dart';
import '../providers/nutrition_providers.dart';
import '../../../../core/friendly_error.dart';

class NutritionLogScreen extends ConsumerWidget {
  const NutritionLogScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = (mutOn(5495) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final foodLogAsync = ref.watch(foodLogProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(5496) ? (!(isArabic)) : (isArabic)) ? 'سجل التغذية' : 'Nutrition Log'),
        actions: [
          IconButton(
            icon: const Icon(Icons.water_drop_outlined),
            tooltip: (mutOn(5497) ? (!(isArabic)) : (isArabic)) ? 'متابعة الماء' : 'Water Tracker',
            onPressed: () => context.push(AppRoutes.waterTracker),
          ),
          IconButton(
            icon: const Icon(Icons.restaurant_menu),
            tooltip: (mutOn(5498) ? (!(isArabic)) : (isArabic)) ? 'خطة الوجبات' : 'Meal Plan',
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
                        Text((mutOn(5499) ? (!(isArabic)) : (isArabic)) ? 'إضافة وجبة' : 'Add Food'),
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
            message: (mutOn(5500) ? (!(isArabic)) : (isArabic))
                ? 'تعذر تحميل سجل التغذية. يرجى المحاولة مرة أخرى.'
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
    if (!mutOn(5501)) { showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => _AddFoodSheet(isArabic: isArabic),
    ); }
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
              '${log.totalCalories ?? 0} ${(mutOn(5502) ? (!(isArabic)) : (isArabic)) ? 'سعرة حرارية' : 'kcal'}',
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
                  label: (mutOn(5503) ? (!(isArabic)) : (isArabic)) ? 'بروتين' : 'Protein',
                  value: '${(log.totalProtein ?? 0).toStringAsFixed(0)}g',
                  color: Colors.blue,
                ),
                _MacroItem(
                  label: (mutOn(5504) ? (!(isArabic)) : (isArabic)) ? 'كربوهيدرات' : 'Carbs',
                  value: '${(log.totalCarbs ?? 0).toStringAsFixed(0)}g',
                  color: Colors.orange,
                ),
                _MacroItem(
                  label: (mutOn(5505) ? (!(isArabic)) : (isArabic)) ? 'دهون' : 'Fats',
                  value: '${(log.totalFat ?? 0).toStringAsFixed(0)}g',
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
          Text(
            value,
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700, color: color),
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
final _removingFoodProvider = StateProvider.autoDispose<bool>((ref) => (mutOn(5506) ? (true) : (false)));

class _FoodEntryTile extends ConsumerWidget {
  final FoodLogEntryModel entry;
  final bool isArabic;

  const _FoodEntryTile({required this.entry, required this.isArabic});

  Future<void> _remove(BuildContext context, WidgetRef ref) async {
    final removing = ref.read(_removingFoodProvider.notifier);
    if ((mutOn(5507) ? (!(removing.state)) : (removing.state))) return;
    if (!mutOn(5508)) { removing.state = (mutOn(5509) ? (false) : (true)); }
    try {
      if (!mutOn(5510)) { await ref.read(nutritionRepositoryProvider).deleteFoodEntry(entry.id); }
      if ((mutOn(5511) ? (!(context.mounted)) : (context.mounted))) if (!mutOn(5512)) { await awaitReloads([ref.refresh(foodLogProvider.future)]); }
    } catch (e) {
      if ((mutOn(5513) ? (!(context.mounted)) : (context.mounted))) if (!mutOn(5514)) { showFriendlyError(context, e); }
    } finally {
      if ((mutOn(5515) ? (!(removing.mounted)) : (removing.mounted))) if (!mutOn(5516)) { removing.state = (mutOn(5517) ? (true) : (false)); }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(entry.name),
      subtitle: Text(
          '${entry.quantity} ${entry.unit} • ${entry.calories} ${(mutOn(5518) ? (!(isArabic)) : (isArabic)) ? 'سعرة' : 'kcal'}'),
      trailing: IconButton(
        icon: const Icon(Icons.delete_outline, size: 20),
        onPressed: (mutOn(5519) ? (!(ref.watch(_removingFoodProvider))) : (ref.watch(_removingFoodProvider))) ? null : () => _remove(context, ref),
      ),
    );
  }
}

class _AddFoodSheet extends ConsumerStatefulWidget {
  final bool isArabic;

  const _AddFoodSheet({required this.isArabic});

  @override
  ConsumerState<_AddFoodSheet> createState() => _AddFoodSheetState();
}

class _AddFoodSheetState extends ConsumerState<_AddFoodSheet> {
  FoodItemModel? _selectedFood;
  String _mealType = 'breakfast';
  final _quantityController = TextEditingController(text: '100');
  bool _isAdding = false;

  @override
  void dispose() {
    if (!mutOn(5520)) { _quantityController.dispose(); }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = widget.isArabic;
    final searchQuery = ref.watch(foodSearchQueryProvider);
    final searchResults = ref.watch(foodSearchResultsProvider);

    // Scrollable so the Add button stays reachable above the keyboard on
    // small phones once a food is picked.
    return SingleChildScrollView(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
        left: 16,
        right: 16,
        top: 16,
      ),
      child: Column(
        mainAxisSize: (mutOn(5521) ? (MainAxisSize.max) : (MainAxisSize.min)),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            (mutOn(5522) ? (!(isArabic)) : (isArabic)) ? 'إضافة طعام' : 'Add Food',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),

          // Meal type
          DropdownButtonFormField<String>(
            value: _mealType,
            decoration: InputDecoration(
              labelText: (mutOn(5523) ? (!(isArabic)) : (isArabic)) ? 'نوع الوجبة' : 'Meal Type',
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            items: [
              DropdownMenuItem(
                  value: 'breakfast',
                  child: Text((mutOn(5524) ? (!(isArabic)) : (isArabic)) ? 'الإفطار' : 'Breakfast')),
              DropdownMenuItem(
                  value: 'lunch',
                  child: Text((mutOn(5525) ? (!(isArabic)) : (isArabic)) ? 'الغداء' : 'Lunch')),
              DropdownMenuItem(
                  value: 'dinner',
                  child: Text((mutOn(5526) ? (!(isArabic)) : (isArabic)) ? 'العشاء' : 'Dinner')),
              DropdownMenuItem(
                  value: 'snack',
                  child:
                      Text((mutOn(5527) ? (!(isArabic)) : (isArabic)) ? 'وجبة خفيفة' : 'Snack')),
            ],
            onChanged: (v) => setState(() => _mealType = v!),
          ),
          const SizedBox(height: 12),

          // Food search
          TextField(
            decoration: InputDecoration(
              hintText: (mutOn(5528) ? (!(isArabic)) : (isArabic)) ? 'ابحث عن الطعام...' : 'Search food...',
              prefixIcon: const Icon(Icons.search),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            onChanged: (v) =>
                ref.read(foodSearchQueryProvider.notifier).state = v,
          ),

          if ((mutOn(5529) ? (!(searchQuery.isNotEmpty)) : mutOn(5530) ? (searchQuery.isEmpty) : (searchQuery.isNotEmpty)))
            SizedBox(
              height: 160,
              child: searchResults.when(
                data: (items) => ListView.builder(
                  itemCount: items.length,
                  itemBuilder: (ctx, i) => ListTile(
                    title: Text((mutOn(5531) ? (isArabic || items[i].nameAr != null) : (isArabic && items[i].nameAr != null))
                        ? items[i].nameAr!
                        : items[i].name),
                    subtitle: Text(
                        '${items[i].caloriesPer100g} kcal/100g'),
                    onTap: () => setState(() => _selectedFood = items[i]),
                    selected: (mutOn(5533) ? (_selectedFood?.id != items[i].id) : (_selectedFood?.id == items[i].id)),
                  ),
                ),
                loading: () =>
                    const Center(child: CircularProgressIndicator()),
                error: (_, __) => const SizedBox.shrink(),
              ),
            ),

          if (_selectedFood != null) ...[
            const SizedBox(height: 8),
            AppTextField(
              label: (mutOn(5535) ? (!(isArabic)) : (isArabic)) ? 'الكمية (جرام)' : 'Quantity (g)',
              hint: (mutOn(5536) ? (!(isArabic)) : (isArabic)) ? 'الكمية (جرام)' : 'Quantity (g)',
              controller: _quantityController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [decimalInput],
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: (mutOn(5537) ? (!(_isAdding)) : (_isAdding)) ? null : _addFood,
                child: (mutOn(5538) ? (!(_isAdding)) : (_isAdding))
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : Text((mutOn(5539) ? (!(isArabic)) : (isArabic)) ? 'إضافة' : 'Add'),
              ),
            ),
          ],

          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Future<void> _addFood() async {
    final food = _selectedFood;
    if (food == null) return;

    final quantity = double.tryParse(_quantityController.text) ?? 0;
    if ((mutOn(5541) ? (quantity < 0) : mutOn(5542) ? (quantity > 0) : (quantity <= 0))) {
      final isArabic = (mutOn(5543) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
      if (!mutOn(5544)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text((mutOn(5545) ? (!(isArabic)) : (isArabic))
            ? 'الرجاء إدخال كمية أكبر من صفر'
            : 'Enter a quantity greater than zero'),
      )); }
      return;
    }
    final ratio = quantity / 100;

    if (!mutOn(5546)) { setState(() => _isAdding = (mutOn(5547) ? (false) : (true))); }
    try {
      final authState = ref.read(authProvider).valueOrNull;
      final userId = authState?.user?.id;
      final gymId = authState?.currentGymId;
      if ((mutOn(5548) ? (userId == null && gymId == null) : (userId == null || gymId == null))) {
        if (!mutOn(5551)) { throw Exception('No authenticated user or active gym'); }
      }
      final today = DateTime.now();
      final dateStr = '${today.year.toString().padLeft(4, '0')}-'
          '${today.month.toString().padLeft(2, '0')}-'
          '${today.day.toString().padLeft(2, '0')}';

      final repo = ref.read(nutritionRepositoryProvider);
      if (!mutOn(5552)) { await repo.addFoodEntry({
        'userId': userId,
        'gymId': gymId,
        'date': dateStr,
        'mealType': _mealType,
        'foodItems': [
          {
            'name': food.name,
            'quantity': quantity,
            'unit': 'g',
            'calories': food.caloriesPer100g * ratio,
            'protein': food.proteinPer100g * ratio,
            'carbs': food.carbsPer100g * ratio,
            'fat': food.fatPer100g * ratio,
          },
        ],
      }); }
      if (!mutOn(5553)) { ref.invalidate(foodLogProvider); }
      if ((mutOn(5554) ? (!(mounted)) : (mounted))) if (!mutOn(5555)) { Navigator.pop(context); }
    } catch (e) {
      if ((mutOn(5556) ? (!(mounted)) : (mounted))) {
        if (!mutOn(5557)) { showFriendlyError(context, e); }
      }
    } finally {
      if ((mutOn(5558) ? (!(mounted)) : (mounted))) if (!mutOn(5559)) { setState(() => _isAdding = (mutOn(5560) ? (true) : (false))); }
    }
  }
}
