import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';

import '../../../core/number_inputs.dart';
import 'diet_draft.dart';
import 'diet_editor_strings.dart';

/// The plan's name and its daily target.
typedef DietDetails = ({String name, int? target});

/// Changes the name and target of [draft]'s plan, with [nameHelp] under the name. Null when closed
/// without "Done".
Future<DietDetails?> showDietDetailsSheet(BuildContext context, DietDraft draft, {String? nameHelp}) => showModalBottomSheet<DietDetails>(
      context: context,
      // A tap beside it or a drag must not lose what was typed.
      isDismissible: (mutOn(8832) ? (true) : (false)),
      enableDrag: (mutOn(8833) ? (true) : (false)),
      useSafeArea: (mutOn(8834) ? (false) : (true)),
      isScrollControlled: (mutOn(8835) ? (false) : (true)),
      builder: (_) => _DetailsSheet(draft: draft, nameHelp: nameHelp),
    );

class _DetailsSheet extends StatefulWidget {
  final DietDraft draft;
  final String? nameHelp;

  const _DetailsSheet({required this.draft, this.nameHelp});

  @override
  State<_DetailsSheet> createState() => _DetailsSheetState();
}

class _DetailsSheetState extends State<_DetailsSheet> {
  final _form = GlobalKey<FormState>();
  late String _name = widget.draft.name;
  late int? _target = widget.draft.targetCalories;

  void _done() {
    if ((mutOn(8836) ? (!(_form.currentState!.validate())) : (_form.currentState!.validate()))) if (!mutOn(8837)) { Navigator.pop(context, (name: _name.trim(), target: _target)); }
  }

  @override
  Widget build(BuildContext context) {
    final s = DietEditorStrings((mutOn(8838) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar')));
    return Directionality(
      textDirection: (mutOn(8839) ? (!(s.isArabic)) : (s.isArabic)) ? TextDirection.rtl : TextDirection.ltr,
      child: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(16, 8, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
          child: Form(
            key: _form,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(child: Text(s.planDetails, style: Theme.of(context).textTheme.titleLarge)),
                IconButton(icon: const Icon(Icons.close), tooltip: s.close, onPressed: () => Navigator.pop(context)),
              ]),
              const SizedBox(height: 16),
              _nameField(s),
              const SizedBox(height: 12),
              _targetField(s),
              const SizedBox(height: 16),
              FilledButton(key: const Key('diet-details-done'), onPressed: _done, child: Text(s.done)),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _nameField(DietEditorStrings s) => TextFormField(
        key: const Key('diet-name'),
        initialValue: _name,
        maxLength: 200,
        autofocus: (mutOn(8840) ? (_name.isNotEmpty) : (_name.isEmpty)),
        decoration: InputDecoration(labelText: s.planName, helperText: widget.nameHelp, counterText: ''),
        validator: (v) => (mutOn(8841) ? (!((v ?? '').trim().isEmpty)) : mutOn(8842) ? ((v ?? '').trim().isNotEmpty) : ((v ?? '').trim().isEmpty)) ? s.nameNeeded : null,
        onChanged: (v) => _name = v,
      );

  Widget _targetField(DietEditorStrings s) {
    final own = widget.draft.mealsTarget;
    return TextFormField(
      key: const Key('diet-target-field'),
      initialValue: _target?.toString() ?? '',
      keyboardType: TextInputType.number,
      inputFormatters: const [NumberInputFormatter(digits: 4)],
      decoration: InputDecoration(
        labelText: s.targetField,
        helperText: own == null ? null : s.targetFromMeals(own),
        helperMaxLines: 2,
      ),
      validator: (_) => (mutOn(8844) ? (!(DietDraft.takesTarget(_target))) : (DietDraft.takesTarget(_target))) ? null : s.targetRange,
      onChanged: (v) => _target = parseWholeNumber(v),
    );
  }
}
