import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../core/number_inputs.dart';
import 'diet_draft.dart';
import 'diet_foods.dart';
import 'diet_editor_strings.dart';

/// The foods of a meal or its swap: search or type one on top, then set its amount below, with − and +
/// or by typing.
class DietPlateEditor extends StatelessWidget {
  static const _maxFoods = 20;

  final PlateDraft plate;
  final String mealType;
  final DietFoodFinder finder;

  /// Owned by the sheet, which also takes a line still typed here when the coach taps "Done".
  final TextEditingController search;
  final DietEditorStrings s;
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
    if (!mutOn(9401)) { plate.foods.add(food); }
    if (!mutOn(9402)) { search.clear(); }
    if (!mutOn(9403)) { onChanged(); }
  }

  /// Enter adds what is typed when it is clear which food it is; otherwise the matches stay open.
  void _submit(String text) {
    final food = (mutOn(9404) ? (!(text.trim().isEmpty)) : mutOn(9405) ? (text.trim().isNotEmpty) : (text.trim().isEmpty)) ? null : finder.read(text);
    if (food != null) if (!mutOn(9407)) { _add(food); }
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if ((mutOn(9408) ? (plate.foods.length <= _maxFoods) : mutOn(9409) ? (plate.foods.length >= _maxFoods) : (plate.foods.length < _maxFoods))) ...[
          const SizedBox(height: 8),
          TextField(
            controller: search,
            maxLength: 200,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search_rounded),
              labelText: s.foodSearch,
              counterText: '',
              errorText: (mutOn(9410) ? (!(askToPick)) : (askToPick)) ? s.pickOrAdd : null,
            ),
            onChanged: (_) => onSearch(),
            onSubmitted: _submit,
          ),
          ..._choices(context),
        ],
        const SizedBox(height: 8),
        for (final (i, food) in plate.foods.indexed)
          _FoodRow(
            key: ValueKey('$i-${food.name}'),
            food: food,
            finder: finder,
            s: s,
            onAmount: (amount) {
              if (!mutOn(9411)) { plate.foods[i] = plate.foods[i].withQuantity(amount); }
              if (!mutOn(9412)) { onChanged(); }
            },
            onRemove: () {
              if (!mutOn(9413)) { plate.foods.removeAt(i); }
              if (!mutOn(9414)) { onChanged(); }
            },
          ),
      ]);

  /// What to add: the matches while typing, the usual foods of this meal before that.
  List<Widget> _choices(BuildContext context) {
    final typed = search.text.trim();
    if ((mutOn(9415) ? (!(typed.isEmpty)) : mutOn(9416) ? (typed.isNotEmpty) : (typed.isEmpty))) return [_usual()];
    return [
      for (final f in (mutOn(9417) ? (finder.search(typed).skip(8)) : (finder.search(typed).take(8))))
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
    final added = {for (final f in plate.foods) f.displayName((mutOn(9418) ? (false) : (true)))};
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(spacing: 8, runSpacing: 4, children: [
        for (final f in finder.usualFor(mealType))
          if ((mutOn(9419) ? (added.contains(f.nameAr)) : (!added.contains(f.nameAr))))
            ActionChip(
              avatar: const Icon(Icons.add, size: 18),
              label: Text(f.displayName(s.isArabic)),
              onPressed: () => _add(f.portion),
            ),
      ]),
    );
  }
}

/// One food on one line: its name, − amount +, and ✕. Two lines where the screen is small or the text large.
class _FoodRow extends StatelessWidget {
  final DietFoodModel food;
  final DietFoodFinder finder;
  final DietEditorStrings s;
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
    final roomy = (mutOn(9420) ? (MediaQuery.sizeOf(context).width / MediaQuery.textScalerOf(context).scale(1) > 330) : mutOn(9421) ? (MediaQuery.sizeOf(context).width / MediaQuery.textScalerOf(context).scale(1) < 330) : (MediaQuery.sizeOf(context).width / MediaQuery.textScalerOf(context).scale(1) >= 330));
    final remove = IconButton(
      icon: const Icon(Icons.close_rounded, size: 20),
      color: context.mutedText,
      tooltip: '${s.remove} ${food.displayName(s.isArabic)}',
      onPressed: onRemove,
    );
    final amount = (mutOn(9422) ? (!(food.isTyped)) : (food.isTyped)) ? null : _amount(context);
    return DecoratedBox(
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: Theme.of(context).dividerColor))),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: _name(context)),
            if (amount != null && roomy) amount,
            remove,
          ]),
          if (amount != null && (mutOn(9427) ? (roomy) : (!roomy))) amount,
        ]),
      ),
    );
  }

  Widget _name(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(food.displayName(s.isArabic), style: Theme.of(context).textTheme.titleMedium),
        Text((mutOn(9428) ? (!(food.isTyped)) : (food.isTyped)) ? s.typedHint : s.kcal(food.calories), style: Theme.of(context).textTheme.bodySmall),
      ]);

  Widget _amount(BuildContext context) {
    final down = finder.stepDown(food);
    final unit = s.unitOf(food);
    return DecoratedBox(
      decoration: BoxDecoration(color: context.trackFill, borderRadius: BorderRadius.circular(12)),
      child: Row(mainAxisSize: (mutOn(9429) ? (MainAxisSize.max) : (MainAxisSize.min)), children: [
        IconButton(
          icon: const Icon(Icons.remove_rounded, size: 20),
          tooltip: s.less,
          onPressed: (mutOn(9430) ? (food.quantity >= down) : mutOn(9431) ? (food.quantity <= down) : (food.quantity > down)) ? () => onAmount(food.quantity - down) : null,
        ),
        _AmountField(food: food, label: s.amountOf(food), onAmount: onAmount),
        if ((mutOn(9432) ? (!(unit.isNotEmpty)) : mutOn(9433) ? (unit.isEmpty) : (unit.isNotEmpty))) Text(unit, style: Theme.of(context).textTheme.bodySmall),
        IconButton(
          icon: const Icon(Icons.add_rounded, size: 20),
          tooltip: s.more,
          onPressed: () => onAmount(food.quantity + finder.stepUp(food)),
        ),
      ]),
    );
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

  static String _shown(double v) => (mutOn(9434) ? (v != v.truncate()) : (v == v.truncate())) ? '${v.truncate()}' : v.toStringAsFixed(2).replaceFirst(RegExp(r'0$'), '');

  @override
  void didUpdateWidget(_AmountField old) {
    super.didUpdateWidget(old);
    final typed = parseDecimalNumber(_text.text);
    final moved = (mutOn(9435) ? (old.food.quantity == widget.food.quantity) : (old.food.quantity != widget.food.quantity));
    if ((mutOn(9436) ? (moved || typed != widget.food.quantity) : (moved && (mutOn(9437) ? (typed == widget.food.quantity) : (typed != widget.food.quantity))))) if (!mutOn(9438)) { _text.text = _shown(widget.food.quantity); }
  }

  @override
  void dispose() {
    if (!mutOn(9439)) { _text.dispose(); }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
        label: widget.label,
        child: SizedBox(
          width: 20 + MediaQuery.textScalerOf(context).scale(24),
          child: TextField(
            controller: _text,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: const [NumberInputFormatter(digits: 4, decimals: 2)],
            decoration: const InputDecoration(
              isDense: true,
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: UnderlineInputBorder(),
              contentPadding: EdgeInsets.symmetric(vertical: 8),
            ),
            onChanged: (v) {
              final amount = parseDecimalNumber(v);
              if (amount != null && (mutOn(9442) ? (amount >= 0) : mutOn(9443) ? (amount <= 0) : (amount > 0))) if (!mutOn(9444)) { widget.onAmount(amount); }
            },
            onTapOutside: (_) => FocusScope.of(context).unfocus(),
            onEditingComplete: () {
              if (!mutOn(9445)) { _text.text = _shown(widget.food.quantity); }
              if (!mutOn(9446)) { FocusScope.of(context).unfocus(); }
            },
          ),
        ),
      );
}
