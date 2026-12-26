import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/features/billing/data/package_sale_guard.dart';

const _timeout = ApiException(message: 'too slow', statusCode: 408, errorCode: 'TIMEOUT');
const _offline = ApiException(message: 'no network', errorCode: 'NETWORK_ERROR');
const _refused = ApiException(message: 'This member already has a coach.', statusCode: 409, errorCode: 'Billing.Package.ActiveWithAnotherTrainer');

/// A member's packages on the server, and a desk that sells to them through the guard.
class _Desk {
  final Set<String> onServer = {'old-package'};
  int reads = 0;
  int sent = 0;

  /// Set to make the next reads fail, as when the connection is still down.
  bool offline = false;

  late final guard = PackageSaleGuard(() async {
    reads++;
    if (offline) throw _offline;
    return {...onServer};
  });

  /// Which attempt saved the last sale that counted as done.
  SaleOutcome? outcome;

  /// One attempt: the server saves the sale when [saved], then [answer] comes back
  /// (null = a normal answer). Returns the error the desk sees, or null when the sale counts as done.
  Future<Object?> sell({bool saved = true, Object? answer}) async {
    try {
      outcome = await guard.sell(() async {
        sent++;
        if (saved) onServer.add('package-$sent');
        if (answer != null) throw answer;
      });
      return null;
    } catch (error) {
      return error;
    }
  }
}

void main() {
  test('only an answer that says "refused" proves the sale was not saved', () {
    final unclear = [_timeout, _offline, const ApiException(message: 'crash', statusCode: 500), const ApiException(message: 'unreadable', errorCode: 'PARSE_ERROR'), StateError('anything else')];
    final refused = [_refused, const ApiException(message: 'bad', statusCode: 400), const ApiException(message: 'no', statusCode: 403)];

    expect(unclear.map(saleOutcomeUnknown), everyElement(isTrue));
    expect(refused.map(saleOutcomeUnknown), everyElement(isFalse));
  });

  test('a normal sale is sent once', () async {
    final desk = _Desk();

    expect(await desk.sell(), isNull);
    expect(desk.sent, 1);
  });

  test('a sale that was saved although its answer never came counts as done', () async {
    final desk = _Desk();

    expect(await desk.sell(answer: _timeout), isNull);
    expect(desk.sent, 1);
    expect(desk.outcome, SaleOutcome.saved, reason: 'it is this try that was saved');
  });

  test('a sale that timed out and was not saved fails, and trying again sends it again', () async {
    final desk = _Desk();

    expect(await desk.sell(saved: false, answer: _timeout), _timeout);
    expect(await desk.sell(), isNull);
    expect(desk.sent, 2);
    expect(desk.outcome, SaleOutcome.saved);
  });

  test('when the check after a timeout fails too, the next try checks before it sends anything', () async {
    final desk = _Desk();
    final firstTry = desk.guard.sell(() async {
      desk.sent++;
      desk.onServer.add('saved-late');
      desk.offline = true;
      throw _timeout;
    });
    await expectLater(firstTry, throwsA(_timeout));

    desk.offline = false;
    expect(await desk.sell(), isNull);
    expect(desk.sent, 1, reason: 'the first try was saved: nothing is sent a second time');
    // The desk may have picked another package for this try: the screen must not say that one was sold.
    expect(desk.outcome, SaleOutcome.savedByEarlierTry);
  });

  test('a refusal is shown as it is, without asking the server again', () async {
    final desk = _Desk();

    expect(await desk.sell(saved: false, answer: _refused), _refused);
    expect(desk.reads, 1);
  });

  test('no sale is sent while the member\'s packages cannot be read', () async {
    final desk = _Desk()..offline = true;

    expect(await desk.sell(), _offline);
    expect(desk.sent, 0);
  });
}
