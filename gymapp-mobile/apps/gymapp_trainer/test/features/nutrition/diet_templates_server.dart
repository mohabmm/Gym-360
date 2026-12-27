import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/providers.dart';
import 'package:gymapp_trainer/features/clients/presentation/providers/client_providers.dart';

import '../../integration/helpers/test_api_client.dart';
import '../../phone/phone_harness.dart';
import 'diet_fixtures.dart';

const week = ['saturday', 'sunday', 'monday', 'tuesday', 'wednesday', 'thursday', 'friday'];

Map<String, dynamic> templateJson(String id, String name, {int calories = 2000, bool sizes = true, bool typed = false}) => {
      'id': id,
      'name': name,
      'nameEn': null,
      'calories': calories,
      'mealsPerDay': 3,
      'sizes': sizes ? {'min': 1200, 'max': 3200} : null,
      'hasTypedFoods': typed,
    };

ClientSummary client(String id, String first, String last) =>
    ClientSummary(user: UserModel(id: id, email: '$id@t', firstName: first, lastName: last, role: 'Trainee'));

/// A coach's server: their templates, their three clients (Omar already follows a plan) and the
/// ready diets. Templates saved or deleted change the list, as on the real one.
class DietServer {
  final TestApiClient t = buildTestApiClient();
  final List<Map<String, dynamic>> templates;

  /// The list cannot be loaded.
  bool isDown = false;

  /// One of the clients no longer has a package with the coach.
  bool refusesShare = false;

  DietServer({List<Map<String, dynamic>>? templates}) : templates = templates ?? [templateJson('cut', 'تنشيف الصيف')] {
    final days = {for (final d in week) d: [mealJson('Lunch', 'الغدا: فول')]};
    t.adapter
      ..onGet(ApiEndpoints.dietFoods, respond: (_) => t.adapter.ok(foodsJson()))
      ..onGet(ApiEndpoints.dietTemplates, respond: (_) => isDown ? t.adapter.error(500) : t.adapter.ok(this.templates))
      ..onGet(ApiEndpoints.dietTemplateById('cut'), respond: (_) => t.adapter.ok({...planJson(days, calories: 2000), 'id': 'cut', 'name': 'تنشيف الصيف'}))
      ..onGet(ApiEndpoints.dietTemplatePreview('cut'), respond: (_) => t.adapter.ok(planJson(days)['days']))
      ..onPost(ApiEndpoints.dietTemplates, respond: (_) {
        this.templates.insert(0, templateJson('new', 'جديد'));
        return t.adapter.ok({'id': 'new'});
      })
      ..onPut(ApiEndpoints.dietTemplateById('cut'), respond: (_) => t.adapter.ok({'id': 'cut'}))
      ..onDelete(ApiEndpoints.dietTemplateById('cut'), respond: (_) {
        this.templates.removeWhere((x) => x['id'] == 'cut');
        return t.adapter.ok('cut');
      })
      ..onGet(ApiEndpoints.dietClients, respond: (_) => t.adapter.ok(const [
            {'clientId': 'omar', 'planName': 'رمضان', 'planNameEn': 'Ramadan', 'calories': 1900},
            {'clientId': 'mona', 'planName': null, 'planNameEn': null, 'calories': 0},
            {'clientId': 'sara', 'planName': null, 'planNameEn': null, 'calories': 0},
          ]))
      ..onPost(ApiEndpoints.dietTemplateShare('cut'), respond: (_) =>
          refusesShare ? t.adapter.error(403, code: 'Nutrition.Diet.Forbidden') : t.adapter.ok({'clients': 1}))
      ..onPost(ApiEndpoints.calorieTarget, respond: (_) => t.adapter.ok(
          {'bmr': 1450, 'maintenance': 2000, 'calories': 1650, 'proteinGrams': 140, 'carbsGrams': 155, 'fatGrams': 45, 'goal': 'FatLoss'}))
      ..onGet(ApiEndpoints.readyDiets, respond: (_) => t.adapter.ok(const [
            {'key': 'ramadan', 'name': 'Ramadan', 'nameAr': 'رمضان – فطار وسحور', 'descriptionAr': 'فطار وسحور', 'mealsPerDay': 4},
          ]))
      ..onGet(ApiEndpoints.readyDietByKey('ramadan'), respond: (_) => t.adapter.ok({
            'summary': const {'key': 'ramadan', 'name': 'Ramadan', 'nameAr': 'رمضان – فطار وسحور', 'mealsPerDay': 4},
            'calories': 2000,
            'days': planJson(days)['days'],
          }));
  }

  List<Override> get overrides => [
        apiClientProvider.overrideWithValue(t.apiClient),
        clientRosterProvider.overrideWith((ref) async =>
            [client('omar', 'عمر', 'علي'), client('mona', 'منى', 'حسن'), client('sara', 'سارة', 'سمير')]),
      ];

  /// The body of the last request of [method] to [path].
  Map<String, dynamic> sent(String method, String path) =>
      t.adapter.recorded.lastWhere((r) => r.method == method && r.path == path).bodyAsMap!;

  int count(String method, String path) => t.adapter.recorded.where((r) => r.method == method && r.path == path).length;
}

const tall = Phone(size: Size(390, 1600), textScale: 1);

Future<void> openPage(WidgetTester tester, DietServer server, Widget page, {Phone phone = tall}) =>
    pumpOnPhone(tester, page, phone: phone, overrides: server.overrides);

Future<void> tapOn(WidgetTester tester, Finder what) async {
  if (what.evaluate().isEmpty) await tester.scrollUntilVisible(what, 120, scrollable: find.byType(Scrollable).last);
  await tester.ensureVisible(what);
  await tester.pumpAndSettle();
  await tester.tap(what);
  await tester.pumpAndSettle();
}
