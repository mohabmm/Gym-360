import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../core/providers.dart';

/// One line of a package's money: received, or written down wrongly and cancelled with a reason.
class PackagePayment {
  final String id;
  final double amount;
  final String method;
  final DateTime? paidAt;
  final String? recordedBy;
  final bool isCancelled;
  final String? cancelReason;

  PackagePayment.fromJson(Map<String, dynamic> j)
      : id = j['id'] as String? ?? '',
        amount = (j['amount'] as num?)?.toDouble() ?? 0,
        method = j['paymentMethod'] as String? ?? '',
        paidAt = DateTime.tryParse(j['paidAt'] as String? ?? '')?.toLocal(),
        recordedBy = j['recordedByName'] as String?,
        isCancelled = j['status'] == 'Voided',
        cancelReason = j['voidReason'] as String?;
}

/// What was paid of a package, by what is written down for it now.
double paidOf(List<PackagePayment> payments) =>
    payments.where((p) => !p.isCancelled).fold(0, (sum, p) => sum + p.amount);

final packagePaymentsProvider = FutureProvider.autoDispose.family<List<PackagePayment>, String>((ref, packageId) =>
    ref.watch(apiClientProvider).get<List<PackagePayment>>(
          ApiEndpoints.packagePayments(SessionPackageId(packageId)),
          parser: (data) =>
              [for (final row in data as List) PackagePayment.fromJson(Map<String, dynamic>.from(row as Map))],
        ));

/// Money as the desk typed it. It keeps its number while nothing in it changes, so pressing the
/// button again after a lost answer sends the same money and never counts it twice.
class MoneyTyped {
  final double amount;
  final String method;
  final String number;

  MoneyTyped(this.amount, this.method) : number = _newNumber();

  /// The same money typed again keeps its number; anything else is new money.
  static MoneyTyped keep(MoneyTyped? before, double amount, String method) =>
      before != null && before.amount == amount && before.method == method ? before : MoneyTyped(amount, method);

  Map<String, dynamic> toJson() => {'paymentId': number, 'amount': amount, 'paymentMethod': method};
}

/// Writes down [money] for a package; [paidBefore] is what the page shows as paid.
Future<void> receivePackageMoney(ApiClient api, String packageId, {required MoneyTyped money, required double paidBefore}) =>
    api.post<void>(
      ApiEndpoints.packagePayments(SessionPackageId(packageId)),
      data: {...money.toJson(), 'paidBefore': paidBefore},
      parser: (_) {},
    );

/// Cancels a payment written down wrongly, and writes [instead] in its place when some money was received.
Future<void> correctPackagePayment(ApiClient api, (String packageId, String paymentId) payment,
        {required String reason, MoneyTyped? instead}) =>
    api.post<void>(
      ApiEndpoints.packagePaymentCorrect(SessionPackageId(payment.$1), PaymentId(payment.$2)),
      data: {'reason': reason, ...?instead?.toJson()},
      parser: (_) {},
    );

/// A random (version 4) UUID.
String _newNumber() {
  final random = Random.secure();
  final bytes = List.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = [for (final b in bytes) b.toRadixString(16).padLeft(2, '0')].join();
  return [hex.substring(0, 8), hex.substring(8, 12), hex.substring(12, 16), hex.substring(16, 20), hex.substring(20)].join('-');
}
