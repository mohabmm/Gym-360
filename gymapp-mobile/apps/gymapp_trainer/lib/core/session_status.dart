import 'package:gymapp_core/gymapp_core.dart';

/// The desk agreed with the client that the session never happened: it went back to the package
/// and is not counted for the coach.
const kSessionTakenBack = 'reversed';

/// The client said the session never happened and the desk has not answered yet.
const kSessionUnderReview = 'disputed';

/// How a session stands for the coach, in small letters: the server keeps a finished session as
/// "Completed" even after the client objected to it, and says so apart.
String shownStatusOf(SessionModel session) {
  final answer = session.memberConfirmation.toLowerCase();
  return answer == kSessionTakenBack || answer == kSessionUnderReview ? answer : session.status.toLowerCase();
}
