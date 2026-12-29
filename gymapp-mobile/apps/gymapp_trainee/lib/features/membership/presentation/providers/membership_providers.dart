import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/last_data.dart';
import '../../../../core/providers.dart';
import '../../data/datasources/membership_remote_datasource.dart';
import '../../data/repositories/membership_repository.dart';

final membershipRemoteDataSourceProvider =
    Provider<MembershipRemoteDataSource>((ref) {
  return MembershipRemoteDataSource(apiClient: ref.watch(apiClientProvider));
});

final membershipRepositoryProvider = Provider<MembershipRepository>((ref) {
  return MembershipRepository(
    remoteDataSource: ref.watch(membershipRemoteDataSourceProvider),
  );
});

/// The gym the member is signed in to; null until sign-in has finished.
final memberGymIdProvider =
    Provider<String?>((ref) => ref.watch(authProvider.select((auth) => auth.valueOrNull?.currentGymId)));

/// Packages belong to the member's gym, so they are asked for once the gym is known, and
/// again when it changes. The app shell reads them while it starts: asked before the gym
/// was known, the request went out without one, was refused, and that refusal stayed on the
/// home and packages screens for the whole visit.
MembershipRepository _repositoryForGym(Ref ref) {
  if (ref.watch(memberGymIdProvider) == null) {
    throw const ApiException(message: 'Your gym is not known yet', errorCode: 'NO_GYM');
  }
  return ref.watch(membershipRepositoryProvider);
}

final activePackagesProvider =
    FutureProvider.autoDispose<List<SessionPackageModel>>((ref) async {
  ref.keepForMember();
  return _repositoryForGym(ref).getActivePackages();
});

/// All of the trainee's packages, any status (finished-trial detection, pt.package_interest).
final allPackagesProvider =
    FutureProvider.autoDispose<List<SessionPackageModel>>((ref) async {
  ref.keepForMember();
  return _repositoryForGym(ref).getAllPackages();
});

/// The coaches the member has trained with, by id: what one of them wrote stays in their name after
/// the member moves on to another.
final coachNamesProvider = Provider.autoDispose<Map<String, String>>((ref) {
  final memberships = ref.watch(authProvider).valueOrNull?.user?.gymMemberships ?? const <GymMembershipModel>[];
  final packages = ref.watch(allPackagesProvider).valueOrNull ?? const <SessionPackageModel>[];
  final coaches = [
    for (final m in memberships) (m.assignedTrainerId ?? '', m.assignedTrainerName?.trim() ?? ''),
    for (final p in packages) (p.trainerId, p.trainerName?.trim() ?? ''),
  ];
  return {
    for (final (id, name) in coaches)
      if (id.isNotEmpty && name.isNotEmpty) id: name,
  };
});

final paymentHistoryProvider =
    FutureProvider.autoDispose<List<PaymentModel>>((ref) async {
  ref.keepForMember();
  final repo = ref.watch(membershipRepositoryProvider);
  return repo.getPayments();
});
