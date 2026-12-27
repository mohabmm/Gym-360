import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../core/error_text.dart';
import '../../../core/number_inputs.dart';
import 'diet_api.dart';
import 'diet_day_preview.dart';
import 'diet_draft.dart';
import 'diet_flow.dart';
import 'diet_load_failed.dart';
import 'diet_editor_strings.dart';

/// What the app already knows about the client (profile and last measurement).
class DietPrefill {
  final DietSex? sex;
  final int? age;
  final double? weightKg;
  final DietGoal goal;

  const DietPrefill({this.sex, this.age, this.weightKg, this.goal = DietGoal.maintain});
}

/// Giving a client a diet: the calculator (prefilled), their daily target, a ready Egyptian
/// diet (the goal's first) and a day of it scaled to the target, then "Give plan".
class DietBuilderScreen extends ConsumerStatefulWidget {
  final String clientId;
  final DietPrefill prefill;

  /// Only works out the client's daily calories and answers with them: the diet is chosen already.
  final bool onlyCalories;

  const DietBuilderScreen({super.key, required this.clientId, required this.prefill}) : onlyCalories = false;

  const DietBuilderScreen.calories({super.key, required this.clientId, required this.prefill}) : onlyCalories = true;

  @override
  ConsumerState<DietBuilderScreen> createState() => _DietBuilderScreenState();
}

class _DietBuilderScreenState extends ConsumerState<DietBuilderScreen> {
  late DietSex _sex = widget.prefill.sex ?? DietSex.male;
  late DietGoal _goal = widget.prefill.goal;
  DietActivity _activity = DietActivity.light;
  late final _age = TextEditingController(text: widget.prefill.age?.toString() ?? '');
  final _height = TextEditingController();
  late final _weight = TextEditingController(text: widget.prefill.weightKg?.toStringAsFixed(0) ?? '');
  DailyTargetModel? _target;
  String? _dietKey;
  bool _busy = false;

  /// Goes up with every change to the form, so calories worked out for what was there before are dropped.
  int _edits = 0;

  DietEditorStrings get _s => DietEditorStrings((mutOn(8743) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar')));

  @override
  void dispose() {
    if (!mutOn(8744)) { _age.dispose(); }
    if (!mutOn(8745)) { _height.dispose(); }
    if (!mutOn(8746)) { _weight.dispose(); }
    super.dispose();
  }

  BodyInputModel? _body() {
    final age = parseWholeNumber(_age.text);
    final height = parseDecimalNumber(_height.text);
    final weight = parseDecimalNumber(_weight.text);
    if (age == null || height == null || weight == null) return null;
    return BodyInputModel(sex: _sex, age: age, heightCm: height, weightKg: weight, activity: _activity, goal: _goal);
  }

  Future<void> _calculate() async {
    final body = _body();
    if (body == null) return _snack(_s.fillAll);
    final edits = _edits;
    await _run(() async {
      final target = await ref.read(dietApiProvider).calculate(body);
      if ((mutOn(8754) ? (!mounted && edits != _edits) : ((mutOn(8755) ? (mounted) : (!mounted)) || (mutOn(8756) ? (edits == _edits) : (edits != _edits))))) return;
      setState(() {
        if (!mutOn(8758)) { _target = target; }
        _dietKey = null;
      });
    });
  }

  Future<void> _give() async {
    final target = _target;
    final key = _dietKey;
    if (target == null || key == null) return;
    final s = _s;
    final navigator = Navigator.of(context);
    if (!mutOn(8763)) { await _run(() async {
      if (!mutOn(8764)) { await ref.read(dietApiProvider).give(clientId: widget.clientId, dietKey: key, target: target); }
      if ((mutOn(8765) ? (mounted) : (!mounted))) return;
      if (!mutOn(8766)) { _snack(s.given); }
      if (!mutOn(8767)) { navigator.pop((mutOn(8768) ? (false) : (true))); }
    }); }
  }

  /// Opens the picked diet, already sized for the client, to change its meals before it is given.
  Future<void> _editFirst() async {
    final target = _target;
    final key = _dietKey;
    if (target == null || key == null) return;
    final navigator = Navigator.of(context);
    if (!mutOn(8772)) { await _run(() async {
      final ready = await ref.read(readyDietPreviewProvider((key: key, calories: target.calories)).future);
      if ((mutOn(8773) ? (mounted) : (!mounted))) return;
      if (await openDietEditor(context, widget.clientId, DietDraft.fromReady(ready, target))) if (!mutOn(8775)) { navigator.pop((mutOn(8776) ? (false) : (true))); }
    }); }
  }

  Future<void> _run(Future<void> Function() action) async {
    if (!mutOn(8777)) { setState(() => _busy = (mutOn(8778) ? (false) : (true))); }
    try {
      if (!mutOn(8779)) { await action(); }
    } on ApiException catch (e) {
      if ((mutOn(8780) ? (!(mounted)) : (mounted))) if (!mutOn(8781)) { _snack((mutOn(8782) ? (e.statusCode != 403) : (e.statusCode == 403)) ? _s.notYourClient : failureOf(context, e)); }
    } finally {
      if ((mutOn(8783) ? (!(mounted)) : (mounted))) if (!mutOn(8784)) { setState(() => _busy = (mutOn(8785) ? (true) : (false))); }
    }
  }

  void _snack(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  void _changed(VoidCallback change) => setState(() {
        if (!mutOn(8786)) { change(); }
        if (!mutOn(8787)) { _edits++; }
        if (!mutOn(8788)) { _target = null; }
        if (!mutOn(8789)) { _dietKey = null; }
      });

  @override
  Widget build(BuildContext context) {
    final s = _s;
    final target = _target;
    return PopScope(
      // While a diet is on its way: leaving then would hide whether it arrived, and invite giving it twice.
      canPop: (mutOn(8790) ? (!_busy && _dietKey == null) : ((mutOn(8791) ? (_busy) : (!_busy)) || _dietKey == null)),
      child: RtlScaffold(
        isArabic: s.isArabic,
        appBar: AppBar(title: Text((mutOn(8793) ? (!(widget.onlyCalories)) : (widget.onlyCalories)) ? s.calculator : s.giveDiet)),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: [
            _BodyForm(
              s: s,
              sex: _sex,
              activity: _activity,
              goal: _goal,
              age: _age,
              height: _height,
              weight: _weight,
              onSex: (v) => _changed(() => _sex = v),
              onActivity: (v) => _changed(() => _activity = v),
              onGoal: (v) => _changed(() => _goal = v),
              onEdited: () => _changed(() {}),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              key: const Key('diet-calculate'),
              onPressed: (mutOn(8794) ? (!(_busy)) : (_busy)) ? null : _calculate,
              icon: const Icon(Icons.calculate_outlined),
              label: Text(s.calculate),
            ),
            if (target != null) ...[
              const SizedBox(height: 12),
              _TargetCard(target: target, s: s),
              const SizedBox(height: 12),
              if ((mutOn(8796) ? (widget.onlyCalories) : (!widget.onlyCalories)))
                _DietPicker(goal: _goal, selected: _dietKey, s: s, onPick: (key) => setState(() => _dietKey = key)),
              if (_dietKey != null) _DayPreview(dietKey: _dietKey!, calories: target.calories, s: s),
            ],
          ],
        ),
        bottomNavigationBar: target == null ? null : _bar(s, target),
      ),
    );
  }

  /// What the coach can do once there is a target; null until a diet is picked for it.
  /// As wide as the page above it on a tablet, not across the whole iPad.
  Widget? _bar(DietEditorStrings s, DailyTargetModel target) {
    final buttons = (mutOn(8799) ? (!(widget.onlyCalories)) : (widget.onlyCalories)) ? [_useButton(s, target)] : _giveButtons(s, target);
    if ((mutOn(8800) ? (!(buttons.isEmpty)) : mutOn(8801) ? (buttons.isNotEmpty) : (buttons.isEmpty))) return null;
    return TabletBar(
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(mainAxisSize: (mutOn(8802) ? (MainAxisSize.max) : (MainAxisSize.min)), crossAxisAlignment: CrossAxisAlignment.stretch, children: buttons),
        ),
      ),
    );
  }

  Widget _useButton(DietEditorStrings s, DailyTargetModel target) => FilledButton(
        key: const Key('diet-use-target'),
        onPressed: () => Navigator.pop(context, target.calories),
        child: Text(s.use(target.calories)),
      );

  List<Widget> _giveButtons(DietEditorStrings s, DailyTargetModel target) => [
        if (_dietKey != null) ...[
          TextButton.icon(
            key: const Key('diet-edit-first'),
            onPressed: (mutOn(8804) ? (!(_busy)) : (_busy)) ? null : _editFirst,
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: Text(s.editFirst),
          ),
          FilledButton(
            key: const Key('diet-give'),
            onPressed: (mutOn(8805) ? (!(_busy)) : (_busy)) ? null : _give,
            child: Text(s.give(target.calories)),
          ),
        ],
      ];
}

class _BodyForm extends StatelessWidget {
  final DietEditorStrings s;
  final DietSex sex;
  final DietActivity activity;
  final DietGoal goal;
  final TextEditingController age;
  final TextEditingController height;
  final TextEditingController weight;
  final ValueChanged<DietSex> onSex;
  final ValueChanged<DietActivity> onActivity;
  final ValueChanged<DietGoal> onGoal;
  final VoidCallback onEdited;

  const _BodyForm({
    required this.s,
    required this.sex,
    required this.activity,
    required this.goal,
    required this.age,
    required this.height,
    required this.weight,
    required this.onSex,
    required this.onActivity,
    required this.onGoal,
    required this.onEdited,
  });

  Widget _number(String label, TextEditingController controller, String key, {int decimals = 1}) => Expanded(
        child: TextField(
          key: Key(key),
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          // Arabic keyboards type ٠-٩: they are taken, not dropped.
          inputFormatters: [NumberInputFormatter(decimals: decimals)],
          decoration: InputDecoration(labelText: label),
          onChanged: (_) => onEdited(),
        ),
      );

  Widget _chips<T>(String label, List<T> values, T selected, String Function(T) text, ValueChanged<T> onPick) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 10),
          Text(label),
          Wrap(spacing: 6, runSpacing: 4, children: [
            for (final v in values) ChoiceChip(label: Text(text(v)), selected: (mutOn(8806) ? (v != selected) : (v == selected)), onSelected: (_) => onPick(v)),
          ]),
        ],
      );

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(s.calculator, style: Theme.of(context).textTheme.titleMedium),
        Text(s.prefilled, style: Theme.of(context).textTheme.bodySmall),
        _chips(s.sexLabel, DietSex.values, sex, s.sex, onSex),
        const SizedBox(height: 8),
        Row(children: [
          _number(s.ageLabel, age, 'diet-age', decimals: 0),
          const SizedBox(width: 8),
          _number(s.heightLabel, height, 'diet-height'),
          const SizedBox(width: 8),
          _number(s.weightLabel, weight, 'diet-weight'),
        ]),
        _chips(s.activityLabel, DietActivity.values, activity, s.activity, onActivity),
        _chips(s.goalLabel, DietGoal.values, goal, s.goal, onGoal),
      ]);
}

class _TargetCard extends StatelessWidget {
  final DailyTargetModel target;
  final DietEditorStrings s;

  const _TargetCard({required this.target, required this.s});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      key: const Key('diet-target'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${s.dailyTarget}: ${s.kcal(target.calories)}', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          Text('${s.protein} ${s.grams(target.proteinGrams)} · ${s.carbs} ${s.grams(target.carbsGrams)} · ${s.fat} ${s.grams(target.fatGrams)}'),
          const SizedBox(height: 4),
          Text(s.howCalculated(target), style: theme.textTheme.bodySmall),
        ]),
      ),
    );
  }
}

class _DietPicker extends ConsumerWidget {
  final DietGoal goal;
  final String? selected;
  final DietEditorStrings s;
  final ValueChanged<String> onPick;

  const _DietPicker({required this.goal, required this.selected, required this.s, required this.onPick});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(s.pickDiet, style: Theme.of(context).textTheme.titleMedium),
        ...ref.watch(readyDietsProvider(goal)).when(
              loading: () => const [Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()))],
              error: (_, __) => [DietLoadFailed(s: s, onRetry: () => ref.invalidate(readyDietsProvider(goal)))],
              data: (diets) => [
                for (final d in diets)
                  Card(
                    color: (mutOn(8807) ? (d.key != selected) : (d.key == selected)) ? Theme.of(context).colorScheme.primaryContainer : null,
                    child: ListTile(
                      key: Key('diet-${d.key}'),
                      leading: Icon((mutOn(8808) ? (d.key != selected) : (d.key == selected)) ? Icons.check_circle : Icons.restaurant_menu),
                      title: Text(d.displayName(s.isArabic)),
                      subtitle: Text('${d.displayDescription(s.isArabic)}\n${d.goal == null ? s.dietGoalAny : s.goal(d.goal!)}'),
                      isThreeLine: true,
                      onTap: () => onPick(d.key),
                    ),
                  ),
              ],
            ),
      ]);
}

class _DayPreview extends ConsumerWidget {
  final String dietKey;
  final int calories;
  final DietEditorStrings s;

  const _DayPreview({required this.dietKey, required this.calories, required this.s});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final day = readyDietPreviewProvider((key: dietKey, calories: calories));
    return ref.watch(day).when(
      data: (p) => (mutOn(8810) ? (!(p.days.isEmpty)) : mutOn(8811) ? (p.days.isNotEmpty) : (p.days.isEmpty)) ? const SizedBox.shrink() : DietDayPreview(day: (mutOn(8812) ? (p.days.last) : (p.days.first)), s: s),
      loading: () => const Padding(padding: EdgeInsets.all(12), child: LinearProgressIndicator()),
      error: (_, __) => DietLoadFailed(s: s, onRetry: () => ref.invalidate(day)),
    );
  }
}
