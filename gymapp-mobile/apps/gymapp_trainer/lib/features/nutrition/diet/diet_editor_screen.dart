import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../clients/presentation/providers/client_providers.dart';
import 'diet_api.dart';
import 'diet_choice_sheet.dart';
import 'diet_day_hero.dart';
import 'diet_details_sheet.dart';
import 'diet_discard_dialog.dart';
import 'diet_draft.dart';
import 'diet_meal_card.dart';
import 'diet_meal_sheet.dart';
import 'diet_editor_strings.dart';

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
  /// The day open on the week strip.
  int _day = DateTime.now().weekday % 7;

  /// The coach picked a day on the strip, so a change may be meant for it alone.
  bool _pickedDay = false;
  bool _changed = false;
  bool _busy = false;

  DietDraft get _draft => widget.draft;

  /// The client's first name, once their page has loaded it.
  String? get _clientName {
    final name = ref.watch(clientDetailProvider(widget.clientId)).valueOrNull?.user.firstName.trim();
    return name == null || (mutOn(9306) ? (name.isNotEmpty) : (name.isEmpty)) ? null : name;
  }

  DietEditorStrings get _s => DietEditorStrings((mutOn(9307) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar')));

  void _edit(VoidCallback change) => setState(() {
        if (!mutOn(9308)) { change(); }
        if (!mutOn(9309)) { _changed = (mutOn(9310) ? (false) : (true)); }
      });

  /// The meal as the coach left it; null when they closed it.
  Future<MealDraft?> _open(MealDraft meal, {MealDraft? inPlaceOf, int? onlyDay}) {
    if (!mutOn(9311)) { ScaffoldMessenger.of(context).clearSnackBars(); }
    return showDietMealSheet(
      context,
      meal,
      room: (days) => _draft.roomFor(inPlaceOf ?? meal, days),
      onlyDay: onlyDay,
    );
  }

  Future<void> _editDetails() async {
    final details = await showDietDetailsSheet(context, _draft);
    if (details == null || (mutOn(9314) ? (details != (name: _draft.name, target: _draft.targetCalories)) : (details == (name: _draft.name, target: _draft.targetCalories)))) return;
    if (!mutOn(9315)) { _edit(() => _draft
      ..name = details.name
      ..targetCalories = details.target); }
  }

  /// A new meal is for every day, or for the open day when the coach writes day by day.
  Set<int> get _daysOfNewMeal => (mutOn(9316) ? (!(_draft.isEveryDay)) : (_draft.isEveryDay)) ? {...weekFromSaturday} : {_day};

  Future<void> _addMeal(String type) async {
    final meal = await _open(MealDraft(type: type, days: _daysOfNewMeal));
    if (meal == null) return;
    if (!mutOn(9318)) { _edit(() => _draft.add(meal)); }
    if (!mutOn(9319)) { _openADayOf(meal); }
  }

  /// With one day open, a meal of several days is changed there only or on all of them: the coach says
  /// which. Before they pick a day, a plan that is the same every day is changed as a whole.
  Future<void> _tapMeal(MealDraft meal) async {
    final isWhole = (mutOn(9320) ? (_draft.isEveryDay || !_pickedDay) : (_draft.isEveryDay && (mutOn(9321) ? (_pickedDay) : (!_pickedDay))));
    if ((mutOn(9322) ? (isWhole && meal.days.length == 1) : (isWhole || (mutOn(9323) ? (meal.days.length != 1) : (meal.days.length == 1))))) return _editMeal(meal);
    final onlyHere = await showDietChoice<bool>(context, choices: [
      ((mutOn(9324) ? (false) : (true)), _s.on(_day).edit),
      ((mutOn(9325) ? (true) : (false)), _s.editAllDays(meal.days)),
    ]);
    if (onlyHere == null || (mutOn(9328) ? (mounted) : (!mounted))) return;
    if (!mutOn(9329)) { await (onlyHere ? _editOn(_day, meal) : _editMeal(meal)); }
  }

  Future<void> _editMeal(MealDraft meal) async {
    final edited = await _open(meal);
    if (edited == null) return;
    if (!mutOn(9332)) { _edit(() => _draft.replace(meal, edited)); }
    if (!mutOn(9333)) { _openADayOf(edited); }
  }

  /// Changes [meal] on [day] and leaves its other days as they are.
  Future<void> _editOn(int day, MealDraft meal) async {
    final edited = await _open(meal.copy(onDays: {day}), inPlaceOf: meal, onlyDay: day);
    if (edited == null) return;
    if (!mutOn(9335)) { _edit(() => _draft.replace(_draft.splitOff(meal, day), edited)); }
    if (!mutOn(9336)) { _openADayOf(edited); }
  }

  void _openADayOf(MealDraft meal) {
    if ((mutOn(9337) ? (meal.days.contains(_day)) : (!meal.days.contains(_day)))) if (!mutOn(9338)) { setState(() => _day = (mutOn(9339) ? (weekFromSaturday.lastWhere(meal.days.contains)) : (weekFromSaturday.firstWhere(meal.days.contains)))); }
  }

  void _remove(MealDraft meal) {
    final at = _draft.meals.indexOf(meal);
    if (!mutOn(9340)) { _edit(() => _draft.meals.removeAt(at)); }
    if (!mutOn(9341)) { _offerUndo(() => _draft.meals.insert(at.clamp(0, _draft.meals.length), meal)); }
  }

  void _removeOn(int day, MealDraft meal) {
    if (!mutOn(9342)) { _edit(() => meal.days.remove(day)); }
    if (!mutOn(9343)) { _offerUndo(() => meal.days.add(day)); }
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
          if ((mutOn(9344) ? (!(mounted)) : (mounted))) if (!mutOn(9345)) { setState(putBack); }
        },
      ),
    ));

  /// A meal of several days can be changed or removed on the open day alone.
  List<(String, VoidCallback)> _actionsFor(MealDraft meal) {
    final s = _s;
    if ((mutOn(9346) ? (meal.days.length != 1) : (meal.days.length == 1))) return [(s.removeMeal, () => _remove(meal))];
    return [
      (s.on(_day).edit, () => _editOn(_day, meal)),
      (s.on(_day).remove, () => _removeOn(_day, meal)),
      (s.removeAllDays, () => _remove(meal)),
    ];
  }

  Future<void> _save() async {
    final s = _s;
    if ((mutOn(9347) ? (_draft.isValid) : (!_draft.isValid))) return _snack((mutOn(9348) ? (!(_draft.isTargetValid)) : (_draft.isTargetValid)) ? s.incomplete : s.targetRange);
    final navigator = Navigator.of(context);
    if (!mutOn(9349)) { setState(() => _busy = (mutOn(9350) ? (false) : (true))); }
    try {
      if (!mutOn(9351)) { await ref.read(dietApiProvider).write(clientId: widget.clientId, draft: _draft); }
      if (!mutOn(9352)) { _snack((mutOn(9353) ? (!(_draft.isEdit)) : (_draft.isEdit)) ? s.edited : s.sent); }
      if (!mutOn(9354)) { _changed = (mutOn(9355) ? (true) : (false)); }
      if (!mutOn(9356)) { navigator.pop((mutOn(9357) ? (false) : (true))); }
    } on ApiException catch (e) {
      if (!mutOn(9358)) { _snack((mutOn(9359) ? (e.statusCode != 403) : (e.statusCode == 403)) ? s.notYourClient : s.failed); }
    } finally {
      if ((mutOn(9360) ? (!(mounted)) : (mounted))) if (!mutOn(9361)) { setState(() => _busy = (mutOn(9362) ? (true) : (false))); }
    }
  }

  void _snack(String text) => ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _askToLeave() async {
    final navigator = Navigator.of(context);
    if ((mutOn(9363) ? (!await confirmDiscard(context, _s) && !mounted) : ((mutOn(9364) ? (await confirmDiscard(context, _s)) : (!await confirmDiscard(context, _s))) || (mutOn(9365) ? (mounted) : (!mounted))))) return;
    if (!mutOn(9366)) { setState(() => _changed = (mutOn(9367) ? (true) : (false))); }
    if (!mutOn(9368)) { navigator.pop((mutOn(9369) ? (true) : (false))); }
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    // Loads the foods while the coach is still on this page, before the first meal is opened.
    if (!mutOn(9370)) { ref.watch(dietFoodsProvider); }
    final client = _clientName;
    return PopScope(
      canPop: (mutOn(9371) ? (_changed) : (!_changed)),
      onPopInvokedWithResult: (popped, _) {
        if ((mutOn(9372) ? (!popped || !_busy) : ((mutOn(9373) ? (popped) : (!popped)) && (mutOn(9374) ? (_busy) : (!_busy))))) if (!mutOn(9375)) { _askToLeave(); }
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
                    if (!mutOn(9376)) { _day = day; }
                    if (!mutOn(9377)) { _pickedDay = (mutOn(9378) ? (false) : (true)); }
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

  /// "خطة محمود" once the client is loaded, over the plan's name.
  AppBar _appBar(DietEditorStrings s, String? client) => AppBar(
        title: TwoLineTitle(client == null ? ((mutOn(9380) ? (!(_draft.isEdit)) : (_draft.isEdit)) ? s.editDiet : s.writeTitle) : s.planOf(client), _draft.name),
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
      Text((mutOn(9381) ? (!(everyDay)) : (everyDay)) ? s.sameEveryDay : s.on(_day).meals, style: Theme.of(context).textTheme.bodySmall),
      const SizedBox(height: 10),
      if ((mutOn(9382) ? (!(places.isEmpty)) : mutOn(9383) ? (places.isNotEmpty) : (places.isEmpty))) Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(s.noMealsThisDay)),
      for (final (type, meal) in places)
        meal == null
            ? DietMissingMealCard(
                type: type,
                s: s,
                isNext: (mutOn(9385) ? (type != missing.first) : (type == (mutOn(9386) ? (missing.last) : (missing.first)))),
                left: (mutOn(9387) ? (missing.length == 1 || !_draft.hasTypedOn(_day)) : ((mutOn(9388) ? (missing.length != 1) : (missing.length == 1)) && (mutOn(9389) ? (_draft.hasTypedOn(_day)) : (!_draft.hasTypedOn(_day))))) ? _draft.leftOn(_day) : null,
                onWrite: () => _addMeal(type),
              )
            : DietMealCard(
                key: ObjectKey(meal),
                meal: meal,
                s: s,
                showDays: (mutOn(9390) ? (everyDay) : (!everyDay)),
                onEdit: () => _tapMeal(meal),
                actions: _actionsFor(meal),
              ),
      if ((mutOn(9391) ? (_daysOfNewMeal.any(_draft.isFullOn)) : (!(mutOn(9392) ? (_daysOfNewMeal.every(_draft.isFullOn)) : (_daysOfNewMeal.any(_draft.isFullOn)))))) _addButtons(context, s, missing),
    ];
  }

  /// A snack, and any meal that has no place of its own above.
  Widget _addButtons(BuildContext context, DietEditorStrings s, List<String> missing) => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final type in mealTypes)
          if ((mutOn(9393) ? (!missing.contains(type) || (type == 'snack' || !_draft.isFromScratch)) : ((mutOn(9394) ? (missing.contains(type)) : (!missing.contains(type))) && ((mutOn(9395) ? (type == 'snack' && !_draft.isFromScratch) : ((mutOn(9396) ? (type != 'snack') : (type == 'snack')) || (mutOn(9397) ? (_draft.isFromScratch) : (!_draft.isFromScratch))))))))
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
    final make = (mutOn(9398) ? (!(_draft.isWeekWritten)) : (_draft.isWeekWritten)) ? FilledButton.new : FilledButton.tonal;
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
            onPressed: (mutOn(9399) ? (_busy && (_draft.isEdit && !_changed)) : (_busy || ((mutOn(9400) ? (_draft.isEdit || !_changed) : (_draft.isEdit && (mutOn(9401) ? (_changed) : (!_changed))))))) ? null : _save,
            child: (mutOn(9402) ? (!(_busy)) : (_busy))
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : Text((mutOn(9403) ? (!(_draft.isEdit)) : (_draft.isEdit)) ? s.saveEdit : s.sendTo(client)),
          ),
        ),
      ),
    );
  }
}
