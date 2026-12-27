import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter_riverpod/flutter_riverpod.dart';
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
        createdAt: (mutOn(7938) ? ((DateTime.now())) : (DateTime.tryParse((mutOn(7939) ? (('')) : (json['createdAt']?.toString() ?? ''))) ??
            DateTime.now())),
      );
}

/// Map of memberId -> display name, derived from the trainer's roster.
/// Used by Home/Schedule session cards to label sessions with the actual
/// client name instead of a generic "Client" placeholder.
final clientNameByIdProvider = Provider.autoDispose<Map<String, String>>((ref) {
  // The last names stay while the roster reloads, and when a reload fails.
  final clients = (mutOn(7940) ? ((const <ClientSummary>[])) : (ref.watch(clientRosterProvider).valueOrNull ?? const <ClientSummary>[]));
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

/// One part of the client's page. When it could not be loaded it is null and [failed], so the page
/// never shows an empty list in its place.
typedef _Part<T> = ({T? value, bool failed});

Future<_Part<T>> _part<T>(Future<T> Function() load, {bool isOn = true}) async {
  // Skip modules that are off for this gym (no 403 round-trips, no hidden data).
  if (!isOn) return (value: null, failed: false);
  try {
    return (value: await load(), failed: false);
  } catch (_) {
    return (value: null, failed: true);
  }
}

/// What the client's page asks the server for.
class _ClientApi {
  final ApiClient _api;
  final String gymId;
  final String clientId;

  const _ClientApi(this._api, {required this.gymId, required this.clientId});

  /// The server answers with a list, or a page of one (`items`).
  static List<T> Function(dynamic) _listOf<T>(T Function(Map<String, dynamic>) fromJson) => (data) {
        final list = data is Map ? data['items'] : data;
        return list is List ? [for (final e in list) fromJson(Map<String, dynamic>.from(e as Map))] : <T>[];
      };

  /// `MemberDto` carries `memberId` (the user id) and `phoneNumber`; [UserModel] reads `id` and `phone`.
  Future<UserModel> user() => _api.get<UserModel>(
        ApiEndpoints.gymMemberById(GymId(gymId), MemberId(clientId)),
        parser: (data) {
          final json = Map<String, dynamic>.from(data as Map);
          if (!mutOn(7958)) { json['id'] ??= json['memberId']; }
          if (!mutOn(7959)) { json['phone'] ??= json['phoneNumber']; }
          return UserModel.fromJson(json);
        },
      );

  Future<List<WorkoutAssignmentModel>> workouts() => _api.get<List<WorkoutAssignmentModel>>(
        ApiEndpoints.workoutAssignments,
        queryParameters: {'clientId': clientId, 'page': (mutOn(7960) ? (2) : (1)), 'pageSize': (mutOn(7961) ? (51) : (50))},
        parser: _listOf(WorkoutAssignmentModel.fromJson),
      );

  /// The client's active packages, with any coach.
  Future<List<SessionPackageModel>> packages() => _api.get<List<SessionPackageModel>>(
        ApiEndpoints.sessionPackages,
        queryParameters: {'gymId': gymId, 'memberId': clientId, 'status': 'active'},
        parser: _listOf(SessionPackageModel.fromJson),
      );

  Future<List<ClientNote>> notes() => _api.get<List<ClientNote>>(
        ApiEndpoints.gymMemberNotes(GymId(gymId), MemberId(clientId)),
        parser: _listOf(ClientNote.fromJson),
      );

  /// Every session with this client, not only the server's default month.
  Future<List<SessionModel>> sessions(DateTime today) =>
      ClientSessionsLoader(_api, gymId: gymId).load(clientId, today: today);

  Future<IntakeForm?> intake() => IntakeForm.load(_api, gymId: gymId, clientId: clientId);
}

/// Detailed client data by ID.
final clientDetailProvider = FutureProvider.autoDispose.family<ClientDetailData, String>((ref, clientId) async {
  final flags = ref.read(featureFlagsProvider);
  final apiClient = ref.watch(apiClientProvider);
  final gymId = ref.watch(activeGymIdProvider);
  if (gymId == null) throw const ApiException(message: 'No active gym selected.', errorCode: 'NO_ACTIVE_GYM');

  final api = _ClientApi(apiClient, gymId: gymId, clientId: clientId);
  final keepsRecords = flags.isEnabled(FeatureFlagKeys.gymMemberRecords);
  final today = ref.read(clockProvider)();
  final user = await api.user();
  final sessions = await _part(() => api.sessions(today));
  final workouts = await _part(api.workouts, isOn: flags.isEnabled(FeatureFlagKeys.trainingWorkouts));
  final packages = await _part(api.packages);
  final notes = await _part(api.notes, isOn: keepsRecords);
  final intake = await _part(api.intake, isOn: keepsRecords);
  final running = _runningWithCoach(ref, packages.value ?? const []);

  return ClientDetailData(
    user: user,
    sessions: sessions.value ?? const [],
    workoutAssignments: workouts.value ?? const [],
    activePackage: running?.package,
    runningPackages: running?.count ?? 1,
    notes: notes.value ?? const [],
    intake: intake.value,
    sessionsFailed: sessions.failed,
    workoutsFailed: workouts.failed,
    packageFailed: packages.failed,
    notesFailed: notes.failed,
    intakeFailed: intake.failed,
  );
});

/// pt.progress_measurements: the client's progress since day one + goal (own clients only;
/// the API answers 403 otherwise).
final clientJourneyProvider = FutureProvider.autoDispose.family<ProgressJourney, String>((ref, clientId) async {
  final gymId = ref.watch(activeGymIdProvider);
  if (gymId == null) {
    if (!mutOn(7971)) { throw ApiException(message: 'No active gym selected.', errorCode: 'NO_ACTIVE_GYM'); }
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
  if (!mutOn(7973)) { await ref.read(apiClientProvider).put<Object?>(
        ApiEndpoints.clientProgressGoal(ClientId(clientId)),
        queryParameters: {'gymId': gymId},
        data: selection.toJson(),
        parser: (data) => data,
      ); }
  if (!mutOn(7974)) { ref.invalidate(clientJourneyProvider(clientId)); }
}

/// The coach may record this client's measurements: first check-in only (and that day); later
/// ones come from the member. True while the journey loads — the server enforces the rule.
final coachMayMeasureProvider = Provider.autoDispose.family<bool, String>((ref, clientId) =>
    (mutOn(7975) ? ((true)) : (ref.watch(clientJourneyProvider(clientId)).valueOrNull?.coachMayMeasure(DateTime.now()) ?? (mutOn(7976) ? (false) : (true)))));

/// What the signed-in coach is running with the client, with a session recorded a moment ago
/// already counted (the server takes it off the package a few seconds after it saves the session).
CoachPackage? _runningWithCoach(Ref ref, List<SessionPackageModel> packages) {
  final counted = withRecordedSessions(packages, ref.watch(recordedBalancesProvider), ref.read(clockProvider)());
  return runningWithCoach(counted, ref.watch(authProvider).user?.id);
}
