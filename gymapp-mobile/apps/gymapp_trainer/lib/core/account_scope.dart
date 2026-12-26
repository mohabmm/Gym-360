import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/sessions/presentation/pt/record_session/recorded_balances.dart';
import '../features/sessions/presentation/pt/record_session/unanswered_sessions.dart';
import '../features/sessions/presentation/pt/trial_recap_widgets.dart';
import 'providers.dart';

/// State kept in memory for the signed-in coach and their gym. Signing out resets all of it, so
/// the next account on the same phone never sees (or sends for) the previous one. Providers that
/// load from the server need no entry: they watch the active gym and reload when it changes.
final List<ProviderOrFamily> accountScopedProviders = [
  activeGymIdProvider,
  gymBrandingProvider,
  gymSuspensionProvider,
  testModeProvider,
  recordedBalancesProvider,
  unansweredSessionsProvider,
  sentTrialPlansProvider,
];
