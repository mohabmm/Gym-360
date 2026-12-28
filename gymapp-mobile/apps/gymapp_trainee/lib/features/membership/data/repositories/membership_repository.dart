import 'package:gymapp_core/gymapp_core.dart';

import '../datasources/membership_remote_datasource.dart';

class MembershipRepository {
  final MembershipRemoteDataSource _remoteDataSource;

  MembershipRepository(
      {required MembershipRemoteDataSource remoteDataSource})
      : _remoteDataSource = remoteDataSource;

  Future<List<SessionPackageModel>> getActivePackages() =>
      _remoteDataSource.getActivePackages();

  /// Every package (active, used up, expired) — used to spot a finished trial.
  Future<List<SessionPackageModel>> getAllPackages() =>
      _remoteDataSource.getActivePackages(status: 'All');

  /// Every payment, the newest first.
  Future<List<PaymentModel>> getPayments() => everyPage((page) async {
        final loaded = await _remoteDataSource.getPayments(page: page);
        return (items: loaded.items, totalPages: loaded.meta.totalPages);
      });
}
