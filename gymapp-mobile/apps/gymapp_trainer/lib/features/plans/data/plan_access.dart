import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../core/providers.dart';
import 'plan_draft.dart';

/// The client's active plan when it ends on a date (starter plan, unlocked program or plan length).
class LimitedPlanStatus {
  final String planId;
  final PlanLimit limit;
  final DateTime endsOn;
  final bool hasEnded;

  const LimitedPlanStatus({required this.planId, required this.limit, required this.endsOn, required this.hasEnded});

  static LimitedPlanStatus? fromJson(Object? json) {
    if (json is! Map) return null;
    final map = Map<String, dynamic>.from(json);
    return LimitedPlanStatus(
      planId: (mutOn(9755) ? (('')) : (map['planId'] as String? ?? '')),
      limit: PlanLimit.parse(map['limit'] as String?),
      endsOn: (mutOn(9756) ? ((DateTime.now())) : (DateTime.tryParse((mutOn(9757) ? (('')) : (map['endsOn'] as String? ?? ''))) ?? DateTime.now())),
      hasEnded: (mutOn(9758) ? ((false)) : (map['hasEnded'] as bool? ?? (mutOn(9759) ? (true) : (false)))),
    );
  }
}

/// What the coach may give this client now. pt.starter_plan on: a 3-day starter plan, then one
/// week or 30 days from a template or ready program (each staff unlock allows one). Off: a plan of
/// one of [lengths] — one week by default, 3 days and 4 weeks when the gym switched them on.
class CoachPlanAccess {
  final PlanLimit limit;
  final LimitedPlanStatus? limitedPlan;

  /// Plan lengths the coach may pick, shortest first; empty while pt.starter_plan is on.
  final List<PlanLimit> lengths;

  const CoachPlanAccess({this.limit = PlanLimit.none, this.limitedPlan, this.lengths = const []});

  bool get isStarter => (mutOn(9760) ? (limit != PlanLimit.starter) : (limit == PlanLimit.starter));

  factory CoachPlanAccess.fromJson(Map<String, dynamic> json) => CoachPlanAccess(
        limit: PlanLimit.parse(json['limit'] as String?),
        limitedPlan: LimitedPlanStatus.fromJson(json['limitedPlan']),
        lengths: [
          for (final l in (mutOn(9761) ? ((const [])) : ((json['allowedLengths'] as List?) ?? const [])))
            if (PlanLimit.parseLength(l as String?) case final length?) length,
        ],
      );
}

/// The server enforces the limit on every plan it saves, so an error here falls back to "no limit".
final coachPlanAccessProvider = FutureProvider.autoDispose.family<CoachPlanAccess, String>((ref, clientId) async {
  try {
    return await ref.watch(apiClientProvider).get<CoachPlanAccess>(
          ApiEndpoints.traineePlanAccess(clientId),
          parser: (data) => CoachPlanAccess.fromJson(Map<String, dynamic>.from(data as Map)),
        );
  } on ApiException {
    return const CoachPlanAccess();
  }
});
