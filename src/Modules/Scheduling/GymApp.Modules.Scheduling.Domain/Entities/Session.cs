using GymApp.Common.Domain;
using GymApp.Modules.Scheduling.Domain.Enums;
using GymApp.Modules.Scheduling.Domain.Errors;
using GymApp.Modules.Scheduling.Domain.Events;
using GymApp.Modules.Scheduling.Domain.ValueObjects;

namespace GymApp.Modules.Scheduling.Domain.Entities;

public sealed class Session : Entity
{
    private static readonly SessionStatus[] CancellableStatuses =
    [
        SessionStatus.Pending,
        SessionStatus.Confirmed
    ];

    public const int MaxDayLabelLength = 40;

    private readonly List<SessionExerciseLog> _exerciseLogs = new();

    private Session() : base() { }

    private Session(
        SessionParticipants participants,
        SessionSchedule schedule,
        SessionType sessionType) : base(Guid.NewGuid())
    {
        GymId = participants.GymId;
        TrainerId = participants.TrainerId;
        MemberId = participants.MemberId;
        ScheduledDate = schedule.Date;
        ScheduledTime = schedule.Time;
        DurationMinutes = schedule.DurationMinutes;
        SessionType = sessionType;
        Status = SessionStatus.Pending;
        CreatedAt = DateTime.UtcNow;
    }

    public Guid GymId { get; private set; }
    public Guid TrainerId { get; private set; }
    public Guid MemberId { get; private set; }
    public DateOnly ScheduledDate { get; private set; }
    public TimeOnly ScheduledTime { get; private set; }
    public int DurationMinutes { get; private set; }
    public SessionType SessionType { get; private set; }
    public string? Focus { get; private set; }

    /// <summary>pt.exercise_progress: the day type the coach trained (e.g. "Push Day").</summary>
    public string? DayLabel { get; private set; }
    public SessionStatus Status { get; private set; }
    public bool IsRecurring { get; private set; }
    public string? RecurrenceRule { get; private set; }
    public TrainerLog? TrainerLog { get; private set; }
    public MemberLog? MemberLog { get; private set; }
    public IReadOnlyCollection<SessionExerciseLog> ExerciseLogs => _exerciseLogs.AsReadOnly();
    public string? CancellationReason { get; private set; }
    public DateTime? CancelledAt { get; private set; }
    public DateTime CreatedAt { get; private set; }

    /// <summary>Logged by the coach in one step (no booking), see <see cref="LogCompleted"/>.</summary>
    public bool IsQuickLog { get; private set; }

    public MemberConfirmationStatus MemberConfirmation { get; private set; }
    public DateTime? MemberRespondedAt { get; private set; }
    public string? DisputeReason { get; private set; }

    /// <summary>
    /// Who took the session back: its coach, or somebody at the desk. When and why are in
    /// <see cref="CancelledAt"/> and <see cref="CancellationReason"/>. Null for the ones from before this was kept.
    /// </summary>
    public Guid? TakenBackBy { get; private set; }

    public static Session Create(
        SessionParticipants participants,
        SessionSchedule schedule,
        SessionType sessionType,
        string? focus = null) =>
        Booked(new Session(participants, schedule, sessionType) { Focus = focus });

    public static Session CreateRecurring(
        SessionParticipants participants,
        SessionSchedule schedule,
        SessionType sessionType,
        string? recurrenceRule) =>
        Booked(new Session(participants, schedule, sessionType)
        {
            IsRecurring = true,
            RecurrenceRule = recurrenceRule
        });

    /// <summary>
    /// Coach logs a session that already happened in one step (pt.dual_session_logging): the
    /// session is created completed, counts against the package like any completed session,
    /// and waits for the trainee to confirm.
    /// </summary>
    public static Session LogCompleted(SessionParticipants participants, SessionSchedule schedule, string? notes) =>
        LogCompleted(new QuickLog(participants, schedule, notes));

    public static Session LogCompleted(QuickLog log)
    {
        var session = new Session(log.Participants, log.Schedule, SessionType.PersonalTraining)
        {
            Id = log.Id,
            Focus = log.Notes,
            IsQuickLog = true,
        };
        session.MarkCompleted();
        return session;
    }

    /// <summary>Trainee confirms the coach's log, also after a "not me" the desk has not answered yet.</summary>
    public Result ConfirmByMember(MemberResponse response)
    {
        var check = EnsureStillOpen(response, MemberConfirmationStatus.Pending, MemberConfirmationStatus.Disputed);
        if (check.IsFailure)
            return check;

        MemberConfirmation = MemberConfirmationStatus.Confirmed;
        MemberRespondedAt = response.AtUtc;
        DisputeReason = null;
        return Result.Success();
    }

    /// <summary>Trainee says the session did not happen; the desk reviews it.</summary>
    public Result DisputeByMember(MemberResponse response)
    {
        var check = EnsureStillOpen(response, MemberConfirmationStatus.Pending);
        if (check.IsFailure)
            return check;

        MemberConfirmation = MemberConfirmationStatus.Disputed;
        MemberRespondedAt = response.AtUtc;
        DisputeReason = response.Reason;
        return Result.Success();
    }

    /// <summary>
    /// The desk takes a session back: one the trainee disputed as it is, any other with a written
    /// <paramref name="reason"/> (the wrong client, the wrong day), also after the trainee confirmed it.
    /// </summary>
    public Result TakeBack(string? reason = null, Guid? staffId = null)
    {
        if (MemberConfirmation != MemberConfirmationStatus.Disputed && string.IsNullOrWhiteSpace(reason))
            return Result.Failure(SchedulingErrors.SessionNotDisputed);

        return Reverse(new TakingBack(staffId, reason));
    }

    /// <summary>The coach undoes a session recorded by mistake, on the day it was recorded.</summary>
    public Result UndoByCoach(GymDay today) =>
        !IsRecorded || MayBeUndoneOn(today) ? Reverse(new TakingBack(TrainerId, Reason: null)) : Result.Failure(SchedulingErrors.SessionUndoTooLate);

    /// <summary>The coach may still undo this session himself; after today it is the desk's to take back.</summary>
    public bool MayBeUndoneOn(GymDay today) => IsRecorded && IsRecordedOn(today);

    /// <summary>It happened and counts: done, and not taken back.</summary>
    private bool IsRecorded =>
        Status == SessionStatus.Completed && MemberConfirmation != MemberConfirmationStatus.Reversed;

    /// <summary>A booked session was made days before it happened: it is recorded on its own day.</summary>
    private bool IsRecordedOn(GymDay today) =>
        IsQuickLog ? CreatedAt >= today.StartedAtUtc : ScheduledDate >= today.Date;

    /// <summary>It counts and was going on during <paramref name="time"/>.</summary>
    public bool TookPlaceDuring(SessionSchedule time) =>
        IsRecorded && new SessionSchedule(ScheduledDate, ScheduledTime, DurationMinutes).Overlaps(time);

    private sealed record TakingBack(Guid? By, string? Reason);

    private Result Reverse(TakingBack taken)
    {
        if (!IsRecorded)
            return Result.Failure(SchedulingErrors.SessionNotRecorded);

        CancellationReason = string.IsNullOrWhiteSpace(taken.Reason) ? null : taken.Reason.Trim();
        CancelledAt = DateTime.UtcNow;
        TakenBackBy = taken.By;
        MemberConfirmation = MemberConfirmationStatus.Reversed;
        RaiseDomainEvent(new SessionReversedDomainEvent(Id, TrainerId, MemberId, GymId));
        return Result.Success();
    }

    /// <summary>
    /// Desk checked a dispute and the session did happen: it counts as confirmed and leaves the
    /// review list. The package session stays deducted, so nothing is raised for billing.
    /// </summary>
    public Result RejectDispute()
    {
        if (MemberConfirmation != MemberConfirmationStatus.Disputed)
            return Result.Failure(SchedulingErrors.SessionNotDisputed);

        MemberConfirmation = MemberConfirmationStatus.Confirmed;
        return Result.Success();
    }

    private Result EnsureStillOpen(MemberResponse response, params MemberConfirmationStatus[] open)
    {
        if (response.MemberId != MemberId)
            return Result.Failure(SchedulingErrors.NotSessionParticipant);

        return open.Contains(MemberConfirmation)
            ? Result.Success()
            : Result.Failure(SchedulingErrors.MemberConfirmationNotPending);
    }

    private void MarkCompleted()
    {
        Status = SessionStatus.Completed;
        MemberConfirmation = MemberConfirmationStatus.Pending;
        RaiseDomainEvent(new SessionCompletedDomainEvent(Id, TrainerId, MemberId, GymId));
    }

    private static Session Booked(Session session)
    {
        session.RaiseDomainEvent(new SessionBookedDomainEvent(
            session.Id, session.TrainerId, session.MemberId, session.GymId));
        return session;
    }

    /// <param name="nowGymLocal">
    /// Current time as gym-local wall-clock — the same frame ScheduledDate/ScheduledTime
    /// are stored in. Callers convert from UTC; passing raw UTC skews the guard by the
    /// gym's UTC offset.
    /// </param>
    public Result Confirm(DateTime nowGymLocal)
    {
        if (Status == SessionStatus.Confirmed)
            return Result.Failure(SchedulingErrors.AlreadyConfirmed);

        if (Status != SessionStatus.Pending)
            return Result.Failure(SchedulingErrors.InvalidStatusTransition);

        // Reject confirming a session whose scheduled time has already passed
        // (a past booking request can still be cancelled or marked no-show).
        var scheduledStart = ScheduledDate.ToDateTime(ScheduledTime);
        if (scheduledStart <= nowGymLocal)
            return Result.Failure(SchedulingErrors.SessionInPast(scheduledStart));

        Status = SessionStatus.Confirmed;
        RaiseDomainEvent(new SessionConfirmedDomainEvent(Id));
        return Result.Success();
    }

    /// <param name="nowGymLocal">Current time as gym-local wall-clock (see <see cref="Confirm"/>).</param>
    public Result StartSession(DateTime nowGymLocal, EarlyStartPolicy earlyStart)
    {
        if (Status != SessionStatus.Confirmed)
            return Result.Failure(SchedulingErrors.InvalidStatusTransition);

        if (!earlyStart.AllowEarlyStart)
        {
            var scheduledStart = ScheduledDate.ToDateTime(ScheduledTime);
            if (nowGymLocal < scheduledStart.AddMinutes(-earlyStart.EarlyWindowMinutes))
                return Result.Failure(SchedulingErrors.SessionTooEarly(scheduledStart, earlyStart.EarlyWindowMinutes));
        }

        Status = SessionStatus.InProgress;
        return Result.Success();
    }

    public Result Complete()
    {
        if (Status == SessionStatus.Completed)
            return Result.Failure(SchedulingErrors.AlreadyCompleted);

        if (Status != SessionStatus.InProgress)
            return Result.Failure(SchedulingErrors.InvalidStatusTransition);

        MarkCompleted();
        return Result.Success();
    }

    public Result Cancel(SessionCancellation cancellation)
    {
        var (reason, cancelledBy, isLateCancellation) = cancellation;

        if (Status is SessionStatus.CancelledByTrainer or SessionStatus.CancelledByMember or SessionStatus.LateCancelled)
            return Result.Failure(SchedulingErrors.AlreadyCancelled);

        if (!CancellableStatuses.Contains(Status))
            return Result.Failure(SchedulingErrors.InvalidStatusTransition);

        CancellationReason = reason;
        CancelledAt = DateTime.UtcNow;

        if (isLateCancellation)
        {
            Status = SessionStatus.LateCancelled;
        }
        else
        {
            Status = cancelledBy == TrainerId
                ? SessionStatus.CancelledByTrainer
                : SessionStatus.CancelledByMember;
        }

        RaiseDomainEvent(new SessionCancelledDomainEvent(Id, cancelledBy, isLateCancellation));
        return Result.Success();
    }

    public Result MarkNoShow()
    {
        if (!CancellableStatuses.Contains(Status))
            return Result.Failure(SchedulingErrors.InvalidStatusTransition);

        Status = SessionStatus.NoShow;
        RaiseDomainEvent(new SessionNoShowDomainEvent(Id, MemberId, GymId));
        return Result.Success();
    }

    public Result LogTrainerSession(TrainerLogDetails details)
    {
        if (TrainerLog is not null)
            return Result.Failure(SchedulingErrors.TrainerLogAlreadyExists);

        if (!IsRating(details.ClientEffortRating))
            return Result.Failure(SchedulingErrors.InvalidRating);

        TrainerLog = TrainerLog.Create(Id, details);

        RaiseDomainEvent(new TrainerLoggedSessionDomainEvent(Id, TrainerId));
        return Result.Success();
    }

    public Result LogMemberSession(MemberLogDetails details)
    {
        if (Status != SessionStatus.Completed)
            return Result.Failure(SchedulingErrors.MemberLogRequiresCompletedSession);

        if (MemberLog is not null && !MemberLog.IsCompletedBy(details))
            return Result.Failure(SchedulingErrors.MemberLogAlreadyExists);

        var validation = ValidateMemberLog(details);
        if (validation.IsFailure)
            return validation;

        if (MemberLog is not null)
        {
            MemberLog.Complete(details);
            return Result.Success();
        }

        MemberLog = MemberLog.Create(Id, details);

        RaiseDomainEvent(new MemberLoggedSessionDomainEvent(Id, MemberId));
        return Result.Success();
    }

    public Result<SessionExerciseLog> AddExerciseLog(ExerciseLogDetails details)
    {
        if (Status != SessionStatus.Completed)
            return Result.Failure<SessionExerciseLog>(SchedulingErrors.ExerciseLogRequiresCompletedSession);

        var log = SessionExerciseLog.Create(Id, details);

        _exerciseLogs.Add(log);
        RaiseDomainEvent(new ExerciseLoggedDomainEvent(Id, log.Id, TrainerId, MemberId));
        return Result.Success(log);
    }

    public Result UpdateExerciseLog(Guid logId, ExerciseLogDetails details)
    {
        if (Status != SessionStatus.Completed)
            return Result.Failure(SchedulingErrors.ExerciseLogRequiresCompletedSession);

        var log = _exerciseLogs.FirstOrDefault(l => l.Id == logId);
        if (log is null)
            return Result.Failure(SchedulingErrors.ExerciseLogNotFound(logId));

        log.Apply(details);
        return Result.Success();
    }

    /// <summary>pt.exercise_progress: the coach names the day trained ("Push Day"); blank clears it.</summary>
    public Result SetDayLabel(string? dayLabel)
    {
        if (Status != SessionStatus.Completed)
            return Result.Failure(SchedulingErrors.ExerciseLogRequiresCompletedSession);

        var trimmed = dayLabel?.Trim();
        if (trimmed is { Length: > MaxDayLabelLength })
            return Result.Failure(SchedulingErrors.DayLabelTooLong);

        DayLabel = string.IsNullOrEmpty(trimmed) ? null : trimmed;
        return Result.Success();
    }

    /// <summary>
    /// pt.exercise_progress: every bulk save sends the session's whole exercise list (live
    /// session, post-session log, "record last session"), so it replaces what was saved before
    /// instead of adding a second copy of each exercise.
    /// </summary>
    public void ClearExerciseLogs() => _exerciseLogs.Clear();

    public Result RemoveExerciseLog(Guid logId)
    {
        var log = _exerciseLogs.FirstOrDefault(l => l.Id == logId);
        if (log is null)
            return Result.Failure(SchedulingErrors.ExerciseLogNotFound(logId));

        _exerciseLogs.Remove(log);
        return Result.Success();
    }

    private static Result ValidateMemberLog(MemberLogDetails details)
    {
        if (!IsRatingOrNotGiven(details.Rating))
            return Result.Failure(SchedulingErrors.InvalidRating);

        if (!IsExertion(details.PerceivedExertion))
            return Result.Failure(SchedulingErrors.InvalidExertion);

        if (!IsRatingOrNotGiven(details.Satisfaction))
            return Result.Failure(SchedulingErrors.InvalidRating);

        return Result.Success();
    }

    // 1–5 scale used for ratings, satisfaction and client effort.
    private static bool IsRating(int value) => value is >= 1 and <= 5;

    // A member who only said how hard the session felt gave no rating, and none is made up for them.
    private static bool IsRatingOrNotGiven(int? value) => value is null || IsRating(value.Value);

    // RPE: 1–10 scale.
    private static bool IsExertion(int value) => value is >= 1 and <= 10;
}
