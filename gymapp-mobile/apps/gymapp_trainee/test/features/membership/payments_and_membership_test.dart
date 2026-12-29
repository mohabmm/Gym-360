import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/providers.dart';
import 'package:gymapp_trainee/features/membership/presentation/providers/membership_providers.dart';
import 'package:gymapp_trainee/features/membership/presentation/screens/membership_screen.dart';

import '../../phone/member_fixtures.dart';
import '../../phone/phone_harness.dart';
import '../home/journey_fixtures.dart';

/// A gym that also runs memberships and takes payments in the app (PT gyms keep both off).
final _fullGym = FakeFlags(FeatureFlags(
  values: {
    for (final k in FeatureFlagKeys.ptModuleDefaults) k: true,
    FeatureFlagKeys.gymMemberships: true,
    FeatureFlagKeys.gymFinance: true,
  },
  preset: 'full',
  origin: FeatureFlagsOrigin.server,
));

class _Member extends AuthNotifier {
  final GymMembershipModel membership;
  _Member(this.membership);

  @override
  Future<AuthState> build() async => AuthState(
        status: AuthStatus.authenticated,
        user: longNamedMember.copyWith(gymMemberships: [membership]),
        currentGymId: 'g1',
      );
}

const _membership = GymMembershipModel(gymId: 'g1', gymName: 'First Gym', memberNumber: '100245', isActive: true);

/// As `GET billing/me/payments` answers: the amount is a money object, the way is `paymentMethod`.
final _paid = PaymentModel.fromJson(const {
  'id': 'pay1',
  'receiptNumber': 'R-1',
  'amount': {'amount': 1800, 'currency': 'EGP'},
  'paymentMethod': 'Cash',
  'purpose': 'SessionPackage',
  'status': 'Completed',
  'paidAt': '2026-11-03T12:00:00',
});

Future<void> _show(
  WidgetTester tester, {
  FakeFlags? flags,
  GymMembershipModel membership = _membership,
  Future<List<PaymentModel>> Function()? payments,
}) =>
    PhoneScene(const MembershipScreen(), textScale: 1, overrides: [
      ...ptMember(runningPackage),
      featureFlagServiceProvider.overrideWithValue(flags ?? _fullGym),
      authProvider.overrideWith(() => _Member(membership)),
      paymentHistoryProvider.overrideWith((ref) => (payments ?? () async => [_paid])()),
    ]).show(tester, Phone.iphone);

Color? _amountColor(WidgetTester tester, String amount) => tester.widget<Text>(find.text(amount)).style?.color;

void main() {
  group('payments', _paymentTests);
  group('membership card', _membershipTests);
}

void _paymentTests() {
  testWidgets('each says what it was for, when, how, and how much', (tester) async {
    await _show(tester);

    expectTexts(['باقة حصص', '03/11/2026 • نقداً', '1,800 ج.م']);
    expect(_amountColor(tester, '1,800 ج.م'), Colors.green);
  });

  testWidgets('one the desk cancelled does not read as paid', (tester) async {
    await _show(tester, payments: () async => [_paid.copyWith(status: 'Voided')]);

    expect(_amountColor(tester, '1,800 ج.م'), Colors.red);
    expectTexts(['03/11/2026 • نقداً • ملغية']);
  });

  for (final method in ['', 'None']) {
    testWidgets('with no way of paying recorded («$method») shows the date alone', (tester) async {
      await _show(tester, payments: () async => [_paid.copyWith(paymentMethod: method)]);

      expectTexts(['03/11/2026']);
    });
  }

  testWidgets('none yet is said in words', (tester) async {
    await _show(tester, payments: () async => const []);

    expectTexts(['لا توجد مدفوعات']);
  });

  testWidgets('that could not be loaded are not left as an empty list', (tester) async {
    await _show(tester, payments: () async => throw const ApiException(message: 'down', statusCode: 500));

    expect(find.text('لا توجد مدفوعات'), findsNothing);
    expectTexts(['ماقدرناش نحمّل المدفوعات']);
  });

  testWidgets('and the membership card are not there in a PT gym, only the packages', (tester) async {
    await _show(tester, flags: FakeFlags());

    expectTexts(['باقاتي', 'باقات الحصص']);
    expect(find.text('سجل المدفوعات'), findsNothing);
    expect(find.text('First Gym'), findsNothing);
  });
}

void _membershipTests() {
  // The server sends isActive; the written status is only there for some gyms.
  for (final (membership, says) in [
    (_membership, 'نشط'),
    (_membership.copyWith(isActive: false), 'غير نشط'),
    (_membership.copyWith(isActive: null, status: 'Active'), 'نشط'),
  ]) {
    testWidgets('isActive ${membership.isActive}, status ${membership.status} reads «$says»', (tester) async {
      await _show(tester, membership: membership);

      expectTexts(['First Gym', says, 'رقم العضوية: 100245']);
    });
  }

  testWidgets('shows the day it ends', (tester) async {
    await _show(tester, membership: _membership.copyWith(endDate: DateTime(2027, 1, 31)));

    expectTexts(['تنتهي في: 31/01/2027']);
  });
}
