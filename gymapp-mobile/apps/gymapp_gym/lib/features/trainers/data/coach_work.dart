import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../core/providers.dart';

/// One of a coach's clients, with what is left to train.
class CoachClient {
  final String memberId;
  final String name;
  final String? phone;
  final String? photoUrl;
  final int sessionsLeft;

  const CoachClient({required this.memberId, required this.name, required this.sessionsLeft, this.phone, this.photoUrl});

  factory CoachClient.fromJson(Map<String, dynamic> json) => CoachClient(
        memberId: json['memberId'] as String,
        name: '${json['firstName'] ?? ''} ${json['lastName'] ?? ''}'.trim(),
        phone: json['phoneNumber'] as String?,
        photoUrl: json['profilePhotoUrl'] as String?,
        sessionsLeft: (json['sessionsLeft'] as num?)?.toInt() ?? 0,
      );
}

/// What a coach has on hand at the gym.
class CoachWork {
  final int sessionsThisMonth;
  final int sessionsLeft;
  final List<CoachClient> clients;

  const CoachWork({required this.sessionsThisMonth, required this.sessionsLeft, required this.clients});

  factory CoachWork.fromJson(Map<String, dynamic> json) => CoachWork(
        sessionsThisMonth: (json['sessionsThisMonth'] as num?)?.toInt() ?? 0,
        sessionsLeft: (json['sessionsLeft'] as num?)?.toInt() ?? 0,
        clients: [for (final c in (json['clients'] as List?) ?? const []) CoachClient.fromJson(c as Map<String, dynamic>)],
      );
}

final coachWorkProvider = FutureProvider.autoDispose.family<CoachWork, String>((ref, coachId) {
  final gymId = GymId(ref.watch(currentGymIdProvider));
  return ref.watch(apiClientProvider).get<CoachWork>(
        ApiEndpoints.gymTrainerWork(gymId, TrainerId(coachId)),
        parser: (data) => CoachWork.fromJson(data as Map<String, dynamic>),
      );
});

/// Who goes on with the clients of a coach who leaves.
class ClientsGoTo {
  /// One coach for everybody without one of their own.
  final String? everybody;

  /// Member id to coach id.
  final Map<String, String> own;

  /// The gym has nobody else yet: the clients wait.
  final bool mayWait;

  const ClientsGoTo({this.everybody, this.own = const {}, this.mayWait = false});

  bool covers(List<CoachClient> clients) => mayWait || everybody != null || clients.every((c) => own.containsKey(c.memberId));

  Map<String, dynamic> toJson() => {
        if (everybody != null) 'toTrainerId': everybody,
        'clients': [for (final MapEntry(:key, :value) in own.entries) {'memberId': key, 'trainerId': value}],
        'withoutCoach': mayWait,
      };
}

/// The two ways somebody stops working at the gym. Sent again after a lost answer, both say the same.
extension LettingGo on ProviderContainer {
  Future<void> coachLeaves(String coachId, ClientsGoTo clients) => read(apiClientProvider).post<void>(
        ApiEndpoints.gymTrainerLeaves(GymId(read(currentGymIdProvider)), TrainerId(coachId)),
        data: clients.toJson(),
        parser: (_) {},
      );

  Future<void> staffLeaves(String userId) => read(apiClientProvider).post<void>(
        ApiEndpoints.gymStaffLeaves(GymId(read(currentGymIdProvider)), UserId(userId)),
        data: const {},
        parser: (_) {},
      );
}
