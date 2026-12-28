import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/features/clients/presentation/providers/client_providers.dart';
import 'package:gymapp_trainer/features/communication/presentation/providers/communication_providers.dart';
import 'package:gymapp_trainer/features/home/presentation/providers/trainer_dashboard_provider.dart';
import 'package:gymapp_trainer/features/plans/data/coach_overview.dart';
import 'package:gymapp_trainer/features/revenue/presentation/providers/revenue_providers.dart';
import 'package:gymapp_trainer/features/scheduling/presentation/providers/scheduling_providers.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/sent_trial_plans.dart';

import 'test_api_client.dart';

/// What the phone says when it has no signal.
const offlineError = ApiException(message: 'Failed host lookup: api.gym-365.com', errorCode: ConnectionErrorText.networkCode);

const monaUser = UserModel(id: kClientId, email: 'm@example.com', firstName: 'Mona', lastName: 'Ali', role: 'Member');
const _monaPackage =
    SessionPackageModel(id: 'pkg-1', memberId: kClientId, memberName: 'Mona Ali', totalSessions: 10, remainingSessions: 4);

/// Mona's session today, confirmed.
SessionModel monasSession() => SessionModel(
      id: 'session-1',
      gymId: kGymId,
      trainerId: kTrainerId,
      memberId: kClientId,
      scheduledAt: DateTime.now(),
      durationMinutes: 60,
      sessionType: 'PersonalTraining',
      status: 'Confirmed',
      createdAt: DateTime(2026, 12, 1),
    );

/// Everything Home and "My clients" show, as the server gives it until the phone loses its
/// signal ([offline]). [loads] counts how often each list was asked for.
class CoachListsServer {
  bool offline = false;
  final Map<String, int> loads = {};

  /// Every list asked for once more after it was first shown.
  static const everyListTwice = {'dashboard': 2, 'packages': 2, 'roster': 2, 'plan overview': 2, 'upcoming': 2, 'unread': 2, 'sent plans': 2};

  Future<T> _answer<T>(String list, T value) async {
    loads[list] = (loads[list] ?? 0) + 1;
    return offline ? throw offlineError : value;
  }

  TrainerDashboardData get _dashboard =>
      TrainerDashboardData(todaySessions: [monasSession()], totalClients: 37, sessionsCompletedThisMonth: 58);

  static const _overview = CoachPlanOverview(clients: [CoachClientPlan(traineeId: kClientId, planId: 'plan-1')]);

  List<Override> get lists => [
        clientRosterProvider.overrideWith((ref) => _answer('roster', const [ClientSummary(user: monaUser)])),
        allClientPackagesProvider.overrideWith((ref) => _answer('packages', const [_monaPackage])),
        trainerDashboardProvider.overrideWith((ref) => _answer('dashboard', _dashboard)),
        coachPlanOverviewProvider.overrideWith((ref) => _answer('plan overview', _overview)),
        upcomingSessionsProvider.overrideWith((ref) => _answer('upcoming', [monasSession()])),
        sentTrialPlansProvider.overrideWith((ref) => _answer('sent plans', const {})),
        unreadNotificationCountProvider.overrideWith((ref) => _answer('unread', 0)),
      ];
}
