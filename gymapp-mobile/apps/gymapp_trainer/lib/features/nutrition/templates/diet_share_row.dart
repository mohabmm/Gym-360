import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';

import 'diet_template_models.dart';
import 'diet_template_strings.dart';

/// A client on the list, by name.
class DietShareClient {
  final DietClientModel client;
  final String name;

  const DietShareClient({required this.client, required this.name});

  String get id => client.clientId;
}

/// One client to tick, with the plan they follow now. Once ticked, the calories they will get, to
/// change with a tap.
class DietShareRow extends StatelessWidget {
  final DietShareClient client;
  final DietTemplateModel template;
  final DietTemplateStrings s;
  final bool isChosen;

  /// What it is sized to for them; null = as written.
  final int? calories;
  final ValueChanged<bool> onToggle;
  final VoidCallback onResize;

  const DietShareRow({
    super.key,
    required this.client,
    required this.template,
    required this.s,
    required this.isChosen,
    required this.calories,
    required this.onToggle,
    required this.onResize,
  });

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        CheckboxListTile(
          key: ValueKey('diet-share-${client.id}'),
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: const EdgeInsets.symmetric(horizontal: 8),
          title: Text(client.name),
          subtitle: Text((mutOn(9509) ? (!(client.client.hasPlan)) : (client.client.hasPlan)) ? s.follows(client.client) : s.noPlanNow),
          value: isChosen,
          onChanged: (on) => onToggle(on ?? (mutOn(9510) ? (true) : (false))),
        ),
        if ((mutOn(9511) ? (isChosen || template.sizes != null) : (isChosen && template.sizes != null)))
          Padding(
            // Under the name, past the box.
            padding: const EdgeInsetsDirectional.fromSTEB(64, 0, 8, 8),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: ActionChip(
                key: ValueKey('diet-share-size-${client.id}'),
                tooltip: s.sizeOf(client.name),
                avatar: const Icon(Icons.tune_rounded, size: 18),
                label: Text(s.kcal(calories ?? template.calories)),
                onPressed: onResize,
              ),
            ),
          ),
      ]);
}

/// Says whose plan is about to be replaced. True = go on.
Future<bool> confirmDietReplace(BuildContext context, List<String> names, DietTemplateStrings s) async =>
    (mutOn(9513) ? ((false)) : (await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(s.replaceTitle),
        content: SingleChildScrollView(child: Text(s.replaceBody(names))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, (mutOn(9514) ? (true) : (false))), child: Text(s.back)),
          FilledButton(
            key: const Key('diet-share-replace'),
            onPressed: () => Navigator.pop(dialog, (mutOn(9515) ? (false) : (true))),
            child: Text(s.replace),
          ),
        ],
      ),
    ) ??
    (mutOn(9516) ? (true) : (false))));
