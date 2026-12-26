import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../core/number_inputs.dart';
import 'diet_api.dart';
import 'diet_draft.dart';
import 'diet_meal_card.dart';
import 'diet_meal_sheet.dart';
import 'trainer_diet_strings.dart';

/// The coach writes a client's diet meal by meal, or changes the one they follow. Saving sends it
/// to the client's app.
class DietEditorScreen extends ConsumerStatefulWidget {
  final String clientId;
  final DietDraft draft;

  const DietEditorScreen({super.key, required this.clientId, required this.draft});

  @override
  ConsumerState<DietEditorScreen> createState() => _DietEditorScreenState();
}

class _DietEditorScreenState extends ConsumerState<DietEditorScreen> {
  /// The day shown when the days differ.
  int _day = DateTime.now().weekday % 7;
  bool _changed = false;
  bool _busy = false;

  DietDraft get _draft => widget.draft;

  TrainerDietStrings get _s => TrainerDietStrings(Localizations.localeOf(context).languageCode == 'ar');

  void _edit(VoidCallback change) => setState(() {
        change();
        _changed = true;
      });

  /// A new meal is for every day, or for the open day when the coach writes day by day.
  Future<void> _addMeal(String type) async {
    final meal = await showDietMealSheet(context, MealDraft(type: type, days: _draft.isEveryDay ? null : {_day}));
    if (meal == null) return;
    _edit(() => _draft.add(meal));
    _openADayOf(meal);
  }

  Future<void> _editMeal(MealDraft meal) async {
    final edited = await showDietMealSheet(context, meal);
    if (edited == null) return;
    _edit(() => _draft.replace(meal, edited));
    _openADayOf(edited);
  }

  /// Changes [meal] on the open day and leaves its other days as they are.
  Future<void> _editToday(MealDraft meal) async {
    final alone = meal.copy()
      ..days.clear()
      ..days.add(_day);
    final edited = await showDietMealSheet(context, alone);
    if (edited == null) return;
    _edit(() => _draft.replace(_draft.splitOff(meal, _day), edited));
    _openADayOf(edited);
  }

  void _openADayOf(MealDraft meal) {
    if (!meal.days.contains(_day)) setState(() => _day = weekFromSaturday.firstWhere(meal.days.contains));
  }

  void _remove(MealDraft meal, {bool onlyThisDay = false}) {
    final before = [for (final m in _draft.meals) (m, {...m.days})];
    _edit(() => onlyThisDay ? meal.days.remove(_day) : _draft.meals.remove(meal));
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(
        content: Text(_s.mealRemoved),
        action: SnackBarAction(label: _s.undo, onPressed: () => _restore(before)),
      ));
  }

  void _restore(List<(MealDraft, Set<int>)> before) {
    if (!mounted) return;
    setState(() {
      _draft.meals.clear();
      for (final (meal, days) in before) {
        meal.days.addAll(days);
        _draft.meals.add(meal);
      }
    });
  }

  Future<void> _save() async {
    final s = _s;
    if (!_draft.isValid) return _snack(_draft.isTargetValid ? s.incomplete : s.targetRange);
    final navigator = Navigator.of(context);
    setState(() => _busy = true);
    try {
      await ref.read(dietApiProvider).write(clientId: widget.clientId, draft: _draft);
      _snack(_draft.isEdit ? s.edited : s.sent);
      _changed = false;
      navigator.pop(true);
    } on ApiException catch (e) {
      _snack(e.statusCode == 403 ? s.notYourClient : s.failed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _snack(String text) => ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _askToLeave() async {
    final s = _s;
    final navigator = Navigator.of(context);
    final leave = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(s.discardTitle),
        content: Text(s.discardBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, true), child: Text(s.discard)),
          FilledButton(onPressed: () => Navigator.pop(dialog, false), child: Text(s.keepWriting)),
        ],
      ),
    );
    if (leave != true || !mounted) return;
    setState(() => _changed = false);
    navigator.pop(false);
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    return PopScope(
      canPop: !_changed,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && !_busy) _askToLeave();
      },
      child: RtlScaffold(
        isArabic: s.isArabic,
        appBar: AppBar(title: Text(_draft.isEdit ? s.editDiet : s.writeTitle)),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: [
            _Header(draft: _draft, s: s, onEdit: _edit),
            const SizedBox(height: 16),
            ..._meals(context, s),
          ],
        ),
        bottomNavigationBar: _saveBar(s),
      ),
    );
  }

  List<Widget> _meals(BuildContext context, TrainerDietStrings s) {
    final everyDay = _draft.isEveryDay;
    final shown = _draft.mealsOn(_day);
    final calories = _draft.caloriesOn(_day);
    return [
      Row(children: [
        Expanded(child: Text(everyDay ? s.everyDayMeals : s.mealsOn(_day), style: Theme.of(context).textTheme.titleMedium)),
        if (calories > 0) Text(s.kcal(calories), key: const Key('diet-day-kcal')),
      ]),
      if (!everyDay) _DayChips(selected: _day, s: s, onPick: (d) => setState(() => _day = d)),
      const SizedBox(height: 4),
      if (shown.isEmpty)
        Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(everyDay ? s.noMeals : s.noMealsThisDay)),
      for (final meal in shown)
        DietMealCard(
          key: ObjectKey(meal),
          meal: meal,
          s: s,
          day: everyDay ? null : _day,
          onEdit: () => _editMeal(meal),
          onEditDay: () => _editToday(meal),
          onRemove: () => _remove(meal),
          onRemoveDay: () => _remove(meal, onlyThisDay: true),
        ),
      if (shown.length < DietDraft.maxMealsInDay)
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final type in mealTypes)
            ActionChip(
              key: Key('diet-add-$type'),
              avatar: const Icon(Icons.add, size: 18),
              label: Text(s.mealType(type)),
              onPressed: () => _addMeal(type),
            ),
        ]),
    ];
  }

  // As wide as the page above it on a tablet, not across the whole iPad.
  Widget _saveBar(TrainerDietStrings s) => TabletBar(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: FilledButton(
              key: const Key('diet-save'),
              onPressed: _busy || (_draft.isEdit && !_changed) ? null : _save,
              child: _busy
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(_draft.isEdit ? s.saveEdit : s.send),
            ),
          ),
        ),
      );
}

class _Header extends StatelessWidget {
  final DietDraft draft;
  final TrainerDietStrings s;
  final void Function(VoidCallback change) onEdit;

  const _Header({required this.draft, required this.s, required this.onEdit});

  @override
  Widget build(BuildContext context) {
    final total = draft.targetCalories == null ? draft.mealsTotal : null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextFormField(
        key: const Key('diet-name'),
        initialValue: draft.name,
        maxLength: 200,
        decoration: InputDecoration(labelText: s.planName, counterText: ''),
        onChanged: (v) => onEdit(() => draft.name = v),
      ),
      const SizedBox(height: 12),
      TextFormField(
        key: const Key('diet-target-field'),
        initialValue: draft.targetCalories?.toString() ?? '',
        keyboardType: TextInputType.number,
        inputFormatters: const [NumberInputFormatter(digits: 4)],
        decoration: InputDecoration(
          labelText: s.targetField,
          helperText: total == null ? null : s.targetFromMeals(total),
          helperMaxLines: 2,
        ),
        autovalidateMode: AutovalidateMode.onUnfocus,
        validator: (_) => draft.isTargetValid ? null : s.targetRange,
        onChanged: (v) => onEdit(() => draft.targetCalories = parseWholeNumber(v)),
      ),
    ]);
  }
}

class _DayChips extends StatelessWidget {
  final int selected;
  final TrainerDietStrings s;
  final ValueChanged<int> onPick;

  const _DayChips({required this.selected, required this.s, required this.onPick});

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final day in weekFromSaturday)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 6),
              child: ChoiceChip(label: Text(s.weekday(day)), selected: day == selected, onSelected: (_) => onPick(day)),
            ),
        ]),
      );
}
