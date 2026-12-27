import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';
import '../../../sessions/presentation/pt/record_session/recorded_balances.dart';
import '../../data/client_sessions.dart';
import '../../data/coach_package.dart';
import '../../data/intake_form.dart';

/// Client summary for roster listing.
class ClientSummary {
  final UserModel user;

  const ClientSummary({required this.user});
}

/// Everything the client's page shows.
class ClientDetailData {
  final UserModel user;
  final List<SessionModel> sessions;
  final List<WorkoutAssignmentModel> workoutAssignments;
  final List<ProgressPhotoModel> progressPhotos;

  /// What this coach is running with the client: their own package with sessions left (several
  /// added up), never another coach's. Null when the coach has none running.
  final SessionPackageModel? activePackage;

  /// How many running packages [activePackage] adds up.
  final int runningPackages;
  final List<ClientNote> notes;

  /// Null when none has been filled in, or the gym does not keep them.
  final IntakeForm? intake;

  /// What could not be loaded: an empty list, or no package, then means nothing.
  final bool sessionsFailed;
  final bool workoutsFailed;
  final bool packageFailed;
  final bool notesFailed;
  final bool intakeFailed;

  const ClientDetailData({
    required this.user,
    this.sessions = const [],
    this.workoutAssignments = const [],
    this.progressPhotos = const [],
    this.activePackage,
    this.runningPackages = 1,
    this.notes = const [],
    this.intake,
    this.sessionsFailed = false,
    this.workoutsFailed = false,
    this.packageFailed = false,
    this.notesFailed = false,
    this.intakeFailed = false,
  });
}

class ClientNote {
  final String id;
  final String content;
  final DateTime createdAt;

  const ClientNote({
    required this.id,
    required this.content,
    required this.createdAt,
  });

  factory ClientNote.fromJson(Map<String, dynamic> json) => ClientNote(
        id: json['id'] as String,
        content: json['content'] as String,
        // Defensive: a null/malformed timestamp on one note must not crash the
        // whole notes list. Fall back to now rather than throwing.
        createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
            DateTime.now(),
      );
}

/// Map of memberId -> display name, derived from the trainer's roster.
/// Used by Home/Schedule session cards to label sessions with the actual
/// client name instead of a generic "Client" placeholder.
final clientNameByIdProvider = Provider.autoDispose<Map<String, String>>((ref) {
  // The last names stay while the roster reloads, and when a reload fails.
  final clients = ref.watch(clientRosterProvider).valueOrNull ?? const <ClientSummary>[];
  return {
    for (final c in clients) c.user.id: '${c.user.firstName} ${c.user.lastName}'.trim(),
  };
});

/// Roster of clients booked against the signed-in trainer.
/// BE filters /gyms/{id}/members?trainerId=<me> to members on Active session
/// packages owned by this trainer. Without the trainerId param the endpoint
/// returns the entire gym roster (used by owner/staff), which is wrong for
/// the trainer client list — passing trainerId is required here.
final clientRosterProvider =
    FutureProvider.autoDispose<List<ClientSummary>>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  final gymId = ref.watch(activeGymIdProvider);
  final trainerId = ref.watch(authProvider).user?.id;
  if (gymId == null || trainerId == null) return <ClientSummary>[];

  final members = await apiClient.get<List<UserModel>>(
    ApiEndpoints.gymMembers(GymId(gymId)),
    queryParameters: {'page': 1, 'pageSize': 100, 'trainerId': trainerId},
    parser: (data) {
      // BE wraps list responses as PagedResponse { items: [...] }.
      final List<dynamic> list;
      if (data is List) {
        list = data;
      } else if (data is Map<String, dynamic> && data['items'] is List) {
        list = data['items'] as List<dynamic>;
      } else {
        return <UserModel>[];
      }
      // BE MemberDto carries `memberId` (the user id) plus enriched
      // identity fields. UserModel expects `id`, so alias before parsing.
      return list.map((e) {
        final json = Map<String, dynamic>.from(e as Map);
        json['id'] ??= json['memberId'];
        json['phone'] ??= json['phoneNumber'];
        return UserModel.fromJson(json);
      }).toList();
    },
  );

  return members.map((user) {
    return ClientSummary(
      user: user,
    );
  }).toList();
});

/// Detailed client data by ID.
final clientDetailProvider =
    FutureProvider.autoDispose.family<ClientDetailData, String>(
  (ref, clientId) async {
    // Skip modules that are off for this gym (no 403 round-trips, no hidden data).
    final flags = ref.read(featureFlagsProvider);
    final apiClient = ref.watch(apiClientProvider);
    final gymId = ref.watch(activeGymIdProvider);
    if (gymId == null) {
      throw ApiException(
        message: 'No active gym selected.',
        errorCode: 'NO_ACTIVE_GYM',
      );
    }

    // Fetch user (gym-scoped). BE MemberDto carries `memberId` (user id) plus
    // enriched identity fields — alias to `id` before parsing UserModel.
    final user = await apiClient.get<UserModel>(
      ApiEndpoints.gymMemberById(GymId(gymId), MemberId(clientId)),
      parser: (data) {
        final json = Map<String, dynamic>.from(data as Map);
        json['id'] ??= json['memberId'];
        json['phone'] ??= json['phoneNumber'];
        return UserModel.fromJson(json);
      },
    );

    // Every session with this client, not only the server's default month.
    List<SessionModel> sessions = <SessionModel>[];
    var sessionsFailed = false;
    try {
      sessions = await ClientSessionsLoader(apiClient, gymId: gymId).load(clientId, today: ref.read(clockProvider)());
    } catch (_) {
      sessionsFailed = true;
    }

    // Fetch workout assignments for this client.
    List<WorkoutAssignmentModel> workouts = <WorkoutAssignmentModel>[];
    var workoutsFailed = false;
    if (flags.isEnabled(FeatureFlagKeys.trainingWorkouts)) {
      try {
        workouts = await apiClient.get<List<WorkoutAssignmentModel>>(
          ApiEndpoints.workoutAssignments,
          queryParameters: {'clientId': clientId, 'page': 1, 'pageSize': 50},
          parser: (data) {
            final List<dynamic> list;
            if (data is List) {
              list = data;
            } else if (data is Map<String, dynamic> && data['items'] is List) {
              list = data['items'] as List<dynamic>;
            } else {
              return <WorkoutAssignmentModel>[];
            }
            return list
                .map((e) =>
                    WorkoutAssignmentModel.fromJson(e as Map<String, dynamic>))
                .toList();
          },
        );
      } catch (_) {
        workoutsFailed = true;
      }
    }

    // The client's active packages; which of them is this coach's is worked out below.
    List<SessionPackageModel> packages = <SessionPackageModel>[];
    var packageFailed = false;
    try {
      packages = await apiClient.get<List<SessionPackageModel>>(
        ApiEndpoints.sessionPackages,
        queryParameters: {
          'gymId': gymId,
          'memberId': clientId,
          'status': 'active',
        },
        parser: (data) {
          if (data is List) {
            return data
                .map((e) =>
                    SessionPackageModel.fromJson(e as Map<String, dynamic>))
                .toList();
          }
          return <SessionPackageModel>[];
        },
      );
    } catch (_) {
      packageFailed = true;
    }
    final running = _runningWithCoach(ref, packages);

    // Fetch member notes
    List<ClientNote> notes = <ClientNote>[];
    var notesFailed = false;
    if (flags.isEnabled(FeatureFlagKeys.gymMemberRecords)) {
      try {
        notes = await apiClient.get<List<ClientNote>>(
          ApiEndpoints.gymMemberNotes(GymId(gymId), MemberId(clientId)),
          parser: (data) {
            if (data is List) {
              return data
                  .map((e) => ClientNote.fromJson(e as Map<String, dynamic>))
                  .toList();
            }
            return <ClientNote>[];
          },
        );
      } catch (_) {
        notesFailed = true;
      }
    }

    IntakeForm? intake;
    var intakeFailed = false;
    if (flags.isEnabled(FeatureFlagKeys.gymMemberRecords)) {
      try {
        intake = await IntakeForm.load(apiClient, gymId: gymId, clientId: clientId);
      } catch (_) {
        intakeFailed = true;
      }
    }

    return ClientDetailData(
      user: user,
      sessions: sessions,
      workoutAssignments: workouts,
      activePackage: running?.package,
      runningPackages: running?.count ?? 1,
      notes: notes,
      intake: intake,
      sessionsFailed: sessionsFailed,
      workoutsFailed: workoutsFailed,
      packageFailed: packageFailed,
      notesFailed: notesFailed,
      intakeFailed: intakeFailed,
    );
  },
);

/// pt.progress_measurements: the client's progress since day one + goal (own clients only;
/// the API answers 403 otherwise).
final clientJourneyProvider = FutureProvider.autoDispose.family<ProgressJourney, String>((ref, clientId) async {
  final gymId = ref.watch(activeGymIdProvider);
  if (gymId == null) {
    throw ApiException(message: 'No active gym selected.', errorCode: 'NO_ACTIVE_GYM');
  }
  final model = await ref.watch(apiClientProvider).get<ProgressJourneyModel>(
        ApiEndpoints.clientProgressJourney(ClientId(clientId)),
        queryParameters: {'gymId': gymId},
        parser: (data) => ProgressJourneyModel.fromJson(Map<String, dynamic>.from(data as Map)),
      );
  return ProgressJourney.from(model);
});

/// Sets the client's goal (coach) and refreshes their progress.
Future<void> setClientGoal(WidgetRef ref, String clientId, GoalSelection selection) async {
  final gymId = ref.read(activeGymIdProvider);
  if (gymId == null) return;
  await ref.read(apiClientProvider).put<Object?>(
        ApiEndpoints.clientProgressGoal(ClientId(clientId)),
        queryParameters: {'gymId': gymId},
        data: selection.toJson(),
        parser: (data) => data,
      );
  ref.invalidate(clientJourneyProvider(clientId));
}

/// The coach may record this client's measurements: first check-in only (and that day); later
/// ones come from the member. True while the journey loads — the server enforces the rule.
final coachMayMeasureProvider = Provider.autoDispose.family<bool, String>((ref, clientId) =>
    ref.watch(clientJourneyProvider(clientId)).valueOrNull?.coachMayMeasure(DateTime.now()) ?? true);

/// What the signed-in coach is running with the client, with a session recorded a moment ago
/// already counted (the server takes it off the package a few seconds after it saves the session).
CoachPackage? _runningWithCoach(Ref ref, List<SessionPackageModel> packages) {
  final counted = withRecordedSessions(packages, ref.watch(recordedBalancesProvider), ref.read(clockProvider)());
  return runningWithCoach(counted, ref.watch(authProvider).user?.id);
}
