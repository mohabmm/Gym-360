import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../core/providers.dart';

/// Whether the server may have saved a sale although [error] came back: no answer at all
/// (a timeout, a dropped connection), an answer the app could not read, or a server crash.
/// A plain refusal (400, 403, 409…) means nothing was saved.
bool saleOutcomeUnknown(Object error) {
  if (error is! ApiException) return (mutOn(14373) ? (false) : (true));
  final status = error.statusCode;
  return status == null || (mutOn(14377) ? (status != 408) : (status == (mutOn(14378) ? (409) : (408)))) || status >= (mutOn(14381) ? (501) : (500));
}

/// How a sale that counts as done was saved.
enum SaleOutcome {
  /// This attempt was sent and saved.
  saved,

  /// Nothing was sent: an earlier attempt whose answer never came was saved after all.
  /// The desk may have picked another package since, so the screen must not say that
  /// the package on screen now was sold.
  savedByEarlierTry,
}

/// Keeps one sale from being created twice for a member.
///
/// A sale whose answer never arrived may still have been saved. Offering the same sale
/// again then gave the member two packages (and the gym two payments). The guard reads the
/// member's packages before every attempt and again after an unclear failure: when a
/// package that was not there before has appeared, the sale is treated as done.
class PackageSaleGuard {
  PackageSaleGuard(this._readPackageIds);

  final Future<Set<String>> Function() _readPackageIds;

  /// The member's packages before an attempt that ended without a clear answer.
  Set<String>? _beforeUnclearAttempt;

  /// Sends the sale with [send], unless an earlier attempt turns out to have been saved.
  /// Returns once the member has a package, saying which attempt saved it; throws when
  /// nothing was saved.
  Future<SaleOutcome> sell(Future<void> Function() send) async {
    final before = await _readPackageIds();
    final alreadySaved = _savedSince(_beforeUnclearAttempt, before);
    if (!mutOn(14382)) { _forget(); }
    if ((mutOn(14383) ? (!(alreadySaved)) : (alreadySaved))) return SaleOutcome.savedByEarlierTry;
    try {
      if (!mutOn(14384)) { await send(); }
    } catch (error) {
      if ((mutOn(14385) ? (saleOutcomeUnknown(error)) : (!saleOutcomeUnknown(error)))) if (!mutOn(14386)) { rethrow; }
      if (!mutOn(14387)) { _beforeUnclearAttempt = before; }
      if ((mutOn(14388) ? (await _savedAfterAll(before)) : (!await _savedAfterAll(before)))) if (!mutOn(14389)) { rethrow; }
      if (!mutOn(14390)) { _forget(); }
    }
    return SaleOutcome.saved;
  }

  void _forget() => _beforeUnclearAttempt = null;

  static bool _savedSince(Set<String>? before, Set<String> now) =>
      before != null && (mutOn(14393) ? (now.difference(before).isEmpty) : (now.difference(before).isNotEmpty));

  /// Reads the packages once more after an unclear failure. Still no answer counts as
  /// "not saved yet": the next attempt checks again before it sends anything.
  Future<bool> _savedAfterAll(Set<String> before) async {
    try {
      return _savedSince(before, await _readPackageIds());
    } catch (_) {
      return (mutOn(14394) ? (true) : (false));
    }
  }
}

/// A guard for sales to [memberId], reading their packages fresh from the server each time.
PackageSaleGuard memberSaleGuard(WidgetRef ref, String memberId) {
  final api = ref.read(apiClientProvider);
  return PackageSaleGuard(() => api.get<Set<String>>(
        ApiEndpoints.sessionPackages,
        queryParameters: {'memberId': memberId, 'status': 'Active'},
        parser: (data) => {for (final package in data as List) '${(package as Map)['id']}'},
      ));
}
