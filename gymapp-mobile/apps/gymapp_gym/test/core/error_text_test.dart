import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/error_text.dart';

import '../integration/helpers/test_api_client.dart';

void _plainWordsTests() {
  test('translates known backend messages to Arabic', () {
    const error = ApiException(
      message: 'The member is already added to this gym.',
      statusCode: 400,
    );
    expect(
      staffErrorText(error, isArabic: true),
      'العضو مضاف بالفعل إلى هذا الجيم.',
    );
    expect(staffErrorText(error, isArabic: false), error.message);
  });

  test('falls back to a status-based Arabic message for generic errors', () {
    const error = ForbiddenException(message: 'Something went wrong.');
    expect(
      staffErrorText(error, isArabic: true),
      'ليس لديك صلاحية لتنفيذ هذا الإجراء.',
    );
  });

  test('a slow or unreachable server reads in Arabic, without the API host', () {
    const offline = ApiException(
      message: 'Could not reach the server. Check your internet connection '
          'or that the API host (https://api.gym.example) is correct.',
      errorCode: 'NETWORK_ERROR',
    );
    const timeout = ApiException(message: 'The server is taking too long to respond.', statusCode: 408, errorCode: 'TIMEOUT');

    expect(staffErrorText(offline, isArabic: true), 'مش قادرين نوصل للسيرفر. اتأكد من النت وجرّب تاني.');
    expect(staffErrorText(timeout, isArabic: true), 'السيرفر اتأخر في الرد. جرّب تاني.');
    expect(staffErrorText(offline, isArabic: false), isNot(contains('gym.example')));
  });

  test('a message the app wrote itself is shown without the "Exception:" prefix', () {
    expect(staffErrorText(Exception('العضو غير موجود'), isArabic: true), 'العضو غير موجود');
  });
}

void _everyAnswerTests() {
  test('the server codes the desk meets read in plain Arabic and English, never as the server wrote them', () {
    const cases = {
      'User.Email.AlreadyExists': 'A member with this email is already registered. Use "Add existing member" to link them to your gym.',
      'User.Phone.AlreadyExists': 'A member with this phone number is already registered. Use "Add existing member" to link them to your gym.',
      'User.InvalidPhoneNumber': 'The provided phone number is not valid.',
      'Billing.Trial.AlreadyExists': 'This trainee already had a free trial.',
      'User.AlreadyInGymInAnotherRole.Conflict': 'This person already belongs to this gym in another role.',
      'Gyms.MemberNumber.AlreadyExists': 'Another member of this gym already has this member number.',
      'Billing.CoachNotInGym': 'This coach is not at the gym any more. Pick another coach.',
      'Billing.Coach.AlreadyExists': 'This member already has a coach with sessions left. Assign a new coach after those sessions are used.',
    };

    for (final MapEntry(key: code, value: fromServer) in cases.entries) {
      final error = ApiException(message: fromServer, statusCode: 409, errorCode: code);
      final arabic = staffErrorText(error, isArabic: true);
      final english = staffErrorText(error, isArabic: false);

      expect(arabic, matches(RegExp(r'^[^A-Za-z]+$')), reason: '$code must not show English on an Arabic screen');
      expect(english, isNot(fromServer), reason: '$code has its own English wording');
      expect(english, isNot(contains('Add existing member')), reason: 'the desk app has no such button');
    }
  });

  test('a second decision on a reviewed session says so, with or without the server code', () {
    const sentence = 'Only a session the trainee disputed can be reversed.';
    const asValidation = ValidationException(message: sentence);
    const withCode = ApiException(message: 'reworded later', statusCode: 409, errorCode: 'Scheduling.SessionNotDisputed');

    for (final error in [asValidation, withCode]) {
      expect(staffErrorText(error, isArabic: true), 'الحصة دي اتراجعت خلاص.');
      expect(staffErrorText(error, isArabic: false), 'This session was already reviewed.');
      expect(sessionAlreadyReviewed(error), isTrue);
    }
    expect(sessionAlreadyReviewed(const ValidationException(message: 'Bad phone number')), isFalse);
  });

  test('"member not found" spells «اتأكد» the way the other messages do', () {
    const unknown = ApiException(message: 'The check-in is invalid.', statusCode: 400, errorCode: 'Gyms.InvalidCheckIn');

    expect(staffErrorText(unknown, isArabic: true), 'العضو غير موجود. اتأكد من الرقم أو اسأل الموظف.');
  });

  test('an answer nobody mapped falls back to a plain line for its status on an Arabic screen', () {
    String arabic(int? status) => staffErrorText(ApiException(message: 'Unmapped detail', statusCode: status), isArabic: true);

    expect(arabic(422), 'البيانات مش مظبوطة. راجعها وجرّب تاني.');
    expect(arabic(409), 'العملية دي اتعملت قبل كده، أو بتتعارض مع حاجة موجودة.');
    expect(arabic(503), 'حصلت مشكلة في السيرفر. جرّب تاني بعد شوية.');
    expect(arabic(null), 'حدث خطأ. يرجى المحاولة مرة أخرى.');
  });

  test('an English screen shows what the server wrote only for a refused request', () {
    const refused = ApiException(message: 'The class is full and waitlist is not enabled.', statusCode: 409);
    const crashed = ApiException(message: 'NullReferenceException at GymApp.Billing', statusCode: 500);
    const unread = ApiException(message: "type 'Null' is not a subtype of type 'String'");

    expect(staffErrorText(refused, isArabic: false), refused.message);
    expect(staffErrorText(crashed, isArabic: false), 'The server had a problem. Please try again shortly.');
    expect(staffErrorText(unread, isArabic: false), 'Something went wrong. Please try again.');
  });

  test('a crash inside the app never reaches the screen as it is', () {
    final crash = StateError('Trainer 4f2a not found');

    expect(staffErrorText(crash, isArabic: true), 'حدث خطأ. يرجى المحاولة مرة أخرى.');
    expect(staffErrorText(crash, isArabic: false), 'Something went wrong. Please try again.');
    expect(staffErrorText(Exception('No active gym selected'), isArabic: true), 'الحساب ده مش مربوط بجيم. سجّل الدخول تاني.');
  });
}

void _staffErrorTextTests() {
  _plainWordsTests();
  _everyAnswerTests();
}

void main() {
  group('through the real client', _throughTheRealClientTests);
  group('staffErrorText', _staffErrorTextTests);
}

/// What the desk reads when the server really answers [status] with [code].
Future<String> _readAfter(int status, String code) async {
  final server = buildTestApiClient();
  server.adapter.onPut('/x', respond: (_) => server.adapter.error(status, code: code, message: 'in English'));
  try {
    await server.apiClient.put<void>('/x', parser: (_) {});
  } catch (e) {
    return staffErrorText(e, isArabic: true);
  }
  throw StateError('the server should have refused');
}

/// The tests above build the error by hand; these go through the client the app uses, which
/// used to drop the reason of every 400 on the way.
void _throughTheRealClientTests() {
  test('a wrong phone number is named, not "check the details"', () async {
    expect(await _readAfter(400, 'User.InvalidPhoneNumber'), 'رقم الموبايل مش صحيح. اكتبه زي 01012345678.');
  });

  test("another account's email, a taken phone and a used-up trial each say what is wrong", () async {
    expect(await _readAfter(400, 'User.EmailReservedForOtherRole'), startsWith('الإيميل ده مستخدم في حساب تاني'));
    expect(await _readAfter(409, 'User.Phone.AlreadyExists'), 'رقم الموبايل ده متسجل قبل كده باسم عضو تاني.');
    expect(await _readAfter(409, 'Billing.Trial.AlreadyExists'), startsWith('العضو ده أخد حصص تجريبية مجانية'));
  });

  test("a full plan and a suspended gym say so, not \"you have no permission\"", () async {
    expect(await _readAfter(403, 'PLAN.LIMIT_EXCEEDED'), startsWith('الباقة اللي الجيم مشترك فيها وصلت لأقصى عدد'));
    expect(await _readAfter(403, 'GYM_SUSPENDED'), startsWith('حساب الجيم موقوف'));
  });
}
