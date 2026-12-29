import 'dart:convert';

import 'package:gymapp_core/gymapp_core.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'plan_draft.dart';

/// A plan that was being written when the app closed: its content, the day it starts and the
/// template it was copied from.
class UnfinishedPlan {
  final PlanDraft draft;
  final DateTime? startDate;
  final String? templateId;

  const UnfinishedPlan({required this.draft, this.startDate, this.templateId});

  Map<String, dynamic> toJson() => {
        'name': draft.name,
        'nameAr': draft.nameAr,
        'goal': draft.goal.api,
        'goalText': draft.goalText,
        'durationWeeks': draft.durationWeeks,
        'sameEveryWeek': draft.sameEveryWeek,
        'limit': draft.limit.name,
        'weeks': [
          for (final week in draft.weeks) [for (final day in week) day.toModel().toJson()]
        ],
        'startDate': startDate?.toIso8601String(),
        'templateId': templateId,
      };

  factory UnfinishedPlan.fromJson(Map<String, dynamic> json) {
    final draft = PlanDraft(
      name: json['name'] as String? ?? '',
      nameAr: json['nameAr'] as String?,
      goal: PlanGoal.parse(json['goal'] as String?),
      goalText: json['goalText'] as String? ?? '',
      durationWeeks: json['durationWeeks'] as int? ?? PlanDraft.defaultWeeks,
      sameEveryWeek: json['sameEveryWeek'] as bool? ?? true,
      weeks: [
        for (final week in json['weeks'] as List) [for (final day in week as List) _day(day as Map)]
      ],
    )..limit = PlanLimit.values.byName(json['limit'] as String);
    return UnfinishedPlan(
      draft: draft,
      startDate: DateTime.tryParse(json['startDate'] as String? ?? ''),
      templateId: json['templateId'] as String?,
    );
  }

  static DayDraft _day(Map<dynamic, dynamic> json) => DayDraft.from(PlanDayModel.fromJson(Map<String, dynamic>.from(json)));
}

/// Keeps the plan a coach is writing on the phone until it is saved or thrown away, so a call, a
/// dead battery or the phone closing the app does not cost them half an hour of work. One place per
/// coach and per plan: [key] names the client, plan or template it is for.
class PlanDraftBox {
  final String coachId;
  final String key;

  const PlanDraftBox({required this.coachId, required this.key});

  String get _place => 'plan_draft:$coachId:$key';

  static Box<dynamic>? get _box => Hive.isBoxOpen(StorageKeys.settingsBox) ? Hive.box<dynamic>(StorageKeys.settingsBox) : null;

  /// Null when nothing was left behind, or it can no longer be read.
  UnfinishedPlan? read() {
    final saved = _box?.get(_place);
    if (saved is! String) return null;
    try {
      return UnfinishedPlan.fromJson(Map<String, dynamic>.from(jsonDecode(saved) as Map));
    } catch (_) {
      forget();
      return null;
    }
  }

  void keep(UnfinishedPlan plan) => _box?.put(_place, jsonEncode(plan.toJson()));

  void forget() => _box?.delete(_place);
}
