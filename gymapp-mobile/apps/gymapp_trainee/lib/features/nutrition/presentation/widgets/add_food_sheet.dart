import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/friendly_error.dart';
import '../../../../core/number_input.dart';
import '../../../../core/providers.dart';
import '../../../../core/reloads.dart';
import '../providers/nutrition_providers.dart';

/// "إضافة طعام": the member looks a food up, says how many grams of it, and adds it to a meal.
class AddFoodSheet extends ConsumerStatefulWidget {
  final bool isArabic;

  const AddFoodSheet({super.key, required this.isArabic});

  @override
  ConsumerState<AddFoodSheet> createState() => _AddFoodSheetState();
}

class _AddFoodSheetState extends ConsumerState<AddFoodSheet> {
  FoodItemModel? _selectedFood;
  String _mealType = 'breakfast';
  final _quantityController = TextEditingController(text: '100');
  bool _isAdding = false;

  /// Why it is not saved, said right above the button that tries again.
  String? _problem;

  /// Grams of one food in one meal.
  static const _mostInAMeal = 2000;

  @override
  void dispose() {
    _quantityController.dispose();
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
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isArabic ? 'إضافة طعام' : 'Add Food',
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
              hintText: isArabic ? 'ابحث عن الطعام...' : 'Search food...',
              prefixIcon: const Icon(Icons.search),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            onChanged: _search,
          ),

          if (searchQuery.trim().isNotEmpty)
            SizedBox(
              height: 160,
              child: searchResults.when(
                data: _foundFoods,
                loading: () =>
                    const Center(child: CircularProgressIndicator()),
                error: (_, __) => _searchNote(isArabic ? 'البحث ماتمّش، جرّب تاني' : 'The search failed. Try again.'),
              ),
            ),

          if (_selectedFood != null) ...[
            const SizedBox(height: 8),
            AppTextField(
              label: isArabic ? 'الكمية (جرام)' : 'Quantity (g)',
              hint: isArabic ? 'الكمية (جرام)' : 'Quantity (g)',
              controller: _quantityController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [decimalInput],
            ),
            const SizedBox(height: 8),
            if (_problem case final problem?) ...[
              Text(problem, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              const SizedBox(height: 8),
            ],
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _isAdding ? null : _addFood,
                child: _isAdding
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(isArabic ? 'إضافة' : 'Add'),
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
    ref.read(foodSearchQueryProvider.notifier).state = text;
    setState(() {
      _selectedFood = null;
      _problem = null;
    });
  }

  Widget _mealTypeField() {
    final isArabic = widget.isArabic;
    return DropdownButtonFormField<String>(
      value: _mealType,
      decoration: InputDecoration(
        labelText: isArabic ? 'نوع الوجبة' : 'Meal Type',
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12)),
      ),
      items: [
        DropdownMenuItem(
            value: 'breakfast',
            child: Text(isArabic ? 'الإفطار' : 'Breakfast')),
        DropdownMenuItem(
            value: 'lunch',
            child: Text(isArabic ? 'الغداء' : 'Lunch')),
        DropdownMenuItem(
            value: 'dinner',
            child: Text(isArabic ? 'العشاء' : 'Dinner')),
        DropdownMenuItem(
            value: 'snack',
            child:
                Text(isArabic ? 'وجبة خفيفة' : 'Snack')),
      ],
      onChanged: (v) => setState(() => _mealType = v!),
    );
  }

  Widget _foundFoods(List<FoodItemModel> items) {
    final isArabic = widget.isArabic;
    if (items.isEmpty) return _searchNote(isArabic ? 'مفيش أكل بالاسم ده' : 'No food by that name');
    return ListView.builder(
      itemCount: items.length,
      itemBuilder: (_, i) => ListTile(
        title: Text(isArabic ? items[i].nameAr ?? items[i].name : items[i].name),
        subtitle: Text('${DietStrings(isArabic).kcal(items[i].caloriesPer100g)} / ${DietStrings(isArabic).grams(100)}'),
        onTap: () => setState(() => _selectedFood = items[i]),
        selected: _selectedFood?.id == items[i].id,
      ),
    );
  }

  Widget _searchNote(String text) => Center(child: Text(text));

  /// "رز (Rice)", the way the diet's foods are named, so the day reads in the app's language.
  static String _nameInLog(FoodItemModel food) {
    final arabic = (food.nameAr ?? '').split(' (').first;
    return arabic.isEmpty ? food.name : '$arabic (${food.name})';
  }

  Future<void> _addFood() async {
    final food = _selectedFood;
    if (food == null) return;
    final grams = double.tryParse(_quantityController.text) ?? 0;
    setState(() => _problem = grams > 0 ? null : _amountMissing);
    if (grams <= 0) return;
    if (grams > _mostInAMeal && !await _isSure(food, grams)) return;
    if (mounted) await _save(food, grams);
  }

  String get _amountMissing => widget.isArabic ? 'الكمية لازم تكون أكبر من صفر' : 'Enter a quantity greater than zero';

  /// More than anybody puts on a plate is most often a digit too many: it is asked about once.
  Future<bool> _isSure(FoodItemModel food, double grams) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (_) => _LargeAmountDialog(food: food, grams: grams, isArabic: widget.isArabic),
    );
    return sure ?? false;
  }

  Future<void> _save(FoodItemModel food, double grams) async {
    setState(() => _isAdding = true);
    final app = appOf(context);
    try {
      await ref.read(nutritionRepositoryProvider).addFoodEntry(_entry(food, grams));
      app.invalidate(foodLogProvider);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => _problem = friendlyError(e, isArabic: widget.isArabic));
    } finally {
      if (mounted) setState(() => _isAdding = false);
    }
  }

  Map<String, dynamic> _entry(FoodItemModel food, double grams) {
    final signedIn = ref.read(authProvider).valueOrNull;
    final userId = signedIn?.user?.id;
    final gymId = signedIn?.currentGymId;
    if (userId == null || gymId == null) throw Exception('No authenticated user or active gym');
    final ratio = grams / 100;
    return {
      'userId': userId,
      'gymId': gymId,
      'date': apiDate(DateTime.now()),
      'mealType': _mealType,
      'foodItems': [
        {
          'name': _nameInLog(food),
          'quantity': grams,
          'unit': 'g',
          'calories': food.caloriesPer100g * ratio,
          'protein': food.proteinPer100g * ratio,
          'carbs': food.carbsPer100g * ratio,
          'fat': food.fatPer100g * ratio,
        },
      ],
    };
  }
}

class _LargeAmountDialog extends StatelessWidget {
  final FoodItemModel food;
  final double grams;
  final bool isArabic;

  const _LargeAmountDialog({required this.food, required this.grams, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    final kilos = (grams / 1000).compact;
    return AlertDialog(
      title: Text(isArabic ? '$kilos كيلو من ${food.nameAr ?? food.name}؟' : '$kilos kg of ${food.name}?'),
      content: Text(isArabic ? 'ده كتير على وجبة واحدة. الرقم بالجرام.' : 'That is a lot for one meal. The amount is in grams.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: Text(isArabic ? 'لأ، أعدّلها' : 'No, change it')),
        TextButton(onPressed: () => Navigator.pop(context, true), child: Text(isArabic ? 'أيوه، ضيفها' : 'Yes, add it')),
      ],
    );
  }
}
