import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import 'diet_api.dart';
import 'diet_discard_dialog.dart';
import 'diet_draft.dart';
import 'diet_foods.dart';
import 'diet_load_failed.dart';
import 'diet_plate_editor.dart';
import 'diet_editor_strings.dart';

typedef RoomForMeal = int? Function(Set<int> days);

/// Writes or changes one meal: its foods, then what is optional (a swap, a note, the days),
/// closed until the coach opens it. [room]: the calories the chosen days have for this meal, null
/// when that is not known. [onlyDay]: the change is for that day, so no days to pick.
/// Null when the coach closes it without "Done".
Future<MealDraft?> showDietMealSheet(BuildContext context, MealDraft meal, {required RoomForMeal room, int? onlyDay}) =>
    showModalBottomSheet<MealDraft>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      // A tap beside the sheet or a drag must not lose a written meal: ✕ and Back ask first.
      isDismissible: false,
      enableDrag: false,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheetContext).bottom),
        child: FractionallySizedBox(heightFactor: 0.95, child: _MealSheet(meal: meal.copy(), room: room, onlyDay: onlyDay)),
      ),
    );

class _MealSheet extends ConsumerStatefulWidget {
  final MealDraft meal;
  final RoomForMeal room;
  final int? onlyDay;

  const _MealSheet({required this.meal, required this.room, required this.onlyDay});

  @override
  ConsumerState<_MealSheet> createState() => _MealSheetState();
}

class _MealSheetState extends ConsumerState<_MealSheet> {
  final _search = TextEditingController();
  final _swapSearch = TextEditingController();
  late final PlateDraft _swap = _meal.swap ?? PlateDraft();

  MealDraft get _meal => widget.meal;

  bool _dirty = false;

  /// The search field holding text that fits several foods when the coach tapped "Done".
  TextEditingController? _unclear;

  void _changed() => setState(() {
        _dirty = true;
        _unclear = null;
      });

  void _searched() => setState(() => _unclear = null);

  static bool _isTyping(TextEditingController search) => search.text.trim().isNotEmpty;

  bool get _hasFood => _meal.plate.foods.isNotEmpty || _isTyping(_search);

  bool get _canClose => !_dirty && !_isTyping(_search) && !_isTyping(_swapSearch);

  @override
  void dispose() {
    _search.dispose();
    _swapSearch.dispose();
    super.dispose();
  }

  void _done(DietFoodFinder finder) {
    for (final (search, plate) in [(_search, _meal.plate), (_swapSearch, _swap)]) {
      if (!_takeTyped(search, plate, finder)) return setState(() => _unclear = search);
    }
    _meal.swap = _swap.foods.isEmpty ? null : _swap;
    Navigator.pop(context, _meal);
  }

  /// A food typed and not yet added is part of the meal too. False when it fits several foods.
  static bool _takeTyped(TextEditingController search, PlateDraft plate, DietFoodFinder finder) {
    if (!_isTyping(search)) return true;
    final food = finder.read(search.text);
    if (food == null) return false;
    plate.foods.add(food);
    search.clear();
    return true;
  }

  Future<void> _askToClose(DietEditorStrings s) async {
    final navigator = Navigator.of(context);
    if (await confirmDiscard(context, s) && mounted) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final s = DietEditorStrings(isArabic);
    final foods = ref.watch(dietFoodsProvider);
    final finder = DietFoodFinder(foods.valueOrNull ?? const []);
    return PopScope(
      canPop: _canClose,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _askToClose(s);
      },
      child: Directionality(
        textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
        child: Column(children: [
          _header(context, s),
          if (foods.isLoading) const LinearProgressIndicator(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                if (foods.hasError && !foods.isLoading)
                  DietLoadFailed(s: s, onRetry: () => ref.invalidate(dietFoodsProvider)),
                _plateEditor(s, finder, _meal.plate, _search),
                const SizedBox(height: 8),
                _swapSection(s, finder),
                _noteSection(s),
                if (widget.onlyDay == null) _DaysSection(days: _meal.days, s: s, onChanged: _changed),
                _typeSection(s),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const Key('diet-meal-done'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: _hasFood && _meal.days.isNotEmpty ? () => _done(finder) : null,
                child: Text(s.done),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _header(BuildContext context, DietEditorStrings s) => Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 4, 4),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                [s.title(_meal.type), if (_meal.days.isNotEmpty) s.days(_meal.days)].join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              _numbers(context, s),
            ]),
          ),
          IconButton(icon: const Icon(Icons.close), tooltip: s.close, onPressed: () => Navigator.maybePop(context)),
        ]),
      );

  /// What the meal adds up to, and what it leaves of the day's target.
  Widget _numbers(BuildContext context, DietEditorStrings s) {
    final text = Theme.of(context).textTheme.bodySmall;
    final calories = _meal.plate.calories;
    final room = widget.room(_meal.days);
    // A typed food has no calories, so what it leaves is not known.
    final left = room == null || _meal.plate.foods.any((f) => f.isTyped) ? null : room - calories.round();
    return Wrap(spacing: 8, children: [
      if (calories > 0)
        Text(
          s.energy(_meal.plate.energy),
          key: const Key('diet-meal-energy'),
          style: text?.copyWith(fontWeight: FontWeight.w700, color: context.goodText),
        ),
      if (left != null)
        Text(
          s.leftInDay(left),
          key: const Key('diet-meal-left'),
          style: left < 0 ? text?.copyWith(fontWeight: FontWeight.w700, color: context.linkText) : text,
        ),
    ]);
  }

  Widget _plateEditor(DietEditorStrings s, DietFoodFinder finder, PlateDraft plate, TextEditingController search) => DietPlateEditor(
        plate: plate,
        mealType: _meal.type,
        finder: finder,
        search: search,
        s: s,
        onChanged: _changed,
        onSearch: _searched,
        askToPick: _unclear == search,
      );

  Widget _swapSection(DietEditorStrings s, DietFoodFinder finder) => _Optional(
        title: s.swapSection,
        none: s.none,
        value: [for (final f in _swap.foods) f.displayName(s.isArabic)].join(' · '),
        child: _plateEditor(s, finder, _swap, _swapSearch),
      );

  Widget _noteSection(DietEditorStrings s) => _Optional(
        title: s.noteField,
        none: s.none,
        value: _meal.note,
        child: TextFormField(
          key: const Key('diet-meal-note'),
          initialValue: _meal.note,
          maxLength: 500,
          minLines: 1,
          maxLines: 3,
          decoration: InputDecoration(hintText: s.noteHint, counterText: ''),
          onChanged: (v) {
            _meal.note = v;
            _changed();
          },
        ),
      );

  Widget _typeSection(DietEditorStrings s) => _Optional(
        title: s.typeSection,
        none: s.none,
        value: s.mealType(_meal.type),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: Wrap(spacing: 8, runSpacing: 4, children: [
            for (final type in mealTypes)
              ChoiceChip(
                label: Text(s.mealType(type)),
                selected: _meal.type == type,
                onSelected: (_) {
                  _meal.type = type;
                  _changed();
                },
              ),
          ]),
        ),
      );
}

/// A closed row with a down arrow, showing what it holds at its end.
class _Optional extends StatelessWidget {
  final String title;
  final String value;

  /// Said when [value] is empty.
  final String none;
  final Widget child;

  const _Optional({required this.title, required this.value, required this.none, required this.child});

  @override
  Widget build(BuildContext context) => ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 12),
        shape: const Border(),
        collapsedShape: const Border(),
        textColor: Theme.of(context).colorScheme.onSurface,
        iconColor: context.mutedText,
        collapsedIconColor: context.mutedText,
        maintainState: true,
        title: Row(children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value.trim().isEmpty ? none : value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ]),
        children: [child],
      );
}

class _DaysSection extends StatelessWidget {
  final Set<int> days;
  final DietEditorStrings s;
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
        none: s.none,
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
