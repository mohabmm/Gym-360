import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../plans/data/plan_api.dart';
import '../../../../plans/data/session_plan_days.dart';
import '../../../../plans/presentation/plan_sources.dart';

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
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => FractionallySizedBox(heightFactor: 0.85, child: _TemplateSheet(isArabic: isArabic)),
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
  return slots.isEmpty ? null : (name: name, days: SessionPlanDays(planId: '', slots: slots));
}

/// See [PlanSources].
class _TemplateSheet extends StatelessWidget {
  final bool isArabic;

  const _TemplateSheet({required this.isArabic});

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: ListView(
        key: const ValueKey('session-template-sheet'),
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          Text(isArabic ? 'اختار قالب للحصة' : 'Pick a template for this session',
              style: Theme.of(context).textTheme.titleLarge),
          Text(isArabic ? 'هنملا التمارين من اليوم اللي تختاره، وتقدر تعدّل عليها.'
              : "The day you pick fills in the exercises; you can change them."),
          const SizedBox(height: 12),
          PlanSources(onPick: (choice) => Navigator.pop(context, choice)),
        ],
      ),
    );
  }
}
