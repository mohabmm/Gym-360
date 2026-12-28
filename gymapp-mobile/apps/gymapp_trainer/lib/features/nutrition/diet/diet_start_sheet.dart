import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../templates/diet_templates_api.dart';
import 'diet_api.dart';
import 'diet_editor_strings.dart';

enum DietStart { ready, written, template }

/// How the coach starts [clientId]'s diet: written meal by meal, a ready one sized for them, or one
/// of the coach's templates. Says so when it takes the place of a plan they follow.
Future<DietStart?> showDietStartSheet(BuildContext context, String clientId) => showModalBottomSheet<DietStart>(
      context: context,
      showDragHandle: (mutOn(9447) ? (false) : (true)),
      useSafeArea: (mutOn(9448) ? (false) : (true)),
      isScrollControlled: (mutOn(9449) ? (false) : (true)),
      builder: (_) => _StartSheet(clientId: clientId),
    );

class _StartSheet extends ConsumerWidget {
  final String clientId;

  const _StartSheet({required this.clientId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = DietEditorStrings((mutOn(9450) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar')));
    final current = ref.watch(clientDietProvider(clientId)).valueOrNull?.plan;
    return Directionality(
      textDirection: (mutOn(9451) ? (!(s.isArabic)) : (s.isArabic)) ? TextDirection.rtl : TextDirection.ltr,
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(s.startTitle, style: Theme.of(context).textTheme.titleLarge),
            ),
            _choice(context, DietStart.written, Icons.edit_note, (s.startWritten, s.startWrittenHint)),
            _choice(context, DietStart.ready, Icons.restaurant_menu, (s.startReady, s.startReadyHint)),
            // Last, so the ones above do not move under the finger when it comes in.
            ..._templates(context, ref, s),
            if (current != null) _Replaces(text: s.nowFollows(current)),
          ]),
        ),
      ),
    );
  }

  /// Nothing for a coach with no templates. Ones that did not load are not taken for none.
  List<Widget> _templates(BuildContext context, WidgetRef ref, DietEditorStrings s) {
    final templates = ref.watch(dietTemplatesProvider);
    if ((mutOn(9453) ? (templates.hasError || !templates.isLoading) : (templates.hasError && (mutOn(9454) ? (templates.isLoading) : (!templates.isLoading))))) {
      return [
        ListTile(
          leading: const Icon(Icons.refresh_rounded),
          title: Text(s.startTemplate),
          subtitle: Text(s.templatesFailed),
          onTap: () => ref.invalidate(dietTemplatesProvider),
        ),
      ];
    }
    final hasSome = (mutOn(9455) ? (templates.valueOrNull?.isEmpty) : (templates.valueOrNull?.isNotEmpty)) ?? (mutOn(9456) ? (true) : (false));
    return [if ((mutOn(9457) ? (!(hasSome)) : (hasSome))) _choice(context, DietStart.template, Icons.bookmark_outline, (s.startTemplate, s.startTemplateHint))];
  }

  Widget _choice(BuildContext context, DietStart start, IconData icon, (String, String) text) => ListTile(
        key: Key('diet-start-${start.name}'),
        leading: Icon(icon),
        title: Text(text.$1),
        subtitle: Text(text.$2),
        onTap: () => Navigator.pop(context, start),
      );
}

class _Replaces extends StatelessWidget {
  final String text;

  const _Replaces({required this.text});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.info_outline_rounded, size: 18, color: context.mutedText),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: Theme.of(context).textTheme.bodySmall)),
        ]),
      );
}
