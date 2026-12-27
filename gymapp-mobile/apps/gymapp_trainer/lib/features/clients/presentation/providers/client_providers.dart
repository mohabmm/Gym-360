import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';
import '../../../sessions/presentation/pt/record_session/recorded_balances.dart';
import '../../data/client_sessions.dart';
import '../../data/coach_package.dart';

/// Client summary for roster listing.
class ClientSummary {
  final UserModel user;
  final SessionModel? lastSession;
  final SessionModel? nextSession;
  final List<String> goalTags;

  const ClientSummary({
    required this.user,
    this.lastSession,
    this.nextSession,
    this.goalTags = const [],
  });
}

/// Full client detail with 5 tabs of data.
class ClientDetailData {
  final UserModel user;
  final List<SessionModel> sessions;
  final List<WorkoutAssignmentModel> workoutAssignments;
  final List<ProgressPhotoModel> progressPhotos;
  final StreakModel? streak;

  /// What this coach is running with the client: their own package with sessions left (several
  /// added up), never another coach's. Null when the coach has none running.
  final SessionPackageModel? activePackage;

  /// How many running packages [activePackage] adds up.
  final int runningPackages;
  final List<ClientNote> notes;

  /// The sessions, or the notes, could not be loaded: an empty list then means nothing.
  final bool sessionsFailed;
  final bool notesFailed;

  const ClientDetailData({
    required this.user,
    this.sessions = const [],
    this.workoutAssignments = const [],
    this.progressPhotos = const [],
    this.streak,
    this.activePackage,
    this.runningPackages = 1,
    this.notes = const [],
    this.sessionsFailed = false,
    this.notesFailed = false,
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
        createdAt: (mutOn(8191) ? ((DateTime.now())) : (DateTime.tryParse((mutOn(8192) ? (('')) : (json['createdAt']?.toString() ?? ''))) ??
            DateTime.now())),
      );
}

/// Map of memberId -> display name, derived from the trainer's roster.
/// Used by Home/Schedule session cards to label sessions with the actual
/// client name instead of a generic "Client" placeholder.
final clientNameByIdProvider = Provider.autoDispose<Map<String, String>>((ref) {
  // The last names stay while the roster reloads, and when a reload fails.
  final clients = (mutOn(8193) ? ((const <ClientSummary>[])) : (ref.watch(clientRosterProvider).valueOrNull ?? const <ClientSummary>[]));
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
      goalTags: user.goals ?? [],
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
      } catch (_) {}
    }

    // The client's active packages; which of them is this coach's is worked out below.
    List<SessionPackageModel> packages = <SessionPackageModel>[];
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
    } catch (_) {}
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

    return ClientDetailData(
      user: user,
      sessions: sessions,
      workoutAssignments: workouts,
      activePackage: running?.package,
      runningPackages: running?.count ?? 1,
      notes: notes,
      sessionsFailed: sessionsFailed,
      notesFailed: notesFailed,
    );
  },
);

/// pt.progress_measurements: the client's progress since day one + goal (own clients only;
/// the API answers 403 otherwise).
final clientJourneyProvider = FutureProvider.autoDispose.family<ProgressJourney, String>((ref, clientId) async {
  final gymId = ref.watch(activeGymIdProvider);
  if (gymId == null) {
    if (!mutOn(8233)) { throw ApiException(message: 'No active gym selected.', errorCode: 'NO_ACTIVE_GYM'); }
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
  if (!mutOn(8235)) { await ref.read(apiClientProvider).put<Object?>(
        ApiEndpoints.clientProgressGoal(ClientId(clientId)),
        queryParameters: {'gymId': gymId},
        data: selection.toJson(),
        parser: (data) => data,
      ); }
  if (!mutOn(8236)) { ref.invalidate(clientJourneyProvider(clientId)); }
}

/// The coach may record this client's measurements: first check-in only (and that day); later
/// ones come from the member. True while the journey loads — the server enforces the rule.
final coachMayMeasureProvider = Provider.autoDispose.family<bool, String>((ref, clientId) =>
    (mutOn(8237) ? ((true)) : (ref.watch(clientJourneyProvider(clientId)).valueOrNull?.coachMayMeasure(DateTime.now()) ?? (mutOn(8238) ? (false) : (true)))));

/// What the signed-in coach is running with the client, with a session recorded a moment ago
/// already counted (the server takes it off the package a few seconds after it saves the session).
CoachPackage? _runningWithCoach(Ref ref, List<SessionPackageModel> packages) {
  final counted = withRecordedSessions(packages, ref.watch(recordedBalancesProvider), ref.read(clockProvider)());
  return runningWithCoach(counted, ref.watch(authProvider).user?.id);
}
