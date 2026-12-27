import 'dart:typed_data';

import 'package:dio/dio.dart';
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

/// A template of three meals, 2000 kcal, in the coach's list. For another one, change a copy:
/// `{...cutJson, 'name': 'تضخيم'}`.
const cutJson = <String, dynamic>{
  'id': 'cut',
  'name': 'تنشيف الصيف',
  'nameEn': null,
  'calories': 2000,
  'mealsPerDay': 3,
  'sizes': {'min': 1200, 'max': 3200},
  'hasTypedFoods': false,
};

ClientSummary client(String id, String first, String last) =>
    ClientSummary(user: UserModel(id: id, email: '$id@t', firstName: first, lastName: last, role: 'Trainee'));

/// A coach's server: their templates, their three clients (Omar already follows a plan) and the
/// ready diets. Templates saved or deleted change the list, as on the real one.
class DietServer {
  final TestApiClient t = buildTestApiClient();
  final List<Map<String, dynamic>> templates;

  /// The template's meals.
  Map<String, dynamic> dayJson = planJson({for (final d in week) d: [mealJson('Lunch', 'الغدا: فول')]}, calories: 2000);

  /// The coach's clients, and the plan each follows.
  List<Map<String, dynamic>> clients = const [
    {'clientId': 'omar', 'planName': 'رمضان', 'planNameEn': 'Ramadan', 'calories': 1900},
    {'clientId': 'mona', 'planName': null, 'planNameEn': null, 'calories': 0},
    {'clientId': 'sara', 'planName': null, 'planNameEn': null, 'calories': 0},
  ];

  /// The list cannot be loaded.
  bool isDown = false;

  /// One of the clients no longer has a package with the coach.
  bool refusesShare = false;
  String shareRefusal = 'Nutrition.Diet.Forbidden';

  /// The clients whose package with the coach ended; the list leaves them out.
  final Set<String> gone = {};

  /// The clients' names cannot be loaded.
  bool isRosterDown = false;

  /// How long an answer takes, by path; the rest come at once.
  final Map<String, Duration> slow = {};

  DietServer({List<Map<String, dynamic>>? templates}) : templates = templates ?? [cutJson] {
    t.apiClient.dio.httpClientAdapter = _SlowAdapter(t.adapter, slow);
    t.adapter
      ..onGet(ApiEndpoints.dietFoods, respond: (_) => t.adapter.ok(foodsJson()))
      ..onGet(ApiEndpoints.dietTemplates, respond: (_) => isDown ? t.adapter.error(500) : t.adapter.ok(this.templates))
      ..onGet(ApiEndpoints.dietTemplateById('cut'), respond: (_) => t.adapter.ok({...dayJson, 'id': 'cut', 'name': 'تنشيف الصيف'}))
      ..onGet(ApiEndpoints.dietTemplatePreview('cut'), respond: (_) => t.adapter.ok(dayJson['days']))
      ..onPost(ApiEndpoints.dietTemplates, respond: (_) {
        this.templates.insert(0, {...cutJson, 'id': 'new', 'name': 'جديد'});
        return t.adapter.ok({'id': 'new'});
      })
      ..onPut(ApiEndpoints.dietTemplateById('cut'), respond: (_) => t.adapter.ok({'id': 'cut'}))
      ..onDelete(ApiEndpoints.dietTemplateById('cut'), respond: (_) {
        this.templates.removeWhere((x) => x['id'] == 'cut');
        return t.adapter.ok('cut');
      })
      ..onGet(ApiEndpoints.dietClients, respond: (_) => t.adapter.ok([
            for (final c in clients)
              if (!gone.contains(c['clientId'])) c,
          ]))
      ..onPost(ApiEndpoints.dietTemplateShare('cut'), respond: (_) =>
          refusesShare ? t.adapter.error(403, code: shareRefusal) : t.adapter.ok({'clients': 1}))
      ..onPost(ApiEndpoints.calorieTarget, respond: (_) => t.adapter.ok(
          {'bmr': 1450, 'maintenance': 2000, 'calories': 1650, 'proteinGrams': 140, 'carbsGrams': 155, 'fatGrams': 45, 'goal': 'FatLoss'}))
      ..onGet(ApiEndpoints.readyDiets, respond: (_) => t.adapter.ok(const [
            {'key': 'ramadan', 'name': 'Ramadan', 'nameAr': 'رمضان – فطار وسحور', 'descriptionAr': 'فطار وسحور', 'mealsPerDay': 4},
          ]))
      ..onGet(ApiEndpoints.readyDietByKey('ramadan'), respond: (_) => t.adapter.ok({
            'summary': const {'key': 'ramadan', 'name': 'Ramadan', 'nameAr': 'رمضان – فطار وسحور', 'mealsPerDay': 4},
            'calories': 2000,
            'days': dayJson['days'],
          }));
  }

  List<Override> get overrides => [
        clientDetailProvider.overrideWith((ref, id) async {
          await Future<void>.delayed(slow[clientDetail] ?? Duration.zero);
          throw const ApiException(message: 'nothing known', statusCode: 404);
        }),
        apiClientProvider.overrideWithValue(t.apiClient),
        clientRosterProvider.overrideWith((ref) async {
          final wait = slow[roster];
          if (wait != null) await Future<void>.delayed(wait);
          if (isRosterDown) throw const ApiException(message: 'down', statusCode: 500);
          return [client('omar', 'عمر', 'علي'), client('mona', 'منى', 'حسن'), client('sara', 'سارة', 'سمير')];
        }),
      ];

  /// The key of the clients' names in [slow].
  static const roster = 'roster';

  /// What the app knows of a client's body, in [slow].
  static const clientDetail = 'client';

  /// The body of the last request of [method] to [path].
  Map<String, dynamic> sent(String method, String path) =>
      t.adapter.recorded.lastWhere((r) => r.method == method && r.path == path).bodyAsMap!;

  int count(String method, String path) => t.adapter.recorded.where((r) => r.method == method && r.path == path).length;
}

/// Answers late, as on a weak signal.
class _SlowAdapter implements HttpClientAdapter {
  final HttpClientAdapter _server;
  final Map<String, Duration> _slow;

  _SlowAdapter(this._server, this._slow);

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    final answer = await _server.fetch(options, requestStream, cancelFuture);
    final wait = _slow[options.path];
    if (wait != null) await Future<void>.delayed(wait);
    return answer;
  }

  @override
  void close({bool force = false}) => _server.close(force: force);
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

/// A tap whose answer has not come yet: what is on screen a moment after it.
Future<void> tapAndLook(WidgetTester tester, Finder what) async {
  await tester.tap(what);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
}
