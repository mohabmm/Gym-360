import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../data/plan_api.dart';
import '../data/plan_draft.dart';
import 'plan_question_strings.dart';
import 'trainer_plan_strings.dart';

/// One template: name, goal, days a week and weeks. The coach can delete their own.
class PlanTemplateTile extends ConsumerWidget {
  final PlanTemplateSummaryModel template;
  final TrainerPlanStrings strings;
  final VoidCallback onTap;

  /// The part of it the client gets, when it is not all of it.
  final PlanLimit? cutTo;

  const PlanTemplateTile({super.key, required this.template, required this.strings, required this.onTap, this.cutTo});

  bool get _isCoachs => !template.isGymTemplate && template.canEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = strings;
    return Card(
      child: ListTile(
        leading: Icon(template.isGymTemplate ? Icons.storefront_outlined : Icons.person_outline),
        title: Text(template.displayName(s.isArabic)),
        subtitle: Text([
          '${s.goal(template.goal, template.goalText)} · ${s.daysPerWeek(template.daysPerWeek)} · ${s.weeks(template.durationWeeks)}',
          if (cutTo case final length?) s.firstPartOnly(length),
        ].join('\n')),
        trailing: _trailing(context, ref),
        onTap: onTap,
      ),
    );
  }

  Widget? _trailing(BuildContext context, WidgetRef ref) {
    if (template.isSample) return Chip(label: Text(strings.sample), visualDensity: VisualDensity.compact);
    if (!_isCoachs) return null;
    return PopupMenuButton<VoidCallback>(
      key: ValueKey('template-menu-${template.id}'),
      onSelected: (run) => run(),
      itemBuilder: (_) => [PopupMenuItem(value: () => _delete(context, ref), child: Text(strings.deleteTemplate))],
    );
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final api = ref.read(planApiProvider);
    if (await _isSure(context) != true) return;
    try {
      await api.deleteTemplate(template.id);
      messenger.showSnackBar(SnackBar(content: Text(strings.templateDeleted)));
    } on ApiException {
      messenger.showSnackBar(SnackBar(content: Text(strings.templateNotDeleted)));
    }
  }

  Future<bool?> _isSure(BuildContext context) => showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(strings.deleteTemplateTitle(template)),
          content: Text(strings.deleteTemplateBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: Text(MaterialLocalizations.of(dialog).cancelButtonLabel),
            ),
            FilledButton(
              key: const ValueKey('delete-template'),
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(strings.deleteTemplate),
            ),
          ],
        ),
      );
}

/// Templates under a title; nothing when there are none.
class PlanTemplatesSection extends StatelessWidget {
  final String title;
  final List<PlanTemplateSummaryModel> templates;
  final Widget Function(PlanTemplateSummaryModel template) tile;

  const PlanTemplatesSection({super.key, required this.title, required this.templates, required this.tile});

  @override
  Widget build(BuildContext context) => templates.isEmpty
      ? const SizedBox.shrink()
      : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SizedBox(height: 12),
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          for (final t in templates) tile(t),
        ]);
}

/// The coach's own templates and the gym's.
extension OwnAndGymTemplates on List<PlanTemplateSummaryModel> {
  List<PlanTemplateSummaryModel> get own => [for (final t in this) if (!t.isGymTemplate) t];
  List<PlanTemplateSummaryModel> get gyms => [for (final t in this) if (t.isGymTemplate) t];
}
