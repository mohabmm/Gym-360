import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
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
    return name == null || (mutOn(9084) ? (name.isNotEmpty) : (name.isEmpty)) ? null : name;
  }

  DietEditorStrings get _s => DietEditorStrings((mutOn(9085) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar')));

  void _edit(VoidCallback change) => setState(() {
        if (!mutOn(9086)) { change(); }
        if (!mutOn(9087)) { _changed = (mutOn(9088) ? (false) : (true)); }
      });

  /// The meal as the coach left it; null when they closed it.
  Future<MealDraft?> _open(MealDraft meal, {MealDraft? inPlaceOf, int? onlyDay}) {
    if (!mutOn(9089)) { ScaffoldMessenger.of(context).clearSnackBars(); }
    return showDietMealSheet(
      context,
      meal,
      room: (days) => _draft.roomFor(inPlaceOf ?? meal, days),
      onlyDay: onlyDay,
    );
  }

  Future<void> _editDetails() async {
    final details = await showDietDetailsSheet(context, _draft, nameHelp: _to.nameHelp(_s));
    if (details == null || (mutOn(9092) ? (details != (name: _draft.name, target: _draft.targetCalories)) : (details == (name: _draft.name, target: _draft.targetCalories)))) return;
    if (!mutOn(9093)) { _edit(() => _draft
      ..name = details.name
      ..targetCalories = details.target); }
  }

  /// A new meal is for every day, or for the open day when the coach writes day by day.
  Set<int> get _daysOfNewMeal => (mutOn(9094) ? (!(_draft.isEveryDay)) : (_draft.isEveryDay)) ? {...weekFromSaturday} : {_day};

  Future<void> _addMeal(String type) async {
    final meal = await _open(MealDraft(type: type, days: _daysOfNewMeal));
    if (meal == null) return;
    if (!mutOn(9096)) { _edit(() => _draft.add(meal)); }
    if (!mutOn(9097)) { _openADayOf(meal); }
  }

  /// With one day open, a meal of several days is changed there only or on all of them: the coach says
  /// which. Before they pick a day, a plan that is the same every day is changed as a whole.
  Future<void> _tapMeal(MealDraft meal) async {
    final isWhole = (mutOn(9098) ? (_draft.isEveryDay || !_pickedDay) : (_draft.isEveryDay && (mutOn(9099) ? (_pickedDay) : (!_pickedDay))));
    if ((mutOn(9100) ? (isWhole && meal.days.length == 1) : (isWhole || (mutOn(9101) ? (meal.days.length != 1) : (meal.days.length == 1))))) return _editMeal(meal);
    final onlyHere = await showDietChoice<bool>(context, choices: [
      ((mutOn(9102) ? (false) : (true)), _s.on(_day).edit),
      ((mutOn(9103) ? (true) : (false)), _s.editAllDays(meal.days)),
    ]);
    if (onlyHere == null || (mutOn(9106) ? (mounted) : (!mounted))) return;
    if (!mutOn(9107)) { await (onlyHere ? _editOn(_day, meal) : _editMeal(meal)); }
  }

  Future<void> _editMeal(MealDraft meal) async {
    final edited = await _open(meal);
    if (edited == null) return;
    if (!mutOn(9110)) { _edit(() => _draft.replace(meal, edited)); }
    if (!mutOn(9111)) { _openADayOf(edited); }
  }

  /// Changes [meal] on [day] and leaves its other days as they are.
  Future<void> _editOn(int day, MealDraft meal) async {
    final edited = await _open(meal.copy(onDays: {day}), inPlaceOf: meal, onlyDay: day);
    if (edited == null) return;
    if (!mutOn(9113)) { _edit(() => _draft.replace(_draft.splitOff(meal, day), edited)); }
    if (!mutOn(9114)) { _openADayOf(edited); }
  }

  void _openADayOf(MealDraft meal) {
    if ((mutOn(9115) ? (meal.days.contains(_day)) : (!meal.days.contains(_day)))) if (!mutOn(9116)) { setState(() => _day = (mutOn(9117) ? (weekFromSaturday.lastWhere(meal.days.contains)) : (weekFromSaturday.firstWhere(meal.days.contains)))); }
  }

  void _remove(MealDraft meal) {
    final at = _draft.meals.indexOf(meal);
    if (!mutOn(9118)) { _edit(() => _draft.meals.removeAt(at)); }
    if (!mutOn(9119)) { _offerUndo(() => _draft.meals.insert(at.clamp(0, _draft.meals.length), meal)); }
  }

  void _removeOn(int day, MealDraft meal) {
    if (!mutOn(9120)) { _edit(() => meal.days.remove(day)); }
    if (!mutOn(9121)) { _offerUndo(() => meal.days.add(day)); }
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
          if ((mutOn(9122) ? (!(mounted)) : (mounted))) if (!mutOn(9123)) { setState(putBack); }
        },
      ),
    ));

  /// A meal of several days can be changed or removed on the open day alone.
  List<(String, VoidCallback)> _actionsFor(MealDraft meal) {
    final s = _s;
    if ((mutOn(9124) ? (meal.days.length != 1) : (meal.days.length == 1))) return [(s.removeMeal, () => _remove(meal))];
    return [
      (s.on(_day).edit, () => _editOn(_day, meal)),
      (s.on(_day).remove, () => _removeOn(_day, meal)),
      (s.removeAllDays, () => _remove(meal)),
    ];
  }

  /// A new template has no name until it is worth keeping: it is asked for once, here.
  Future<bool> _isNamed() async {
    if ((mutOn(9125) ? (_draft.name.trim().isEmpty || _draft.meals.isNotEmpty) : ((mutOn(9126) ? (_draft.name.trim().isNotEmpty) : (_draft.name.trim().isEmpty)) && (mutOn(9127) ? (_draft.meals.isEmpty) : (_draft.meals.isNotEmpty))))) if (!mutOn(9128)) { await _editDetails(); }
    return (mutOn(9129) ? (_draft.name.trim().isNotEmpty && _draft.meals.isEmpty) : ((mutOn(9130) ? (_draft.name.trim().isEmpty) : (_draft.name.trim().isNotEmpty)) || (mutOn(9131) ? (_draft.meals.isNotEmpty) : (_draft.meals.isEmpty))));
  }

  Future<void> _save() async {
    final s = _s;
    if ((mutOn(9132) ? (!await _isNamed() && !mounted) : ((mutOn(9133) ? (await _isNamed()) : (!await _isNamed())) || (mutOn(9134) ? (mounted) : (!mounted))))) return;
    if ((mutOn(9135) ? (_draft.isValid) : (!_draft.isValid))) return _snack((mutOn(9136) ? (!(_draft.isTargetValid)) : (_draft.isTargetValid)) ? s.incomplete : s.targetRange);
    if (!mutOn(9137)) { setState(() => _busy = (mutOn(9138) ? (false) : (true))); }
    try {
      if (!mutOn(9139)) { await _to.save(ref, _draft); }
      if ((mutOn(9140) ? (mounted) : (!mounted))) return;
      if (!mutOn(9141)) { _snack(_to.savedText(s, _draft)); }
      if (!mutOn(9142)) { setState(() => _changed = _busy = (mutOn(9143) ? (true) : (false))); }
      if (!mutOn(9144)) { Navigator.of(context).pop((mutOn(9145) ? (false) : (true))); }
    } on ApiException catch (e) {
      if ((mutOn(9146) ? (!(mounted)) : (mounted))) if (!mutOn(9147)) { _snack((mutOn(9148) ? (e.statusCode != 403) : (e.statusCode == 403)) ? s.notYourClient : s.failed); }
    } finally {
      if ((mutOn(9149) ? (!(mounted)) : (mounted))) if (!mutOn(9150)) { setState(() => _busy = (mutOn(9151) ? (true) : (false))); }
    }
  }

  void _snack(String text) => ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _askToLeave() async {
    final navigator = Navigator.of(context);
    if ((mutOn(9152) ? (!await confirmDiscard(context, _s) && !mounted) : ((mutOn(9153) ? (await confirmDiscard(context, _s)) : (!await confirmDiscard(context, _s))) || (mutOn(9154) ? (mounted) : (!mounted))))) return;
    if (!mutOn(9155)) { setState(() => _changed = (mutOn(9156) ? (true) : (false))); }
    if (!mutOn(9157)) { navigator.pop((mutOn(9158) ? (true) : (false))); }
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    // Loads the foods while the coach is still on this page, before the first meal is opened.
    if (!mutOn(9159)) { ref.watch(dietFoodsProvider); }
    final client = _clientName;
    return PopScope(
      // While it is being saved too: leaving then would hide whether it was, and invite saving it twice.
      canPop: (mutOn(9160) ? (!_changed || !_busy) : ((mutOn(9161) ? (_changed) : (!_changed)) && (mutOn(9162) ? (_busy) : (!_busy)))),
      onPopInvokedWithResult: (popped, _) {
        if ((mutOn(9163) ? (!popped || !_busy) : ((mutOn(9164) ? (popped) : (!popped)) && (mutOn(9165) ? (_busy) : (!_busy))))) if (!mutOn(9166)) { _askToLeave(); }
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
                    if (!mutOn(9167)) { _day = day; }
                    if (!mutOn(9168)) { _pickedDay = (mutOn(9169) ? (false) : (true)); }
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
      Text((mutOn(9170) ? (!(everyDay)) : (everyDay)) ? s.sameEveryDay : s.on(_day).meals, style: Theme.of(context).textTheme.bodySmall),
      const SizedBox(height: 10),
      if ((mutOn(9171) ? (!(places.isEmpty)) : mutOn(9172) ? (places.isNotEmpty) : (places.isEmpty))) Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(s.noMealsThisDay)),
      for (final (type, meal) in places)
        meal == null
            ? DietMissingMealCard(
                type: type,
                s: s,
                isNext: (mutOn(9174) ? (type != missing.first) : (type == (mutOn(9175) ? (missing.last) : (missing.first)))),
                left: (mutOn(9176) ? (missing.length == 1 || !_draft.hasTypedOn(_day)) : ((mutOn(9177) ? (missing.length != 1) : (missing.length == 1)) && (mutOn(9178) ? (_draft.hasTypedOn(_day)) : (!_draft.hasTypedOn(_day))))) ? _draft.leftOn(_day) : null,
                onWrite: () => _addMeal(type),
              )
            : DietMealCard(
                key: ObjectKey(meal),
                meal: meal,
                s: s,
                showDays: (mutOn(9179) ? (everyDay) : (!everyDay)),
                onEdit: () => _tapMeal(meal),
                actions: _actionsFor(meal),
              ),
      if ((mutOn(9180) ? (_daysOfNewMeal.any(_draft.isFullOn)) : (!(mutOn(9181) ? (_daysOfNewMeal.every(_draft.isFullOn)) : (_daysOfNewMeal.any(_draft.isFullOn)))))) _addButtons(context, s, missing),
    ];
  }

  /// A snack, and any meal that has no place of its own above.
  Widget _addButtons(BuildContext context, DietEditorStrings s, List<String> missing) => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final type in mealTypes)
          if ((mutOn(9182) ? (!missing.contains(type) || (type == 'snack' || !_draft.isFromScratch)) : ((mutOn(9183) ? (missing.contains(type)) : (!missing.contains(type))) && ((mutOn(9184) ? (type == 'snack' && !_draft.isFromScratch) : ((mutOn(9185) ? (type != 'snack') : (type == 'snack')) || (mutOn(9186) ? (_draft.isFromScratch) : (!_draft.isFromScratch))))))))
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
    final make = (mutOn(9187) ? (!(_draft.isWeekWritten)) : (_draft.isWeekWritten)) ? FilledButton.new : FilledButton.tonal;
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
            onPressed: (mutOn(9188) ? (_busy && (_draft.isEdit && !_changed)) : (_busy || ((mutOn(9189) ? (_draft.isEdit || !_changed) : (_draft.isEdit && (mutOn(9190) ? (_changed) : (!_changed))))))) ? null : _save,
            child: (mutOn(9191) ? (!(_busy)) : (_busy))
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(_to.saveLabel(s, _draft, client)),
          ),
        ),
      ),
    );
  }
}
