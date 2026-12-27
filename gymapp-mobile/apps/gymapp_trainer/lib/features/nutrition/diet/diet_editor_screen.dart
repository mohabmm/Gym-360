import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../clients/presentation/providers/client_providers.dart';
import 'diet_api.dart';
import 'diet_choice_sheet.dart';
import 'diet_day_hero.dart';
import 'diet_destination.dart';
import 'diet_details_sheet.dart';
import 'diet_discard_dialog.dart';
import 'diet_draft.dart';
import 'diet_meal_card.dart';
import 'diet_meal_sheet.dart';
import 'diet_editor_strings.dart';

/// The coach writes a diet meal by meal, or changes one: a client's, which saving sends to their
/// app, or a template of the coach's own.
class DietEditorScreen extends ConsumerStatefulWidget {
  final DietDestination destination;
  final DietDraft draft;

  DietEditorScreen({super.key, required String clientId, required this.draft}) : destination = ClientDestination(clientId);

  const DietEditorScreen.template(TemplateDestination template, {super.key, required this.draft}) : destination = template;

  @override
  ConsumerState<DietEditorScreen> createState() => _DietEditorScreenState();
}

class _DietEditorScreenState extends ConsumerState<DietEditorScreen> {
  /// The day open on the week strip.
  int _day = DateTime.now().weekday % 7;

  /// The coach picked a day on the strip, so a change may be meant for it alone.
  bool _pickedDay = false;
  bool _changed = false;
  bool _busy = false;

  DietDraft get _draft => widget.draft;

  DietDestination get _to => widget.destination;

  /// The client's first name, once their page has loaded it.
  String? get _clientName {
    final to = _to;
    if (to is! ClientDestination) return null;
    final name = ref.watch(clientDetailProvider(to.clientId)).valueOrNull?.user.firstName.trim();
    return name == null || name.isEmpty ? null : name;
  }

  DietEditorStrings get _s => DietEditorStrings(Localizations.localeOf(context).languageCode == 'ar');

  void _edit(VoidCallback change) => setState(() {
        change();
        _changed = true;
      });

  /// The meal as the coach left it; null when they closed it.
  Future<MealDraft?> _open(MealDraft meal, {MealDraft? inPlaceOf, int? onlyDay}) {
    ScaffoldMessenger.of(context).clearSnackBars();
    return showDietMealSheet(
      context,
      meal,
      room: (days) => _draft.roomFor(inPlaceOf ?? meal, days),
      onlyDay: onlyDay,
    );
  }

  Future<void> _editDetails() async {
    final details = await showDietDetailsSheet(context, _draft, nameHelp: _to.nameHelp(_s));
    if (details == null || details == (name: _draft.name, target: _draft.targetCalories)) return;
    _edit(() => _draft
      ..name = details.name
      ..targetCalories = details.target);
  }

  /// A new meal is for every day, or for the open day when the coach writes day by day.
  Set<int> get _daysOfNewMeal => _draft.isEveryDay ? {...weekFromSaturday} : {_day};

  Future<void> _addMeal(String type) async {
    final meal = await _open(MealDraft(type: type, days: _daysOfNewMeal));
    if (meal == null) return;
    _edit(() => _draft.add(meal));
    _openADayOf(meal);
  }

  /// With one day open, a meal of several days is changed there only or on all of them: the coach says
  /// which. Before they pick a day, a plan that is the same every day is changed as a whole.
  Future<void> _tapMeal(MealDraft meal) async {
    final isWhole = _draft.isEveryDay && !_pickedDay;
    if (isWhole || meal.days.length == 1) return _editMeal(meal);
    final onlyHere = await showDietChoice<bool>(context, choices: [
      (true, _s.on(_day).edit),
      (false, _s.editAllDays(meal.days)),
    ]);
    if (onlyHere == null || !mounted) return;
    await (onlyHere ? _editOn(_day, meal) : _editMeal(meal));
  }

  Future<void> _editMeal(MealDraft meal) async {
    final edited = await _open(meal);
    if (edited == null) return;
    _edit(() => _draft.replace(meal, edited));
    _openADayOf(edited);
  }

  /// Changes [meal] on [day] and leaves its other days as they are.
  Future<void> _editOn(int day, MealDraft meal) async {
    final edited = await _open(meal.copy(onDays: {day}), inPlaceOf: meal, onlyDay: day);
    if (edited == null) return;
    _edit(() => _draft.replace(_draft.splitOff(meal, day), edited));
    _openADayOf(edited);
  }

  void _openADayOf(MealDraft meal) {
    if (!meal.days.contains(_day)) setState(() => _day = weekFromSaturday.firstWhere(meal.days.contains));
  }

  void _remove(MealDraft meal) {
    final at = _draft.meals.indexOf(meal);
    _edit(() => _draft.meals.removeAt(at));
    _offerUndo(() => _draft.meals.insert(at.clamp(0, _draft.meals.length), meal));
  }

  void _removeOn(int day, MealDraft meal) {
    _edit(() => meal.days.remove(day));
    _offerUndo(() => meal.days.add(day));
  }

  /// Puts back only what was removed, and only for a few seconds: what was written since stays.
  void _offerUndo(VoidCallback putBack) => ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(
      content: Text(_s.mealRemoved),
      persist: false,
      action: SnackBarAction(
        label: _s.undo,
        onPressed: () {
          if (mounted) setState(putBack);
        },
      ),
    ));

  /// A meal of several days can be changed or removed on the open day alone.
  List<(String, VoidCallback)> _actionsFor(MealDraft meal) {
    final s = _s;
    if (meal.days.length == 1) return [(s.removeMeal, () => _remove(meal))];
    return [
      (s.on(_day).edit, () => _editOn(_day, meal)),
      (s.on(_day).remove, () => _removeOn(_day, meal)),
      (s.removeAllDays, () => _remove(meal)),
    ];
  }

  /// A new template has no name until it is worth keeping: it is asked for once, here.
  Future<bool> _isNamed() async {
    if (_draft.name.trim().isEmpty && _draft.meals.isNotEmpty) await _editDetails();
    return _draft.name.trim().isNotEmpty || _draft.meals.isEmpty;
  }

  Future<void> _save() async {
    final s = _s;
    if (!await _isNamed() || !mounted) return;
    if (!_draft.isValid) return _snack(_draft.isTargetValid ? s.incomplete : s.targetRange);
    setState(() => _busy = true);
    try {
      await _to.save(ref, _draft);
      if (!mounted) return;
      _snack(_to.savedText(s, _draft));
      setState(() => _changed = _busy = false);
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) _snack(e.statusCode == 403 ? s.notYourClient : s.failed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _snack(String text) => ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _askToLeave() async {
    final navigator = Navigator.of(context);
    if (!await confirmDiscard(context, _s) || !mounted) return;
    setState(() => _changed = false);
    navigator.pop(false);
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    // Loads the foods while the coach is still on this page, before the first meal is opened.
    ref.watch(dietFoodsProvider);
    final client = _clientName;
    return PopScope(
      // While it is being saved too: leaving then would hide whether it was, and invite saving it twice.
      canPop: !_changed && !_busy,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && !_busy) _askToLeave();
      },
      child: RtlScaffold(
        isArabic: s.isArabic,
        appBar: _appBar(s, client),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: DietDayHero(draft: _draft, day: _day, s: s, onSetTarget: _editDetails),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                WeekStrip(
                  selected: _day,
                  onPick: (day) => setState(() {
                    _day = day;
                    _pickedDay = true;
                  }),
                  shortName: s.weekdayShort,
                  fullName: s.weekday,
                ),
                const SizedBox(height: 8),
                ..._meals(context, s),
              ],
            ),
          ),
        ]),
        bottomNavigationBar: _saveBar(s, client),
      ),
    );
  }

  /// "خطة محمود" once the client is loaded, or that it is a template, over the plan's name.
  AppBar _appBar(DietEditorStrings s, String? client) => AppBar(
        title: TwoLineTitle(_to.title(s, _draft, client), _draft.name),
        actions: [
          IconButton(
            key: const Key('diet-details'),
            tooltip: s.planDetails,
            onPressed: _editDetails,
            icon: const Icon(Icons.edit_rounded, size: 22),
          ),
        ],
      );

  List<Widget> _meals(BuildContext context, DietEditorStrings s) {
    final everyDay = _draft.isEveryDay;
    final missing = _draft.missingOn(_day);
    final places = _draft.placesOn(_day);
    return [
      Text(everyDay ? s.sameEveryDay : s.on(_day).meals, style: Theme.of(context).textTheme.bodySmall),
      const SizedBox(height: 10),
      if (places.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(s.noMealsThisDay)),
      for (final (type, meal) in places)
        meal == null
            ? DietMissingMealCard(
                type: type,
                s: s,
                isNext: type == missing.first,
                left: missing.length == 1 && !_draft.hasTypedOn(_day) ? _draft.leftOn(_day) : null,
                onWrite: () => _addMeal(type),
              )
            : DietMealCard(
                key: ObjectKey(meal),
                meal: meal,
                s: s,
                showDays: !everyDay,
                onEdit: () => _tapMeal(meal),
                actions: _actionsFor(meal),
              ),
      if (!_daysOfNewMeal.any(_draft.isFullOn)) _addButtons(context, s, missing),
    ];
  }

  /// A snack, and any meal that has no place of its own above.
  Widget _addButtons(BuildContext context, DietEditorStrings s, List<String> missing) => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final type in mealTypes)
          if (!missing.contains(type) && (type == 'snack' || !_draft.isFromScratch))
            OutlinedButton.icon(
              key: Key('diet-add-$type'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 44),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                foregroundColor: context.linkText,
                side: BorderSide(color: Theme.of(context).dividerColor),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () => _addMeal(type),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(s.mealType(type)),
            ),
      ]);

  /// Quiet while main meals are missing, so the coach finishes the day first; it can still be sent.
  /// As wide as the page above it on a tablet, not across the whole iPad.
  Widget _saveBar(DietEditorStrings s, String? client) {
    final make = _draft.isWeekWritten ? FilledButton.new : FilledButton.tonal;
    return TabletBar(
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: make(
            key: const Key('diet-save'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: _busy || (_draft.isEdit && !_changed) ? null : _save,
            child: _busy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(_to.saveLabel(s, _draft, client)),
          ),
        ),
      ),
    );
  }
}
