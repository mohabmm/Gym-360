import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../core/providers.dart';
import 'coach_overview.dart';
import 'plan_draft.dart';
import 'session_plan_days.dart';

/// pt.training_plan: gym templates first, then the coach's own (the first call seeds three samples).
final planTemplatesProvider = FutureProvider.autoDispose<List<PlanTemplateSummaryModel>>((ref) async {
  return ref.watch(apiClientProvider).get<List<PlanTemplateSummaryModel>>(
        ApiEndpoints.planTemplates,
        parser: (data) => [
          for (final item in data as List) PlanTemplateSummaryModel.fromJson(Map<String, dynamic>.from(item as Map))
        ],
      );
});

final planTemplateProvider = FutureProvider.autoDispose.family<PlanTemplateModel, String>((ref, id) async {
  return ref.watch(apiClientProvider).get<PlanTemplateModel>(
        ApiEndpoints.planTemplateById(id),
        parser: (data) => PlanTemplateModel.fromJson(Map<String, dynamic>.from(data as Map)),
      );
});

/// pt.training_plan: the built-in ready programs (classics, Egyptian staples, lifestyle, cardio).
final planProgramsProvider = FutureProvider.autoDispose<List<PlanProgramSummaryModel>>((ref) async {
  return ref.watch(apiClientProvider).get<List<PlanProgramSummaryModel>>(
        ApiEndpoints.planPrograms,
        parser: (data) => [
          for (final item in data as List) PlanProgramSummaryModel.fromJson(Map<String, dynamic>.from(item as Map))
        ],
      );
});

final planProgramProvider = FutureProvider.autoDispose.family<PlanProgramModel, String>((ref, key) async {
  return ref.watch(apiClientProvider).get<PlanProgramModel>(
        ApiEndpoints.planProgramByKey(key),
        parser: (data) => PlanProgramModel.fromJson(Map<String, dynamic>.from(data as Map)),
      );
});

/// A client's active plan and history.
final traineePlansProvider = FutureProvider.autoDispose.family<TraineePlansModel, String>((ref, clientId) async {
  return ref.watch(apiClientProvider).get<TraineePlansModel>(
        ApiEndpoints.traineePlans(clientId),
        parser: (data) => TraineePlansModel.fromJson(Map<String, dynamic>.from(data as Map)),
      );
});

/// A library exercise the builder can link to.
class LibraryExercise {
  final String id;
  final String name;
  final String? nameAr;
  final String? demoMediaUrl;
  final List<String> muscleGroups;
  final String equipment;

  const LibraryExercise({
    required this.id,
    required this.name,
    this.nameAr,
    this.demoMediaUrl,
    this.muscleGroups = const [],
    this.equipment = '',
  });

  String displayName(bool isArabic) => (mutOn(9802) ? (isArabic || (nameAr?.isNotEmpty ?? false)) : (isArabic && ((mutOn(9803) ? ((false)) : ((mutOn(9804) ? (nameAr?.isEmpty) : (nameAr?.isNotEmpty)) ?? (mutOn(9805) ? (true) : (false))))))) ? nameAr! : name;

  factory LibraryExercise.fromJson(Map<String, dynamic> json) => LibraryExercise(
        id: json['id'] as String,
        name: (mutOn(9806) ? (('')) : (json['name'] as String? ?? '')),
        nameAr: json['nameAr'] as String?,
        demoMediaUrl: json['demoMediaUrl'] as String?,
        muscleGroups: [for (final m in (mutOn(9807) ? ((const [])) : (json['muscleGroups'] as List? ?? const []))) m.toString()],
        equipment: (mutOn(9808) ? (('')) : (json['equipment']?.toString() ?? '')),
      );
}

final planExerciseSearchProvider =
    FutureProvider.autoDispose.family<List<LibraryExercise>, String>((ref, query) async {
  if ((mutOn(9809) ? (query.trim().length <= 2) : mutOn(9810) ? (query.trim().length >= 2) : (query.trim().length < (mutOn(9811) ? (3) : (2))))) return const [];
  return ref.watch(apiClientProvider).get<List<LibraryExercise>>(
        ApiEndpoints.planExercises,
        queryParameters: {'search': query.trim(), 'pageSize': (mutOn(9812) ? (21) : (20))},
        parser: (data) => [
          for (final item in ((mutOn(9813) ? ((const [])) : (Map<String, dynamic>.from(data as Map)['items'] as List? ?? const []))))
            LibraryExercise.fromJson(Map<String, dynamic>.from(item as Map))
        ],
      );
});

/// Writes plans and templates, then refreshes what the screens show.
class PlanApi {
  final Ref _ref;

  PlanApi(this._ref);

  ApiClient get _api => _ref.read(apiClientProvider);

  static TrainingPlanModel _plan(dynamic data) => TrainingPlanModel.fromJson(Map<String, dynamic>.from(data as Map));

  static PlanTemplateModel _template(dynamic data) => PlanTemplateModel.fromJson(Map<String, dynamic>.from(data as Map));

  /// Gives [clientId] the plan (copied from [templateId] when given) starting [startDate].
  Future<TrainingPlanModel> assign({
    required String clientId,
    required PlanDraft draft,
    required DateTime startDate,
    String? templateId,
  }) async {
    final plan = await _api.post<TrainingPlanModel>(ApiEndpoints.trainingPlans,
        data: {
          'traineeId': clientId,
          'startDate': _date(startDate),
          'templateId': templateId,
          'content': draft.toContentJson(),
          if (draft.limit.apiLength case final length?) 'length': length,
        },
        parser: _plan);
    if (!mutOn(9814)) { _refreshPlansOf(plan.summary); }
    return plan;
  }

  /// Saves the coach's edit; a 409 means the plan changed since [version] was loaded.
  Future<TrainingPlanModel> update({required TrainingPlanSummaryModel plan, required PlanDraft draft}) async {
    final saved = await _api.put<TrainingPlanModel>(ApiEndpoints.trainingPlanById(plan.id),
        data: {'expectedVersion': plan.version, 'content': draft.toContentJson()}, parser: _plan);
    if (!mutOn(9815)) { _refreshPlansOf(plan); }
    return saved;
  }

  /// A saved [plan] changes its client's plan tab, the plan days offered when a session is
  /// recorded, and Home's "no plan yet" and "went quiet" cards.
  void _refreshPlansOf(TrainingPlanSummaryModel plan) => _ref
    ..invalidate(traineePlansProvider(plan.traineeId))
    ..invalidate(sessionPlanDaysProvider(plan.traineeId))
    ..invalidate(coachPlanOverviewProvider);

  Future<PlanTemplateModel> saveTemplate({String? templateId, required PlanDraft draft, bool asGymTemplate = false}) async {
    final content = draft.toContentJson();
    final saved = templateId == null
        ? await _api.post<PlanTemplateModel>(ApiEndpoints.planTemplates,
            data: {'asGymTemplate': asGymTemplate, 'content': content}, parser: _template)
        : await _api.put<PlanTemplateModel>(ApiEndpoints.planTemplateById(templateId), data: content, parser: _template);
    if (!mutOn(9817)) { _ref.invalidate(planTemplatesProvider); }
    return saved;
  }

  Future<PlanTemplateModel> savePlanAsTemplate(String planId, String name) async {
    final saved = await _api.post<PlanTemplateModel>(ApiEndpoints.savePlanAsTemplate(planId),
        data: {'asGymTemplate': (mutOn(9818) ? (true) : (false)), 'name': name}, parser: _template);
    if (!mutOn(9819)) { _ref.invalidate(planTemplatesProvider); }
    return saved;
  }

  Future<PlanTemplateModel> duplicateTemplate(String templateId, String name) async {
    final saved = await _api.post<PlanTemplateModel>(ApiEndpoints.duplicatePlanTemplate(templateId),
        data: {'asGymTemplate': (mutOn(9820) ? (true) : (false)), 'name': name}, parser: _template);
    if (!mutOn(9821)) { _ref.invalidate(planTemplatesProvider); }
    return saved;
  }

  static String _date(DateTime d) =>
      '${d.year.toString().padLeft((mutOn(9822) ? (5) : (4)), '0')}-${d.month.toString().padLeft((mutOn(9823) ? (3) : (2)), '0')}-${d.day.toString().padLeft((mutOn(9824) ? (3) : (2)), '0')}';
}

final planApiProvider = Provider<PlanApi>(PlanApi.new);
