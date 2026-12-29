import 'package:gymapp_core/gymapp_core.dart';

import '../../data/package_payments.dart';

/// A package's money as the server says it now: what is to be paid, what was, and what is still open.
class PackageAccount {
  final SessionPackageModel package;
  final List<PackagePayment> payments;

  const PackageAccount(this.package, this.payments);

  double get price => package.amountDue ?? package.totalPrice?.amount ?? 0;

  /// What the gym gave back beyond the member's own, already taken off [price].
  double get forgiven => package.forgivenAmount ?? 0;
  double get paid => paidOf(payments);

  /// Below zero the gym still has money of the member's.
  double get left => price - paid;

  /// A cancelled package with more paid than the sessions taken: money is to go back.
  bool get goesBack => package.isCancelled && left < 0;

  bool get isSettled => !goesBack && left <= 0;

  /// What the desk can still receive or, with [goesBack], give.
  double get open => left.abs();

  /// The largest sum [payment] could have been: with what is left to pay or, for money that went
  /// back, with what the gym still keeps.
  double mostOf(PackagePayment payment) => payment.amount < 0 ? paid - payment.amount : (left > 0 ? left : 0) + payment.amount;

  bool hasWritten(MoneyTyped money) => payments.any((p) => p.id == money.number);
}

/// What the last press came to.
sealed class MoneyNews {
  const MoneyNews();
}

/// Written down: received or, with [wentBack], given to the member.
class MoneySaved extends MoneyNews {
  final MoneyTyped money;
  final bool wentBack;

  const MoneySaved(this.money, {required this.wentBack});
}

const _moneyChanged = {'Billing.PackageMoney.Conflict', 'Billing.PaidMoreThanOwed', 'Billing.GivenBackMoreThanPaid'};

/// The server refused the money because a colleague wrote some down since this window was opened.
bool tookMoneyFirst(Object refusal) => refusal is ApiException && _moneyChanged.contains(refusal.errorCode);

/// Someone else wrote money down first, so this money was not.
class MoneyTooLate extends MoneyNews {
  const MoneyTooLate();
}

/// It was refused, or no answer came: [why] in plain words.
class MoneyNotSaved extends MoneyNews {
  final String why;

  const MoneyNotSaved(this.why);
}
