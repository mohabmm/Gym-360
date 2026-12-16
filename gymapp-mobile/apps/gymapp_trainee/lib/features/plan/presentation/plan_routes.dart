/// pt.training_plan trainee routes (registered in core/router.dart, guarded by the flag).
class PlanRoutes {
  PlanRoutes._();

  static const String plan = '/plan';
  static const String dayPattern = '/plan/day/:dayKey';

  /// One day of the plan, read-only.
  static String day(String dayKey) => '/plan/day/${Uri.encodeComponent(dayKey)}';
}
