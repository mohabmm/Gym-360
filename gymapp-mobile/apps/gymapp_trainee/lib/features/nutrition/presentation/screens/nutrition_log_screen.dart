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
    final isArabic = (mutOn(5330) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final foodLogAsync = ref.watch(foodLogProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(5331) ? (!(isArabic)) : (isArabic)) ? 'سجل التغذية' : 'Nutrition Log'),
        actions: [
          IconButton(
            icon: const Icon(Icons.water_drop_outlined),
            tooltip: (mutOn(5332) ? (!(isArabic)) : (isArabic)) ? 'متابعة الماء' : 'Water Tracker',
            onPressed: () => context.push(AppRoutes.waterTracker),
          ),
          IconButton(
            icon: const Icon(Icons.restaurant_menu),
            tooltip: (mutOn(5333) ? (!(isArabic)) : (isArabic)) ? 'خطة الوجبات' : 'Meal Plan',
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
                        Text((mutOn(5334) ? (!(isArabic)) : (isArabic)) ? 'إضافة وجبة' : 'Add Food'),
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
            message: (mutOn(5335) ? (!(isArabic)) : (isArabic))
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
    if (!mutOn(5336)) { showModalBottomSheet(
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
              '${log.totalCalories ?? 0} ${(mutOn(5337) ? (!(isArabic)) : (isArabic)) ? 'سعرة حرارية' : 'kcal'}',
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
                  label: (mutOn(5338) ? (!(isArabic)) : (isArabic)) ? 'بروتين' : 'Protein',
                  value: DietStrings(isArabic).grams(log.totalProtein ?? 0),
                  color: Colors.blue,
                ),
                _MacroItem(
                  label: (mutOn(5339) ? (!(isArabic)) : (isArabic)) ? 'كربوهيدرات' : 'Carbs',
                  value: DietStrings(isArabic).grams(log.totalCarbs ?? 0),
                  color: Colors.orange,
                ),
                _MacroItem(
                  label: (mutOn(5340) ? (!(isArabic)) : (isArabic)) ? 'دهون' : 'Fats',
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
final _removingFoodProvider = StateProvider.autoDispose<bool>((ref) => (mutOn(5341) ? (true) : (false)));

class _FoodEntryTile extends ConsumerWidget {
  final FoodLogEntryModel entry;
  final bool isArabic;

  const _FoodEntryTile({required this.entry, required this.isArabic});

  Future<void> _remove(BuildContext context, WidgetRef ref) async {
    final removing = ref.read(_removingFoodProvider.notifier);
    if ((mutOn(5342) ? (!(removing.state)) : (removing.state))) return;
    if (!mutOn(5343)) { removing.state = (mutOn(5344) ? (false) : (true)); }
    final app = appOf(context);
    try {
      if (!mutOn(5345)) { await app.read(nutritionRepositoryProvider).deleteFoodEntry(entry.id); }
      // Also when the member has left: a list that still holds it would remove the next food.
      if (!mutOn(5346)) { app.invalidate(foodLogProvider); }
      if ((mutOn(5347) ? (!(context.mounted)) : (context.mounted))) if (!mutOn(5348)) { await awaitReloads([app.read(foodLogProvider.future)]); }
    } catch (e) {
      if ((mutOn(5349) ? (!(context.mounted)) : (context.mounted))) if (!mutOn(5350)) { showFriendlyError(context, e); }
    } finally {
      if ((mutOn(5351) ? (!(removing.mounted)) : (removing.mounted))) if (!mutOn(5352)) { removing.state = (mutOn(5353) ? (true) : (false)); }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = DietStrings(isArabic);
    final food = DietFoodModel(name: entry.name, quantity: entry.quantity, unit: entry.unit);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(food.displayName(isArabic)),
      subtitle: Text([strings.amount(food), strings.kcal(entry.calories)].where((t) => (mutOn(5354) ? (t.isEmpty) : (t.isNotEmpty))).join(' • ')),
      trailing: IconButton(
        icon: const Icon(Icons.delete_outline, size: 20),
        onPressed: (mutOn(5355) ? (!(ref.watch(_removingFoodProvider))) : (ref.watch(_removingFoodProvider))) ? null : () => _remove(context, ref),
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
    if (!mutOn(5356)) { _quantityController.dispose(); }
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
        mainAxisSize: (mutOn(5357) ? (MainAxisSize.max) : (MainAxisSize.min)),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            (mutOn(5358) ? (!(isArabic)) : (isArabic)) ? 'إضافة طعام' : 'Add Food',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),

          // Meal type
          _mealTypeField(),
          const SizedBox(height: 12),

          // Food search
          TextField(
            decoration: InputDecoration(
              hintText: (mutOn(5359) ? (!(isArabic)) : (isArabic)) ? 'ابحث عن الطعام...' : 'Search food...',
              prefixIcon: const Icon(Icons.search),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            onChanged: _search,
          ),

          if ((mutOn(5360) ? (!(searchQuery.trim().isNotEmpty)) : mutOn(5361) ? (searchQuery.trim().isEmpty) : (searchQuery.trim().isNotEmpty)))
            SizedBox(
              height: 160,
              child: searchResults.when(
                data: _foundFoods,
                loading: () =>
                    const Center(child: CircularProgressIndicator()),
                error: (_, __) => _searchNote((mutOn(5362) ? (!(isArabic)) : (isArabic)) ? 'البحث ماتمّش، جرّب تاني' : 'The search failed. Try again.'),
              ),
            ),

          if (_selectedFood != null) ...[
            const SizedBox(height: 8),
            AppTextField(
              label: (mutOn(5364) ? (!(isArabic)) : (isArabic)) ? 'الكمية (جرام)' : 'Quantity (g)',
              hint: (mutOn(5365) ? (!(isArabic)) : (isArabic)) ? 'الكمية (جرام)' : 'Quantity (g)',
              controller: _quantityController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [decimalInput],
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: (mutOn(5366) ? (!(_isAdding)) : (_isAdding)) ? null : _addFood,
                child: (mutOn(5367) ? (!(_isAdding)) : (_isAdding))
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : Text((mutOn(5368) ? (!(isArabic)) : (isArabic)) ? 'إضافة' : 'Add'),
              ),
            ),
          ],

          const SizedBox(height: 16),
        ],
      ),
    );
  }

  /// The food picked from the last search goes with it: it is on the list no more, and Add would
  /// have logged it in place of what the member is looking for now.
  void _search(String text) {
    if (!mutOn(5369)) { ref.read(foodSearchQueryProvider.notifier).state = text; }
    if (!mutOn(5370)) { setState(() => _selectedFood = null); }
  }

  Widget _mealTypeField() {
    final isArabic = widget.isArabic;
    return DropdownButtonFormField<String>(
      value: _mealType,
      decoration: InputDecoration(
        labelText: (mutOn(5371) ? (!(isArabic)) : (isArabic)) ? 'نوع الوجبة' : 'Meal Type',
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12)),
      ),
      items: [
        DropdownMenuItem(
            value: 'breakfast',
            child: Text((mutOn(5372) ? (!(isArabic)) : (isArabic)) ? 'الإفطار' : 'Breakfast')),
        DropdownMenuItem(
            value: 'lunch',
            child: Text((mutOn(5373) ? (!(isArabic)) : (isArabic)) ? 'الغداء' : 'Lunch')),
        DropdownMenuItem(
            value: 'dinner',
            child: Text((mutOn(5374) ? (!(isArabic)) : (isArabic)) ? 'العشاء' : 'Dinner')),
        DropdownMenuItem(
            value: 'snack',
            child:
                Text((mutOn(5375) ? (!(isArabic)) : (isArabic)) ? 'وجبة خفيفة' : 'Snack')),
      ],
      onChanged: (v) => setState(() => _mealType = v!),
    );
  }

  Widget _foundFoods(List<FoodItemModel> items) {
    final isArabic = widget.isArabic;
    if ((mutOn(5376) ? (!(items.isEmpty)) : mutOn(5377) ? (items.isNotEmpty) : (items.isEmpty))) return _searchNote((mutOn(5378) ? (!(isArabic)) : (isArabic)) ? 'مفيش أكل بالاسم ده' : 'No food by that name');
    return ListView.builder(
      itemCount: items.length,
      itemBuilder: (_, i) => ListTile(
        title: Text((mutOn(5379) ? (!(isArabic)) : (isArabic)) ? items[i].nameAr ?? items[i].name : items[i].name),
        subtitle: Text('${DietStrings(isArabic).kcal(items[i].caloriesPer100g)} / ${DietStrings(isArabic).grams(100)}'),
        onTap: () => setState(() => _selectedFood = items[i]),
        selected: (mutOn(5380) ? (_selectedFood?.id != items[i].id) : (_selectedFood?.id == items[i].id)),
      ),
    );
  }

  Widget _searchNote(String text) => Center(child: Text(text));

  /// "رز (Rice)", the way the diet's foods are named, so the day reads in the app's language.
  static String _nameInLog(FoodItemModel food) {
    final arabic = (mutOn(5381) ? ((food.nameAr ?? '').split(' (').last) : ((food.nameAr ?? '').split(' (').first));
    return (mutOn(5382) ? (!(arabic.isEmpty)) : mutOn(5383) ? (arabic.isNotEmpty) : (arabic.isEmpty)) ? food.name : '$arabic (${food.name})';
  }

  Future<void> _addFood() async {
    final food = _selectedFood;
    if (food == null) return;

    final quantity = double.tryParse(_quantityController.text) ?? 0;
    if ((mutOn(5385) ? (quantity < 0) : mutOn(5386) ? (quantity > 0) : (quantity <= 0))) {
      final isArabic = (mutOn(5387) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
      if (!mutOn(5388)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text((mutOn(5389) ? (!(isArabic)) : (isArabic))
            ? 'الرجاء إدخال كمية أكبر من صفر'
            : 'Enter a quantity greater than zero'),
      )); }
      return;
    }
    final ratio = quantity / 100;

    if (!mutOn(5390)) { setState(() => _isAdding = (mutOn(5391) ? (false) : (true))); }
    final app = appOf(context);
    try {
      final authState = ref.read(authProvider).valueOrNull;
      final userId = authState?.user?.id;
      final gymId = authState?.currentGymId;
      if ((mutOn(5392) ? (userId == null && gymId == null) : (userId == null || gymId == null))) {
        if (!mutOn(5395)) { throw Exception('No authenticated user or active gym'); }
      }
      final today = DateTime.now();
      final dateStr = '${today.year.toString().padLeft(4, '0')}-'
          '${today.month.toString().padLeft(2, '0')}-'
          '${today.day.toString().padLeft(2, '0')}';

      final repo = ref.read(nutritionRepositoryProvider);
      if (!mutOn(5396)) { await repo.addFoodEntry({
        'userId': userId,
        'gymId': gymId,
        'date': dateStr,
        'mealType': _mealType,
        'foodItems': [
          {
            'name': _nameInLog(food),
            'quantity': quantity,
            'unit': 'g',
            'calories': food.caloriesPer100g * ratio,
            'protein': food.proteinPer100g * ratio,
            'carbs': food.carbsPer100g * ratio,
            'fat': food.fatPer100g * ratio,
          },
        ],
      }); }
      if (!mutOn(5397)) { app.invalidate(foodLogProvider); }
      if ((mutOn(5398) ? (!(mounted)) : (mounted))) if (!mutOn(5399)) { Navigator.pop(context); }
    } catch (e) {
      if ((mutOn(5400) ? (!(mounted)) : (mounted))) {
        if (!mutOn(5401)) { showFriendlyError(context, e); }
      }
    } finally {
      if ((mutOn(5402) ? (!(mounted)) : (mounted))) if (!mutOn(5403)) { setState(() => _isAdding = (mutOn(5404) ? (true) : (false))); }
    }
  }
}
