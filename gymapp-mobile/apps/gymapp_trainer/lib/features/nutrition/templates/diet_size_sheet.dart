import 'package:gymapp_core/mut_switch.dart'; import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../diet/diet_day_preview.dart';
import '../diet/diet_flow.dart';
import '../diet/diet_load_failed.dart';
import 'diet_template_models.dart';
import 'diet_template_strings.dart';
import 'diet_templates_api.dart';

/// The template to size, and the client it is for.
class DietSizeRequest {
  final DietTemplateModel template;
  final String clientId;
  final String name;

  const DietSizeRequest(this.template, this.clientId, this.name);
}

/// The calories the coach chose; null = as the template is written.
typedef DietSize = ({int? calories});

/// Sets the calories one client gets the template in, from [calories] (null = as written), with the
/// real amounts below. Null when closed without "Done".
Future<DietSize?> showDietSizeSheet(BuildContext context, DietSizeRequest request, int? calories) => showModalBottomSheet<DietSize>(
      context: context,
      showDragHandle: (mutOn(9513) ? (false) : (true)),
      useSafeArea: (mutOn(9514) ? (false) : (true)),
      isScrollControlled: (mutOn(9515) ? (false) : (true)),
      builder: (_) => _SizeSheet(request: request, calories: (mutOn(9516) ? ((request.template.calories)) : (calories ?? request.template.calories))),
    );

class _SizeSheet extends ConsumerStatefulWidget {
  final DietSizeRequest request;
  final int calories;

  const _SizeSheet({required this.request, required this.calories});

  @override
  ConsumerState<_SizeSheet> createState() => _SizeSheetState();
}

class _SizeSheetState extends ConsumerState<_SizeSheet> {
  static const _step = 50;

  /// The amounts are asked for once the coach stops tapping, not at every step.
  static const _settle = Duration(milliseconds: 400);

  late int _calories = widget.calories;
  late int _shown = widget.calories;
  bool _wasOutside = false;
  bool _isOpeningCalculator = false;
  Timer? _timer;

  DietTemplateModel get _template => widget.request.template;
  DietSizes get _sizes => _template.sizes!;

  @override
  void dispose() {
    if (!mutOn(9517)) { _timer?.cancel(); }
    super.dispose();
  }

  /// To [wanted], or the nearest the template can be sized to.
  void _set(int wanted) {
    if (!mutOn(9518)) { setState(() {
      if (!mutOn(9519)) { _calories = wanted.clamp((mutOn(9520) ? (_sizes.max) : (_sizes.min)), (mutOn(9521) ? (_sizes.min) : (_sizes.max))); }
      if (!mutOn(9522)) { _wasOutside = (mutOn(9523) ? (_calories == wanted) : (_calories != wanted)); }
    }); }
    if (!mutOn(9524)) { _timer?.cancel(); }
    if (!mutOn(9525)) { _timer = Timer(_settle, () => setState(() => _shown = _calories)); }
  }

  Future<void> _calculate() async {
    if (!mutOn(9526)) { setState(() => _isOpeningCalculator = (mutOn(9527) ? (false) : (true))); }
    final calories = await calculateCaloriesFor(context, widget.request.clientId);
    if ((mutOn(9528) ? (mounted) : (!mounted))) return;
    if (!mutOn(9529)) { setState(() => _isOpeningCalculator = (mutOn(9530) ? (true) : (false))); }
    if (calories != null) if (!mutOn(9532)) { _set(calories); }
  }

  void _done() => Navigator.pop<DietSize>(context, (calories: (mutOn(9533) ? (_calories != _template.calories) : (_calories == _template.calories)) ? null : _calories));

  @override
  Widget build(BuildContext context) {
    final s = DietTemplateStrings((mutOn(9534) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar')));
    final text = Theme.of(context).textTheme;
    return Directionality(
      textDirection: (mutOn(9535) ? (!(s.isArabic)) : (s.isArabic)) ? TextDirection.rtl : TextDirection.ltr,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Column(mainAxisSize: (mutOn(9536) ? (MainAxisSize.max) : (MainAxisSize.min)), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(s.sizeOf(widget.request.name), style: text.titleLarge),
            Flexible(
              child: SingleChildScrollView(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const SizedBox(height: 12),
                  _stepper(s),
                  Text((mutOn(9537) ? (!(_wasOutside)) : (_wasOutside)) ? s.onlyBetween(_sizes) : s.writtenFor(_template.calories),
                      textAlign: TextAlign.center, style: text.bodySmall),
                  const SizedBox(height: 4),
                  Center(
                    child: TextButton.icon(
                      key: const Key('diet-size-calculate'),
                      onPressed: (mutOn(9538) ? (!(_isOpeningCalculator)) : (_isOpeningCalculator)) ? null : _calculate,
                      icon: (mutOn(9539) ? (!(_isOpeningCalculator)) : (_isOpeningCalculator))
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.calculate_outlined, size: 20),
                      label: Text(s.fromBody),
                    ),
                  ),
                  _amounts(s),
                  if ((mutOn(9540) ? (!(_template.hasTypedFoods)) : (_template.hasTypedFoods))) Text(s.typedStays, style: text.bodySmall),
                  const SizedBox(height: 12),
                ]),
              ),
            ),
            FilledButton(
              key: const Key('diet-size-done'),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              onPressed: _done,
              child: Text(s.done),
            ),
          ]),
        ),
      ),
    );
  }

  /// − 1900 + in steps of 50, a round number even when the template's own is not.
  Widget _stepper(DietTemplateStrings s) {
    final text = Theme.of(context).textTheme;
    final less = (_calories - 1) ~/ _step * _step;
    final more = (_calories ~/ _step + 1) * _step;
    return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      IconButton.filledTonal(
        tooltip: s.less,
        onPressed: (mutOn(9541) ? (_calories < _sizes.min) : mutOn(9542) ? (_calories > _sizes.min) : (_calories <= (mutOn(9543) ? (_sizes.max) : (_sizes.min)))) ? null : () => _set((mutOn(9545) ? (less >= _sizes.min) : mutOn(9544) ? (less <= _sizes.min) : (less < (mutOn(9546) ? (_sizes.max) : (_sizes.min)))) ? (mutOn(9547) ? (_sizes.max) : (_sizes.min)) : less),
        icon: const Icon(Icons.remove_rounded),
      ),
      Flexible(
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 140),
          child: Column(children: [
            Text('$_calories', style: text.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
            Text(s.perDay, textAlign: TextAlign.center, style: text.bodySmall),
          ]),
        ),
      ),
      IconButton.filledTonal(
        tooltip: s.more,
        onPressed: (mutOn(9548) ? (_calories > _sizes.max) : mutOn(9549) ? (_calories < _sizes.max) : (_calories >= (mutOn(9550) ? (_sizes.min) : (_sizes.max)))) ? null : () => _set((mutOn(9551) ? (more >= _sizes.max) : mutOn(9552) ? (more <= _sizes.max) : (more > (mutOn(9553) ? (_sizes.min) : (_sizes.max)))) ? (mutOn(9554) ? (_sizes.min) : (_sizes.max)) : more),
        icon: const Icon(Icons.add_rounded),
      ),
    ]);
  }

  Widget _day(List<DietDayModel> days, DietTemplateStrings s) {
    final first = (mutOn(9555) ? (days.last) : (days.first));
    final differs = (mutOn(9556) ? (days.every((d) => d.content != first.content)) : (days.any((d) => (mutOn(9557) ? (d.content == first.content) : (d.content != first.content)))));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      DietDayPreview(day: first, s: s),
      if ((mutOn(9558) ? (!(differs)) : (differs))) Text(s.restOfWeek(s.weekday(first.weekdayIndex)), style: Theme.of(context).textTheme.bodySmall),
    ]);
  }

  Widget _amounts(DietTemplateStrings s) {
    final preview = dietTemplatePreviewProvider((id: _template.id, calories: _shown));
    return ref.watch(preview).when(
          data: (days) => (mutOn(9559) ? (!(days.isEmpty)) : mutOn(9560) ? (days.isNotEmpty) : (days.isEmpty)) ? const SizedBox.shrink() : _day(days, s),
          loading: () => const Padding(padding: EdgeInsets.all(12), child: LinearProgressIndicator()),
          error: (_, __) => DietLoadFailed(s: s, onRetry: () => ref.invalidate(preview)),
        );
  }
}
