import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// What the app understands when the API refuses something: a feature the gym does not have,
/// a full plan, a suspended gym, or a field typed wrong.
class _Rejected implements ErrorInterceptorHandler {
  DioException? error;

  @override
  void reject(DioException error, [bool callFollowingErrorInterceptor = false]) => this.error = error;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

ApiException _refusal(int status, Object? body) {
  final request = RequestOptions(path: '/x');
  final handler = _Rejected();
  ErrorInterceptor().onError(
    DioException(
      requestOptions: request,
      type: DioExceptionType.badResponse,
      response: Response(requestOptions: request, statusCode: status, data: body),
    ),
    handler,
  );
  return handler.error!.error! as ApiException;
}

Map<String, dynamic> _errors(List<Object> errors) => {'data': null, 'errors': errors};

void main() {
  test('what is gone, and why somebody may not sign in, is kept so the screen can say it', () {
    final gone = _refusal(404, _errors([{'code': 'Billing.TemplateNotFound', 'message': 'x'}]));
    expect((gone.runtimeType, gone.errorCode), (NotFoundException, 'Billing.TemplateNotFound'));
    final out = _refusal(401, _errors([{'code': 'Users.AccountDeleted', 'message': 'x'}]));
    expect((out.runtimeType, out.errorCode), (UnauthorizedException, 'Users.AccountDeleted'));
    expect(_refusal(404, null).errorCode, 'NOT_FOUND');
  });

  test('a feature that is off for the gym says which one, and tells the app to hide it', () async {
    final hidden = expectLater(FeatureFlagSignals.featureDisabled, emitsInOrder(['nutrition', 'CLASSES']));

    final off = _refusal(403, _errors([{'code': 'FEATURE_DISABLED:nutrition', 'message': 'off'}]));
    final gated = _refusal(403, _errors([
      {'code': 'PLAN.FEATURE_NOT_AVAILABLE', 'message': 'no', 'meta': {'feature': 'CLASSES', 'requiredPlan': 'Pro'}},
    ]));

    expect((off as FeatureDisabledException).featureKey, 'nutrition');
    expect(((gated as FeatureGatedException).featureCode, gated.requiredPlan), ('CLASSES', 'Pro'));
    await hidden;
  });

  test('a full plan says how many are used, out of how many', () {
    final full = _refusal(403, _errors([
      {'code': 'PLAN.LIMIT_EXCEEDED', 'message': 'full', 'meta': {'currentUsage': 50, 'limit': 50, 'resource': 'members'}},
    ])) as StorageLimitException;

    expect((full.currentCount, full.maxCount, full.resourceType), (50, 50, 'members'));
  });

  test('a full plan with no numbers in the reply shows zeros, not a crash', () {
    final full = _refusal(403, _errors([{'code': 'PLAN.STORAGE_LIMIT_REACHED', 'message': 'full'}])) as StorageLimitException;

    expect((full.currentCount, full.maxCount), (0, 0));
  });

  test('a wrong field is told apart from the headline, and only a validation error names a field', () {
    final error = _refusal(400, _errors([
      {'code': 'VALIDATION_ERROR', 'message': 'رقم الموبايل غلط', 'meta': {'field': 'Phone'}},
      {'code': 'Members.Duplicate', 'message': 'العضو موجود', 'meta': {'field': 'Name'}},
      '',
      'اكتب الاسم',
    ])) as ValidationException;

    expect(error.message, 'رقم الموبايل غلط');
    expect(error.fieldErrors, {'Phone': 'رقم الموبايل غلط'});
    expect(error.errors, ['رقم الموبايل غلط', 'العضو موجود', 'اكتب الاسم']);
  });

  test("the reply's own headline wins over its list of errors", () {
    final error = _refusal(409, {
      'message': 'الباقة اتباعت قبل كده',
      'errors': [{'code': 'Billing.Duplicate', 'message': 'duplicate'}],
    });

    expect((error.message, error.statusCode, error.errorCode), ('الباقة اتباعت قبل كده', 409, 'Billing.Duplicate'));
  });

  // Every 400 used to arrive as "VALIDATION_ERROR": a coach whose client had no sessions left
  // was told only that saving failed, and the desk never read "the phone number is not valid".
  test('a refusal keeps its reason: no sessions left, too early to start, wrong phone number', () {
    ApiException refused(String code) => _refusal(400, _errors([{'code': code, 'message': 'in English'}]));

    for (final code in ['Scheduling.NoSessionsRemaining', 'Scheduling.SessionTooEarly', 'User.InvalidPhoneNumber']) {
      expect(refused(code).errorCode, code);
      expect(refused(code), isA<ValidationException>());
    }
    expect(_refusal(400, _errors(const [])).errorCode, 'VALIDATION_ERROR');
  });
}
