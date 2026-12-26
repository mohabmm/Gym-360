import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'diet_api.dart';
import 'diet_draft.dart';
import 'diet_foods.dart';
import 'diet_plate_editor.dart';
import 'trainer_diet_strings.dart';

/// Writes or changes one meal: its foods, then what is optional (a swap, a note, the days),
/// closed until the coach opens it. Null when the coach closes it without "Done".
Future<MealDraft?> showDietMealSheet(BuildContext context, MealDraft meal) => showModalBottomSheet<MealDraft>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      // A tap beside the sheet or a drag must not lose a written meal: ✕ closes it.
      isDismissible: false,
      enableDrag: false,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheetContext).bottom),
        child: FractionallySizedBox(heightFactor: 0.95, child: _MealSheet(meal: meal.copy())),
      ),
    );

class _MealSheet extends ConsumerStatefulWidget {
  final MealDraft meal;

  const _MealSheet({required this.meal});

  @override
  ConsumerState<_MealSheet> createState() => _MealSheetState();
}

class _MealSheetState extends ConsumerState<_MealSheet> {
  final _search = TextEditingController();
  final _swapSearch = TextEditingController();
  late final PlateDraft _swap = _meal.swap ?? PlateDraft();

  MealDraft get _meal => widget.meal;

  void _changed() => setState(() {});

  bool get _hasFood => _meal.plate.foods.isNotEmpty || _search.text.trim().isNotEmpty;

  @override
  void dispose() {
    _search.dispose();
    _swapSearch.dispose();
    super.dispose();
  }

  void _done(DietFoodFinder finder) {
    _takeTyped(_search, _meal.plate, finder);
    _takeTyped(_swapSearch, _swap, finder);
    _meal.swap = _swap.foods.isEmpty ? null : _swap;
    Navigator.pop(context, _meal);
  }

  /// A food typed and not yet added is part of the meal too.
  static void _takeTyped(TextEditingController search, PlateDraft plate, DietFoodFinder finder) {
    if (search.text.trim().isNotEmpty) plate.foods.add(finder.read(search.text));
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final s = TrainerDietStrings(isArabic);
    final finder = DietFoodFinder(ref.watch(dietFoodsProvider).valueOrNull ?? const []);
    return Directionality(
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Column(children: [
        _header(context, s),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: [
              Wrap(spacing: 8, children: [
                for (final type in mealTypes)
                  ChoiceChip(
                    label: Text(s.mealType(type)),
                    selected: _meal.type == type,
                    onSelected: (_) => setState(() => _meal.type = type),
                  ),
              ]),
              const SizedBox(height: 8),
              DietPlateEditor(
                  plate: _meal.plate, mealType: _meal.type, finder: finder, search: _search, s: s, onChanged: _changed),
              const SizedBox(height: 8),
              _swapSection(s, finder),
              _noteSection(s),
              _DaysSection(days: _meal.days, s: s, onChanged: _changed),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const Key('diet-meal-done'),
              onPressed: _hasFood && _meal.days.isNotEmpty ? () => _done(finder) : null,
              child: Text(s.done),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _header(BuildContext context, TrainerDietStrings s) => Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 4, 4),
        child: Row(children: [
          Expanded(child: Text(s.mealType(_meal.type), style: Theme.of(context).textTheme.titleLarge)),
          if (_meal.plate.calories > 0) Text(s.kcal(_meal.plate.calories), key: const Key('diet-meal-kcal')),
          IconButton(icon: const Icon(Icons.close), tooltip: s.close, onPressed: () => Navigator.pop(context)),
        ]),
      );

  Widget _swapSection(TrainerDietStrings s, DietFoodFinder finder) => _Optional(
        title: s.swapSection,
        value: [for (final f in _swap.foods) f.displayName(s.isArabic)].join(' · '),
        child: DietPlateEditor(
            plate: _swap, mealType: _meal.type, finder: finder, search: _swapSearch, s: s, onChanged: _changed),
      );

  Widget _noteSection(TrainerDietStrings s) => _Optional(
        title: s.noteField,
        value: _meal.note,
        child: TextFormField(
          key: const Key('diet-meal-note'),
          initialValue: _meal.note,
          maxLength: 500,
          minLines: 1,
          maxLines: 3,
          decoration: InputDecoration(hintText: s.noteHint, counterText: ''),
          onChanged: (v) => setState(() => _meal.note = v),
        ),
      );
}

/// A closed row with a down arrow, showing what it holds.
class _Optional extends StatelessWidget {
  final String title;
  final String value;
  final Widget child;

  const _Optional({required this.title, required this.value, required this.child});

  @override
  Widget build(BuildContext context) => ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 12),
        shape: const Border(),
        maintainState: true,
        title: Text(title),
        subtitle: value.trim().isEmpty ? null : Text(value, maxLines: 1, overflow: TextOverflow.ellipsis),
        children: [child],
      );
}

class _DaysSection extends StatelessWidget {
  final Set<int> days;
  final TrainerDietStrings s;
  final VoidCallback onChanged;

  const _DaysSection({required this.days, required this.s, required this.onChanged});

  void _set(Iterable<int> chosen) {
    final next = {...chosen};
    days
      ..clear()
      ..addAll(next);
    onChanged();
  }

  bool get _every => days.length == weekFromSaturday.length;

  @override
  Widget build(BuildContext context) => _Optional(
        title: s.daysSection,
        value: s.days(days),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: Wrap(spacing: 8, runSpacing: 4, children: [
            FilterChip(label: Text(s.everyDay), selected: _every, onSelected: (on) => _set(on ? weekFromSaturday : const [])),
            for (final day in weekFromSaturday)
              FilterChip(
                label: Text(s.weekday(day)),
                selected: days.contains(day),
                onSelected: (on) => _set(on ? {...days, day} : days.difference({day})),
              ),
          ]),
        ),
      );
}
