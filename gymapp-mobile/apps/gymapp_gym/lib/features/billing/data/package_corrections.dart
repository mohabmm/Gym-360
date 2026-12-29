import 'package:gymapp_core/gymapp_core.dart';

import 'package_payments.dart';

/// Why the rest of a package is cancelled, what is handed back of its money (null for nothing), and
/// how many sessions the question on the page said would be cancelled.
typedef PackageCancel = ({String reason, MoneyTyped? givenBack, int sessionsLeft});

/// Cancels what is left of a package sold by mistake. The same [PackageCancel] sent again is one cancel.
Future<void> cancelPackage(ApiClient api, String packageId, PackageCancel cancel) => api.post<void>(
      ApiEndpoints.packageCancel(SessionPackageId(packageId)),
      data: {
        'reason': cancel.reason,
        'sessionsLeft': cancel.sessionsLeft,
        if (cancel.givenBack case final money?) ...{
          'paymentId': money.number,
          'givenBack': money.amount,
          'paymentMethod': money.method,
        },
      },
      parser: (_) {},
    );

/// Hands back money the gym still keeps of a cancelled package.
Future<void> givePackageMoneyBack(ApiClient api, String packageId, MoneyTyped money) => api.post<void>(
      ApiEndpoints.packageRefunds(SessionPackageId(packageId)),
      data: money.toJson(),
      parser: (_) {},
    );

/// Puts right the price of a package that goes on.
Future<void> correctPackagePrice(ApiClient api, String packageId, {required double price, required String reason}) =>
    api.post<void>(
      ApiEndpoints.packagePrice(SessionPackageId(packageId)),
      data: {'totalPrice': price, 'reason': reason},
      parser: (_) {},
    );
