import 'package:flutter/material.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../core/number_inputs.dart';
import 'diet_draft.dart';
import 'diet_foods.dart';
import 'trainer_diet_strings.dart';

/// The foods of a meal or its swap: search or type one, then set its amount with − and + or by typing.
class DietPlateEditor extends StatelessWidget {
  static const _maxFoods = 20;

  final PlateDraft plate;
  final String mealType;
  final DietFoodFinder finder;

  /// Owned by the sheet, which also takes a line still typed here when the coach taps "Done".
  final TextEditingController search;
  final TrainerDietStrings s;
  final VoidCallback onChanged;

  /// The text changed, not the plate.
  final VoidCallback onSearch;

  /// What is typed fits several foods and the coach tried to go on: they pick one.
  final bool askToPick;

  const DietPlateEditor({
    super.key,
    required this.plate,
    required this.mealType,
    required this.finder,
    required this.search,
    required this.s,
    required this.onChanged,
    required this.onSearch,
    this.askToPick = false,
  });

  void _add(DietFoodModel food) {
    plate.foods.add(food);
    search.clear();
    onChanged();
  }

  /// Enter adds what is typed when it is clear which food it is; otherwise the matches stay open.
  void _submit(String text) {
    final food = text.trim().isEmpty ? null : finder.read(text);
    if (food != null) _add(food);
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < plate.foods.length; i++)
          _FoodRow(
            key: ValueKey('$i-${plate.foods[i].name}'),
            food: plate.foods[i],
            finder: finder,
            s: s,
            onAmount: (amount) {
              plate.foods[i] = plate.foods[i].withQuantity(amount);
              onChanged();
            },
            onRemove: () {
              plate.foods.removeAt(i);
              onChanged();
            },
          ),
        if (plate.foods.length < _maxFoods) ...[
          const SizedBox(height: 8),
          TextField(
            controller: search,
            maxLength: 200,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              labelText: s.foodSearch,
              counterText: '',
              errorText: askToPick ? s.pickOrAdd : null,
            ),
            onChanged: (_) => onSearch(),
            onSubmitted: _submit,
          ),
          ..._choices(context),
        ],
      ]);

  /// What to add: the matches while typing, the usual foods of this meal before that.
  List<Widget> _choices(BuildContext context) {
    final typed = search.text.trim();
    if (typed.isEmpty) return [_usual()];
    return [
      for (final f in finder.search(typed).take(8))
        ListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          leading: const Icon(Icons.add),
          title: Text(f.displayName(s.isArabic)),
          subtitle: Text('${s.amount(f.portion)} · ${s.kcal(f.portion.calories)}'),
          onTap: () => _add(f.portion),
        ),
      ListTile(
        key: const Key('diet-food-typed'),
        contentPadding: EdgeInsets.zero,
        dense: true,
        leading: const Icon(Icons.edit_outlined),
        title: Text(s.addTyped(typed)),
        subtitle: Text(s.typedHint),
        onTap: () => _add(DietFoodModel.typed(typed)),
      ),
    ];
  }

  Widget _usual() {
    final added = {for (final f in plate.foods) f.displayName(true)};
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(spacing: 8, runSpacing: 4, children: [
        for (final f in finder.usualFor(mealType))
          if (!added.contains(f.nameAr))
            ActionChip(
              avatar: const Icon(Icons.add, size: 18),
              label: Text(f.displayName(s.isArabic)),
              onPressed: () => _add(f.portion),
            ),
      ]),
    );
  }
}

class _FoodRow extends StatelessWidget {
  final DietFoodModel food;
  final DietFoodFinder finder;
  final TrainerDietStrings s;
  final ValueChanged<double> onAmount;
  final VoidCallback onRemove;

  const _FoodRow({
    super.key,
    required this.food,
    required this.finder,
    required this.s,
    required this.onAmount,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).textTheme.bodySmall;
    final down = finder.stepDown(food);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(food.displayName(s.isArabic), style: Theme.of(context).textTheme.titleSmall),
            Text(food.isTyped ? s.typedHint : s.kcal(food.calories), style: muted),
          ]),
        ),
        IconButton(icon: const Icon(Icons.close), tooltip: '${s.remove} ${food.displayName(s.isArabic)}', onPressed: onRemove),
      ]),
      if (!food.isTyped)
        Row(children: [
          IconButton.filledTonal(
            icon: const Icon(Icons.remove),
            tooltip: s.less,
            onPressed: food.quantity > down ? () => onAmount(food.quantity - down) : null,
          ),
          SizedBox(width: 72, child: _AmountField(food: food, label: s.amountOf(food), onAmount: onAmount)),
          IconButton.filledTonal(icon: const Icon(Icons.add), tooltip: s.more, onPressed: () => onAmount(food.quantity + finder.stepUp(food))),
          const SizedBox(width: 8),
          Text(s.unit(food.unit), style: muted),
        ]),
      const Divider(height: 12),
    ]);
  }
}

/// The amount, typed or moved by − and +: the text follows the buttons, and an empty or zero
/// field keeps the last amount.
class _AmountField extends StatefulWidget {
  final DietFoodModel food;
  final String label;
  final ValueChanged<double> onAmount;

  const _AmountField({required this.food, required this.label, required this.onAmount});

  @override
  State<_AmountField> createState() => _AmountFieldState();
}

class _AmountFieldState extends State<_AmountField> {
  late final _text = TextEditingController(text: _shown(widget.food.quantity));

  static String _shown(double v) => v == v.truncate() ? '${v.truncate()}' : v.toStringAsFixed(2).replaceFirst(RegExp(r'0$'), '');

  @override
  void didUpdateWidget(_AmountField old) {
    super.didUpdateWidget(old);
    final typed = parseDecimalNumber(_text.text);
    final moved = old.food.quantity != widget.food.quantity;
    if (moved && typed != widget.food.quantity) _text.text = _shown(widget.food.quantity);
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
        label: widget.label,
        child: TextField(
          controller: _text,
          textAlign: TextAlign.center,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: const [NumberInputFormatter(digits: 4, decimals: 2)],
          decoration: const InputDecoration(isDense: true),
          onChanged: (v) {
            final amount = parseDecimalNumber(v);
            if (amount != null && amount > 0) widget.onAmount(amount);
          },
          onTapOutside: (_) => FocusScope.of(context).unfocus(),
          onEditingComplete: () {
            _text.text = _shown(widget.food.quantity);
            FocusScope.of(context).unfocus();
          },
        ),
      );
}
