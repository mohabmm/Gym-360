import 'package:gymapp_core/gymapp_core.dart';

/// A session the coach logged as done. [id] matches the board's session ids ('s1', 's2', 's3')
/// when the coach also recorded its exercises.
SessionModel loggedSession(String id, DateTime at, {String confirmation = 'Confirmed', String? focus}) => SessionModel(
      id: id,
      gymId: 'g1',
      trainerId: 't1',
      memberId: 'm1',
      scheduledAt: at,
      durationMinutes: 60,
      sessionType: 'PersonalTraining',
      focus: focus,
      status: 'Completed',
      createdAt: at,
      memberConfirmation: confirmation,
    );

/// A session the coach booked and has not given yet.
SessionModel bookedSession(String id, DateTime at) => loggedSession(id, at).copyWith(status: 'Confirmed');

/// Five sessions: three with recorded exercises (on the board), one without, one waiting for the
/// member's confirmation with a long focus note.
List<SessionModel> fiveLoggedSessions() => [
      loggedSession('s1', DateTime(2026, 11, 1, 18, 30)),
      loggedSession('s2', DateTime(2026, 11, 3, 18, 30)),
      loggedSession('s3', DateTime(2026, 11, 8, 18, 30)),
      loggedSession('x4', DateTime(2026, 11, 12, 9)),
      loggedSession('x5', DateTime(2026, 11, 15, 20, 15),
          confirmation: 'Pending', focus: 'تركيز على عضلات الظهر والكتف مع تمارين إطالة طويلة بعد الحصة'),
    ];

/// A weigh-in the coach took on [date].
BodyMetricEntryModel weighIn(String date, double kg) => BodyMetricEntryModel(
      id: date,
      userId: 'm1',
      gymId: 'g1',
      date: date,
      weight: kg,
      weightUnit: 'Kg',
      source: 'TrainerMeasured',
      loggedBy: 'c1',
      createdAt: DateTime.parse(date),
    );
