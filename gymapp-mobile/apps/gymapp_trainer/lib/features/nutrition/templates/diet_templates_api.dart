import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../core/providers.dart';
import '../diet/diet_api.dart';
import '../diet/diet_draft.dart';
import 'diet_template_models.dart';

Map<String, dynamic> _json(dynamic data) => Map<String, dynamic>.from(data as Map);

/// The coach's own templates, the last changed first.
final dietTemplatesProvider = FutureProvider.autoDispose<List<DietTemplateModel>>((ref) async {
  return ref.watch(apiClientProvider).get<List<DietTemplateModel>>(
        ApiEndpoints.dietTemplates,
        parser: (data) => [for (final item in data as List) DietTemplateModel.fromJson(_json(item))],
      );
});

/// A template with all its meals, to change it.
final dietTemplateProvider = FutureProvider.autoDispose.family<DietPlanModel, String>((ref, id) async {
  return ref.watch(apiClientProvider).get<DietPlanModel>(
        ApiEndpoints.dietTemplateById(id),
        parser: (data) => DietPlanModel.fromJson(_json(data)),
      );
});

/// A template's week in the amounts a client of these calories would get.
final dietTemplatePreviewProvider =
    FutureProvider.autoDispose.family<List<DietDayModel>, ({String id, int calories})>((ref, args) async {
  return ref.watch(apiClientProvider).get<List<DietDayModel>>(
        ApiEndpoints.dietTemplatePreview(args.id),
        queryParameters: {'calories': args.calories},
        parser: (data) => [for (final item in data as List) DietDayModel.fromJson(_json(item))],
      );
});

/// The clients the coach can give a diet to, with the plan each follows now.
final dietClientsProvider = FutureProvider.autoDispose<List<DietClientModel>>((ref) async {
  return ref.watch(apiClientProvider).get<List<DietClientModel>>(
        ApiEndpoints.dietClients,
        parser: (data) => [for (final item in data as List) DietClientModel.fromJson(_json(item))],
      );
});

/// Saving, deleting and giving the coach's templates.
class DietTemplatesApi {
  final Ref _ref;

  DietTemplatesApi(this._ref);

  ApiClient get _api => _ref.read(apiClientProvider);

  /// Saves [draft] as a new template, or as the one with [id]. Answers with its id.
  Future<String> save(DietDraft draft, {String? id}) async {
    String idOf(dynamic data) => '${_json(data)['id']}';
    final saved = id == null
        ? await _api.post<String>(ApiEndpoints.dietTemplates, data: draft.toJson(), parser: idOf)
        : await _api.put<String>(ApiEndpoints.dietTemplateById(id), data: draft.toJson(), parser: idOf);
    if (!mutOn(9614)) { _ref.invalidate(dietTemplatesProvider); }
    if (!mutOn(9615)) { _ref.invalidate(dietTemplateProvider(saved)); }
    return saved;
  }

  Future<void> delete(String id) async {
    if (!mutOn(9616)) { await _api.delete(ApiEndpoints.dietTemplateById(id)); }
    if (!mutOn(9617)) { _ref.invalidate(dietTemplatesProvider); }
  }

  /// Gives each client a plan from the template [id], sized to their calories (null = as written).
  Future<void> share(String id, Map<String, int?> caloriesOf) async {
    if (!mutOn(9618)) { await _api.postVoid(ApiEndpoints.dietTemplateShare(id), data: {
      'clients': [
        for (final MapEntry(key: clientId, value: calories) in caloriesOf.entries) {'clientId': clientId, 'calories': calories},
      ],
    }); }
    if (!mutOn(9619)) { _ref.invalidate(dietClientsProvider); }
    if (!mutOn(9620)) { caloriesOf.keys.map(clientDietProvider.call).forEach(_ref.invalidate); }
  }
}

final dietTemplatesApiProvider = Provider<DietTemplatesApi>(DietTemplatesApi.new);
