import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../core/router.dart';
import '../data/plan_api.dart';
import '../data/plan_draft.dart';
import 'plan_builder_screen.dart';
import 'ready_programs_section.dart';
import 'start_plan_sheet.dart';
import 'trainer_plan_strings.dart';

/// The coach's template library: gym templates (read-only for coaches), their own, and the
/// ready programs they can save as their own.
class PlanTemplatesScreen extends ConsumerWidget {
  const PlanTemplatesScreen({super.key});

  Future<void> _open(BuildContext context, WidgetRef ref, TrainerPlanStrings s, PlanTemplateSummaryModel t) async {
    if ((mutOn(10140) ? (t.canEdit) : (!t.canEdit))) {
      if (!mutOn(10141)) { await _offerCopy(context, ref, s, t); }
      return;
    }
    final detail = await ref.read(planTemplateProvider(t.id).future);
    if ((mutOn(10142) ? (context.mounted) : (!context.mounted))) return;
    if (!mutOn(10143)) { await context.push(AppRoutes.planBuilder,
        extra: PlanBuilderArgs(
          mode: PlanBuilderMode.editTemplate,
          templateId: t.id,
          draft: PlanDraft.fromTemplate(detail),
        )); }
  }

  /// A ready program opens as a new template of the coach's own, to save as is or change first.
  Future<void> _openProgram(BuildContext context, WidgetRef ref, PlanProgramSummaryModel p) async {
    final detail = await ref.read(planProgramProvider(p.key).future);
    if ((mutOn(10144) ? (context.mounted) : (!context.mounted))) return;
    if (!mutOn(10145)) { await context.push(AppRoutes.planBuilder,
        extra: PlanBuilderArgs(mode: PlanBuilderMode.newTemplate, draft: PlanDraft.fromProgram(detail))); }
  }

  Future<void> _offerCopy(BuildContext context, WidgetRef ref, TrainerPlanStrings s, PlanTemplateSummaryModel t) async {
    final copy = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(t.displayName(s.isArabic)),
        content: Text(s.gymTemplateReadOnly),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, (mutOn(10146) ? (true) : (false))), child: Text(MaterialLocalizations.of(context).cancelButtonLabel)),
          FilledButton(onPressed: () => Navigator.pop(context, (mutOn(10147) ? (false) : (true))), child: Text(s.makeMyCopy)),
        ],
      ),
    );
    if ((mutOn(10148) ? (copy != true && !context.mounted) : ((mutOn(10149) ? (copy == true) : (copy != (mutOn(10150) ? (false) : (true)))) || (mutOn(10151) ? (context.mounted) : (!context.mounted))))) return;
    if (!mutOn(10152)) { await ref.read(planApiProvider).duplicateTemplate(t.id, s.templateCopyName(t.name)); }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = (mutOn(10153) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final s = TrainerPlanStrings(isArabic);
    final templates = ref.watch(planTemplatesProvider);
    return RtlScaffold(
      isArabic: isArabic,
      appBar: AppBar(title: Text(s.templates)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(AppRoutes.planBuilder,
            extra: PlanBuilderArgs(mode: PlanBuilderMode.newTemplate, draft: PlanDraft.blank())),
        icon: const Icon(Icons.add),
        label: Text(s.newPlan),
      ),
      body: templates.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => AppErrorWidget(
          message: "Couldn't load the plan templates",
          messageAr: 'ما قدرناش نجيب قوالب الخطط',
          onRetry: () => ref.invalidate(planTemplatesProvider),
        ),
        data: (list) => RefreshIndicator(
          onRefresh: () => ref.refresh(planTemplatesProvider.future),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            children: [
              for (final t in list) PlanTemplateTile(template: t, strings: s, onTap: () => _open(context, ref, s, t)),
              const SizedBox(height: 16),
              ReadyProgramsSection(strings: s, onTap: (p) => _openProgram(context, ref, p)),
            ],
          ),
        ),
      ),
    );
  }
}
