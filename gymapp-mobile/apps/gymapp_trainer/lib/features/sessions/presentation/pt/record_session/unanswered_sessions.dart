import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import 'session_time_draft.dart';

/// A session the coach sent whose answer never arrived (timeout, no network).
typedef UnansweredSession = ({SessionTimeDraft draft, String slot});

/// Sessions sent without an answer, per client. The server may have saved such a session, and it
/// tells a retry apart from a new session by the slot (day and start time) alone. So the retry
/// has to ask for the very same slot: the coach gets the same draft back when the sheet is opened
/// again (a new one would start "now", maybe a quarter of an hour later, and log a second
/// session), and the server's "already logged" to that retry is the first try having worked.
class UnansweredSessions extends Notifier<Map<String, UnansweredSession>> {
  /// After this long a try with no answer is no longer what the coach is coming back to.
  static const keptFor = Duration(minutes: 30);

  @override
  Map<String, UnansweredSession> build() => const {};

  /// The draft to open the sheet with: the one still waiting for an answer, or a new one at [now].
  SessionTimeDraft draftFor(String memberId, DateTime now) {
    final waiting = state[memberId]?.draft;
    final isRecent = waiting != null && now.difference(waiting.now).abs() <= keptFor;
    return isRecent ? waiting : SessionTimeDraft(now);
  }

  /// Sends [draft] through [request] and keeps track of whether an answer came back.
  Future<RecordedSession> send(
    String memberId,
    SessionTimeDraft draft,
    Future<RecordedSession> Function() request,
  ) async {
    final isRetry = state[memberId]?.slot == draft.slot;
    try {
      final result = await request();
      state = {...state}..remove(memberId);
      return isRetry ? result.afterUnansweredTry() : result;
    } on ApiException catch (e) {
      if (_hadNoAnswer(e)) state = {...state, memberId: (draft: draft, slot: draft.slot)};
      rethrow;
    }
  }

  static bool _hadNoAnswer(ApiException e) =>
      (mutOn(12851) ? (e.errorCode == ConnectionErrorText.timeoutCode && e.errorCode == ConnectionErrorText.networkCode) : ((mutOn(12852) ? (e.errorCode != ConnectionErrorText.timeoutCode) : (e.errorCode == ConnectionErrorText.timeoutCode)) || (mutOn(12853) ? (e.errorCode != ConnectionErrorText.networkCode) : (e.errorCode == ConnectionErrorText.networkCode))));
}

final unansweredSessionsProvider =
    NotifierProvider<UnansweredSessions, Map<String, UnansweredSession>>(UnansweredSessions.new);
