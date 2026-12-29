import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/router.dart';

import '../../helpers/desk_app.dart';
import '../../helpers/gym_answers.dart';

/// D-21: a package sold by mistake. What is left is cancelled, what was trained stays counted, and
/// what was done stays readable on the package.
const _id = SessionPackageId('pkg-1');
final _cancel = ApiEndpoints.packageCancel(_id);
final _price = ApiEndpoints.packagePrice(_id);
final _refunds = ApiEndpoints.packageRefunds(_id);
final _payments = ApiEndpoints.packagePayments(_id);
const _profile = '/members/$kMemberId';

final _button = find.byKey(const ValueKey('wrong-sale-pkg-1'));
final _confirm = find.byKey(const ValueKey('cancel-package-confirm'));
final _amount = find.byKey(const ValueKey('give-back-amount'));
final _reason = find.byKey(const ValueKey('correction-reason'));

/// Sold 10 for 2,000, all paid; 3 were trained, worth 600.
Json _sold(GymWords w) => {
      ...packageJson(w),
      'totalSessions': 10,
      'remainingSessions': 7,
      'totalPrice': 2000,
      'paidAmount': 2000,
      'amountDue': 2000,
      'takenValue': 600,
      'moneyState': 'Paid',
    };

Json _cancelled(GymWords w) => {
      ..._sold(w),
      'status': 'Cancelled',
      'remainingSessions': 0,
      'cancelledSessions': 7,
      'cancelledAt': '2020-12-29T12:00:00Z',
      'cancelledByName': 'نهى سمير',
      'cancelReason': 'باقة غير المطلوبة',
      'givenBackAmount': 1400,
      'paidAmount': 600,
      'amountDue': 600,
    };

/// The package as the server tells it, and who is at the desk.
class _Case {
  final Json change;
  final bool cancelled;
  final String role;
  final GymWords words;

  const _Case({this.change = const {}, this.cancelled = false, this.role = 'receptionist', this.words = GymWords.arabic});
}

DeskApp _desk(WidgetTester tester, [_Case at = const _Case()]) {
  final app = DeskApp(tester, role: at.role, words: at.words);
  app.server
    ..answersGet(ApiEndpoints.sessionPackages, [{...(at.cancelled ? _cancelled(at.words) : _sold(at.words)), ...at.change}])
    ..answersGet(_payments, [{...packagePaymentJson(at.words), 'amount': 2000}])
    ..accepts(_cancel)
    ..accepts(_price)
    ..accepts(_refunds);
  return app;
}

extension on DeskApp {
  Future<void> openCancel([String page = _profile]) async {
    await open(page);
    await tap(_button);
    await tap(find.byKey(const ValueKey('wrong-package')));
  }
}

void main() {
  useDeskPhone();
  group('cancelling the rest', _cancelTests);
  group('afterwards', _afterTests);
  group('only the price', _priceTests);
  group('who may do it', _whoTests);
}

void _cancelTests() {
  testWidgets('says what will happen with its numbers, and sends what was agreed once', (tester) async {
    final app = _desk(tester);
    await app.openCancel();
    expect(find.text('هيتلغي 7 حصص، والـ3 اللي اتاخدوا يفضلوا محسوبين.'), findsOneWidget);
    expect(find.text('اتدفع 2,000 ج.م، وثمن الحصص اللي اتاخدت 600 ج.م.'), findsOneWidget);
    expect(tester.widget<TextFormField>(_amount).controller!.text, '1400');
    expect(find.text('الحساب خالص'), findsOneWidget);

    await app.tap(_confirm);
    expect(find.text('اكتب السبب'), findsOneWidget);
    expect(app.sent('POST', _cancel), isEmpty);

    await app.tapText('باقة غير المطلوبة');
    await app.tap(_confirm);
    final sent = app.sent('POST', _cancel).single!;
    expect((sent['reason'], sent['givenBack'], sent['paymentMethod'], sent['sessionsLeft']), ('باقة غير المطلوبة', 1400, 'Cash', 7));
    expect(sent['paymentId'], isNotNull);
    expect(find.text('الباقي من الباقة اتلغى'), findsOneWidget);
    await app.close();
  });
  _givenBackTests();
  _smallPhoneTests();

  testWidgets('one nobody trained on is cancelled whole; a free trial is asked nothing about money', (tester) async {
    final app = _desk(tester, _Case(change: {
      'isTrial': true, 'totalPrice': 0, 'paidAmount': 0, 'amountDue': 0, 'takenValue': 0, 'moneyState': 'Free',
      'totalSessions': 2, 'remainingSessions': 2,
    }));
    await app.open(_profile);
    await app.tap(_button);

    expect(find.text('هيتلغي حصتين، يعني الباقة كلها. مفيش ولا حصة اتاخدت منها.'), findsOneWidget);
    expect(_amount, findsNothing);
    await app.close();
  });

  testWidgets('starts from the list of running packages too, in English', (tester) async {
    final app = _desk(tester, _Case(words: GymWords.english));
    await app.openCancel(RoutePaths.activePackages);
    expect(find.text('7 sessions will be cancelled. The 3 already taken stay counted.'), findsOneWidget);
    await app.close();
  });
}

/// Nothing may look dead because what stopped it is written below the edge of the window.
void _smallPhoneTests() {
  for (final (size, letters) in [(const Size(320, 568), 1.0), (const Size(390, 844), 1.6)]) {
    testWidgets('without a reason the box and its line come into view, ${size.width} wide, letters x$letters', (tester) async {
      final app = _desk(tester);
      await app.openCancel();
      tester.view.physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = letters;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();

      await tester.tap(_confirm);
      await tester.pumpAndSettle();
      expect(find.text('اكتب السبب').hitTestable(), findsOneWidget);
      expect(_reason.hitTestable(), findsOneWidget);
      await app.close();
    });
  }
}

void _givenBackTests() {
  testWidgets('another amount says how the account stands; more than was paid is a typing mistake', (tester) async {
    final app = _desk(tester);
    await app.openCancel();
    await tester.enterText(_amount, '١٠٠٠');
    await tester.pump();
    expect(find.text('فاضل للعضو 400 ج.م'), findsOneWidget);
    await tester.enterText(_amount, '1500');
    await tester.pump();
    expect(find.text('فاضل للجيم 100 ج.م'), findsOneWidget);

    await tester.enterText(_amount, '2001');
    await tester.enterText(_reason, 'غلط');
    await app.tap(_confirm);
    expect(find.text('اتدفع 2,000 ج.م بس'), findsOneWidget);
    expect(app.sent('POST', _cancel), isEmpty);
    await app.close();
  });

  testWidgets("more than the member's own is the gym's gift: he owes nothing for it", (tester) async {
    final app = _desk(tester, const _Case(change: {'forgivenAmount': 0}));
    await app.openCancel();
    await tester.enterText(_amount, '1500');
    await tester.pump();
    expect(find.text('الجيم اتنازل عن 100 ج.م من ثمن الحصص اللي اتاخدت. الحساب خالص'), findsOneWidget);
    await app.close();
  });

  testWidgets('and the package and its money go on saying it', (tester) async {
    final app = _desk(tester, const _Case(cancelled: true, change: {
      'givenBackAmount': 1500, 'paidAmount': 500, 'amountDue': 500, 'forgivenAmount': 100, 'moneyState': 'Paid',
    }));
    await app.open(_profile);
    expect(find.text('الجيم اتنازل عن 100 ج.م من ثمن الحصص اللي اتاخدت'), findsOneWidget);
    expect(find.textContaining('فاضل للجيم'), findsNothing);
    await app.close();
  });

  testWidgets('nothing given back sends no money', (tester) async {
    final app = _desk(tester);
    await app.openCancel();
    await tester.enterText(_amount, '0');
    await tester.enterText(_reason, 'غلط');
    await app.tap(_confirm);
    expect(app.sent('POST', _cancel).single, {'reason': 'غلط', 'sessionsLeft': 7});
    await app.close();
  });

  testWidgets('pressed again after a lost answer is the same money', (tester) async {
    final app = _desk(tester);
    app.server.api.adapter.instead(_cancel).postWith((_) => app.server.api.adapter.error(503, code: 'x', message: 'x'));
    await app.openCancel();
    await tester.enterText(_reason, 'غلط');
    await app.tap(_confirm);
    expect(find.byKey(const ValueKey('cancel-error')), findsOneWidget);
    await app.tap(_confirm);

    final [first, second] = app.sent('POST', _cancel);
    expect(first!['paymentId'], second!['paymentId']);
    await app.close();
  });
}

void _afterTests() {
  testWidgets('the package says what was cancelled, what went back, who did it and why', (tester) async {
    final app = _desk(tester, _Case(cancelled: true));
    await app.open(_profile);
    for (final line in [
      'اتلغى الباقي · 7 حصص · 29 ديسمبر 2020',
      'اترجّع 1,400 ج.م · \u2068نهى سمير\u2069',
      'اللي اتاخد ومحسوب: 3 حصص',
      'السبب: باقة غير المطلوبة',
      'الحساب خالص',
    ]) {
      expect(find.text(line), findsOneWidget, reason: line);
    }
    expect(find.textContaining('خلصت'), findsNothing);
    expect(_button, findsNothing);
    await app.close();
  });

  testWidgets('the packages page keeps the cancelled ones under their own button', (tester) async {
    final app = _desk(tester, _Case(cancelled: true));
    await app.open(RoutePaths.activePackages);
    await app.tap(find.byKey(const ValueKey('packages-cancelled')));

    expect(app.server.api.adapter.recorded.where((r) => r.q('status') == 'Cancelled'), isNotEmpty);
    expect(find.byKey(const ValueKey('cancelled-pkg-1')), findsOneWidget);
    await app.close();
  });

  testWidgets('money still with the gym is given back from the payments', (tester) async {
    final app = _desk(tester, _Case(cancelled: true, change: {'givenBackAmount': 1000, 'paidAmount': 1000}));
    app.server.api.adapter.instead(_payments).get([
      {...packagePaymentJson(app.words), 'amount': 2000},
      {...packagePaymentJson(app.words), 'id': 'back', 'amount': -1000, 'isGivenBack': true},
    ]);
    await app.open(_profile);
    expect(find.text('فاضل للعضو 400 ج.م'), findsOneWidget);
    await app.tap(find.byKey(const ValueKey('package-money-pkg-1')));
    expect(find.text('رجع للعضو 1,000 ج.م'), findsOneWidget);

    await app.tap(find.byKey(const ValueKey('receive-money')));
    final sent = app.sent('POST', _refunds).single!;
    expect((sent['amount'], sent['paymentMethod']), (400, 'Cash'));

    await app.tap(find.byKey(const ValueKey('correct-back')));
    expect(find.text('تصليح مبلغ رجع للعضو: 1,000 ج.م'), findsOneWidget);
    await app.close();
  });
}

void _priceTests() {
  testWidgets('is put right without cancelling, never below what was paid', (tester) async {
    final app = _desk(tester);
    await app.open(_profile);
    await app.tap(_button);
    await app.tap(find.byKey(const ValueKey('wrong-price')));
    await tester.enterText(find.byKey(const ValueKey('right-price')), '1800');
    await tester.enterText(_reason, 'اتكتب غلط');
    await app.tap(find.byKey(const ValueKey('save-price')));
    expect(find.textContaining('صلّحها الأول من المدفوعات'), findsOneWidget);
    expect(app.sent('POST', _price), isEmpty);

    await tester.enterText(find.byKey(const ValueKey('right-price')), '2200');
    await app.tap(find.byKey(const ValueKey('save-price')));
    expect(app.sent('POST', _price).single, {'totalPrice': 2200, 'reason': 'اتكتب غلط'});
    await app.close();
  });

  testWidgets('stays written on the package with the first price', (tester) async {
    final app = _desk(tester, _Case(change: {
      'priceBefore': 2400, 'priceCorrectedByName': 'نهى سمير', 'priceCorrectionReason': 'اتكتب غلط', 'priceCorrectedAt': '2020-12-29T12:00:00Z',
    }));
    await app.open(_profile);
    expect(find.text('السعر اتصلّح: كان 2,400 ج.م وبقى 2,000 ج.م · \u2068نهى سمير\u2069 · 29 ديسمبر 2020 · السبب: اتكتب غلط'), findsOneWidget);
    await app.close();
  });

  testWidgets('is corrected from the payments too', (tester) async {
    final app = _desk(tester);
    await app.open(_profile);
    await app.tap(find.byKey(const ValueKey('package-money-pkg-1')));
    await app.tap(find.byKey(const ValueKey('price-is-wrong')));
    expect(find.text('تصليح سعر الباقة'), findsOneWidget);
    await app.close();
  });
}

void _whoTests() {
  testWidgets('the reception, unless the gym keeps it for the manager', (tester) async {
    for (final (role, sees) in [('receptionist', false), ('manager', true)]) {
      final app = _desk(tester, _Case(role: role))..features = ({...everyDeskFeature}..remove(FeatureFlagKeys.ptDeskCorrections));
      app.server.answersGet(ApiEndpoints.featureFlagsMe, {
        'preset': 'business',
        'flags': {for (final f in everyDeskFeature) f: f != FeatureFlagKeys.ptDeskCorrections},
      });
      await app.open(_profile);
      expect(_button, sees ? findsOneWidget : findsNothing, reason: role);
      await app.close();
    }
  });

  testWidgets('nobody on a server that cannot do it yet', (tester) async {
    final app = _desk(tester, _Case(change: {'amountDue': null}));
    await app.open(_profile);
    expect(_button, findsNothing);
    await app.close();
  });
}
