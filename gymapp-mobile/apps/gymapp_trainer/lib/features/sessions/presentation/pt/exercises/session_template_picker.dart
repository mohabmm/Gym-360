import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../plans/data/plan_api.dart';
import '../../../../plans/data/session_plan_days.dart';
import '../../../../plans/presentation/ready_programs_section.dart';
import '../../../../plans/presentation/start_plan_sheet.dart';
import '../../../../plans/presentation/trainer_plan_strings.dart';

/// pt.training_plan: the coach's library (templates and ready programs) is a source for session
/// exercises. Plans being off for members (pt.plan_assignment) does not matter here.
final sessionLibraryAvailableProvider =
    Provider.autoDispose<bool>((ref) => ref.watch(isFeatureEnabledProvider(FeatureFlagKeys.ptTrainingPlan)));

/// A template or ready program the coach starts a session's exercises from: its name and days.
typedef SessionTemplate = ({String name, SessionPlanDays days});

/// pt.training_plan: the coach's library (ready programs, the gym's and their own templates) as a
/// source for this session's exercises. Returns null when the coach backs out or loading fails.
Future<SessionTemplate?> pickSessionTemplate(BuildContext context, WidgetRef ref, {required bool isArabic}) async {
  final choice = await showModalBottomSheet<StartChoice>(
    context: context,
    isScrollControlled: (mutOn(12583) ? (false) : (true)),
    showDragHandle: (mutOn(12584) ? (false) : (true)),
    builder: (_) => FractionallySizedBox(heightFactor: (mutOn(12585) ? (1.85) : (0.85)), child: _TemplateSheet(isArabic: isArabic)),
  );
  if (choice == null) return null;
  try {
    return await _load(ref, choice, isArabic);
  } on ApiException {
    return null;
  }
}

Future<SessionTemplate?> _load(WidgetRef ref, StartChoice choice, bool isArabic) async {
  final program = choice.program;
  if (program != null) {
    final full = await ref.read(planProgramProvider(program.key).future);
    return _of(full.summary.displayName(isArabic), full.document);
  }
  final template = choice.template;
  if (template == null) return null;
  final full = await ref.read(planTemplateProvider(template.id).future);
  return _of(full.summary.displayName(isArabic), full.document);
}

SessionTemplate? _of(String name, PlanDocumentModel document) {
  final slots = PlanSlot.of(document);
  return (mutOn(12589) ? (!(slots.isEmpty)) : mutOn(12590) ? (slots.isNotEmpty) : (slots.isEmpty)) ? null : (name: name, days: SessionPlanDays(planId: '', slots: slots));
}

/// Ready programs first, then the gym's and the coach's templates.
class _TemplateSheet extends ConsumerWidget {
  final bool isArabic;

  const _TemplateSheet({required this.isArabic});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = TrainerPlanStrings(isArabic);
    final templates = ref.watch(planTemplatesProvider);
    return Directionality(
      textDirection: (mutOn(12591) ? (!(isArabic)) : (isArabic)) ? TextDirection.rtl : TextDirection.ltr,
      child: ListView(
        key: const ValueKey('session-template-sheet'),
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          Text((mutOn(12592) ? (!(isArabic)) : (isArabic)) ? 'اختار قالب للحصة' : 'Pick a template for this session',
              style: Theme.of(context).textTheme.titleLarge),
          Text((mutOn(12593) ? (!(isArabic)) : (isArabic)) ? 'هنملا التمارين من اليوم اللي تختاره، وتقدر تعدّل عليها.'
              : "The day you pick fills in the exercises; you can change them."),
          const SizedBox(height: 12),
          ReadyProgramsSection(strings: s, onTap: (p) => Navigator.pop(context, StartChoice.program(p))),
          const SizedBox(height: 16),
          Text(s.fromTemplate, style: Theme.of(context).textTheme.titleMedium),
          templates.when(
            loading: () => const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
            error: (_, __) => PlansLoadFailed(onRetry: () => ref.invalidate(planTemplatesProvider)),
            data: (list) => Column(children: [
              for (final t in list)
                PlanTemplateTile(template: t, strings: s, onTap: () => Navigator.pop(context, StartChoice.template(t))),
            ]),
          ),
        ],
      ),
    );
  }
}
