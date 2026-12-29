using GymApp.Common.Domain;

namespace GymApp.Modules.Scheduling.Domain.Errors;

public static class SchedulingErrors
{
    public static Error SessionNotFound(Guid id) =>
        new("Scheduling.SessionNotFound", $"Session with ID '{id}' was not found.");

    public static readonly Error AvailabilityNotFound =
        new("Scheduling.AvailabilityNotFound", "Trainer availability was not found.");

    public static Error AvailabilityNotFoundForTrainer(Guid trainerId) =>
        new("Scheduling.AvailabilityNotFound", $"Trainer availability for trainer '{trainerId}' was not found.");

    public static readonly Error SlotNotAvailable =
        new("Scheduling.SlotNotAvailable", "The requested time slot is not available.");

    public static readonly Error SessionAlreadyBooked =
        new("Scheduling.SessionAlreadyBooked", "A session is already booked for this time slot.");

    public static readonly Error InvalidStatusTransition =
        new("Scheduling.InvalidStatusTransition", "The requested status transition is not valid.");

    public static readonly Error AlreadyConfirmed =
        new("Scheduling.AlreadyConfirmed", "The session is already confirmed.");

    public static Error SessionTooEarly(DateTime scheduledAt, int allowedWindowMinutes) =>
        new("Scheduling.SessionTooEarly",
            $"Session can only be started within {allowedWindowMinutes} minutes of the scheduled time ({scheduledAt:O}). Enable the gym 'early_session_start' feature override to bypass this guard.");

    public static Error SessionInPast(DateTime scheduledAt) =>
        new("Scheduling.SessionInPast",
            $"Cannot confirm a session whose scheduled time ({scheduledAt:O}) is already in the past.");

    public static readonly Error AlreadyCompleted =
        new("Scheduling.AlreadyCompleted", "The session is already completed.");

    public static readonly Error AlreadyCancelled =
        new("Scheduling.AlreadyCancelled", "The session is already cancelled.");

    public static readonly Error TrainerLogAlreadyExists =
        new("Scheduling.TrainerLogAlreadyExists", "A trainer log already exists for this session.");

    public static readonly Error MemberLogAlreadyExists =
        new("Scheduling.MemberLogAlreadyExists", "A member log already exists for this session.");

    public static readonly Error MemberLogRequiresCompletedSession =
        new("Scheduling.MemberLogRequiresCompletedSession", "Feedback can only be submitted after the session is completed.");

    public static readonly Error NotSessionOwner =
        new("Scheduling.NotSessionOwner.Forbidden", "Only the session's member can submit member feedback.");

    public static readonly Error InvalidRating =
        new("Scheduling.InvalidRating", "Rating must be between 1 and 5.");

    public static readonly Error InvalidExertion =
        new("Scheduling.InvalidExertion", "Perceived exertion (RPE) must be between 1 and 10.");

    public static readonly Error DateAlreadyBlocked =
        new("Scheduling.DateAlreadyBlocked", "This date is already blocked.");

    public static readonly Error SlotOverlap =
        new("Scheduling.SlotOverlap", "The new slot overlaps with an existing active slot.");

    public static readonly Error InvalidDateRange =
        new("Scheduling.InvalidDateRange", "The supplied date range is invalid (end before start, or window too large).");

    public static readonly Error ExerciseLogRequiresCompletedSession =
        new("Scheduling.ExerciseLogRequiresCompletedSession", "Exercise logs can only be recorded for a completed session.");

    public static readonly Error DayLabelTooLong =
        new("Scheduling.DayLabelTooLong", "The day label must be 40 characters or fewer.");

    public static readonly Error ExerciseProgressForbidden =
        new("Scheduling.ExerciseProgress.Forbidden", "Only the member or one of their coaches can see this progress.");

    public static Error ExerciseLogNotFound(Guid id) =>
        new("Scheduling.ExerciseLogNotFound", $"Exercise log with ID '{id}' was not found.");

    public static readonly Error NotSessionTrainer =
        new("Scheduling.NotSessionTrainer.Forbidden", "Only the session's trainer can modify its exercise logs.");

    public static readonly Error VoiceNoteNotFound =
        new("Scheduling.VoiceNoteNotFound", "This session has no voice report yet.");

    public static readonly Error VoiceNoteNotTrainer =
        new("Scheduling.VoiceNoteNotTrainer.Forbidden", "Only the session's trainer can record or edit its voice report.");

    public static readonly Error VoiceNoteNotParticipant =
        new("Scheduling.VoiceNoteNotParticipant.Forbidden", "Only the session's trainer or member can hear its voice report.");

    public static readonly Error VoiceNoteDisabled =
        new("Scheduling.VoiceNoteDisabled.Forbidden", "Voice session reports are not turned on for this gym.");

    public static readonly Error NotSessionParticipant =
        new("Scheduling.NotSessionParticipant.Forbidden", "Only the session's trainer or member can read its exercise logs.");

    public static readonly Error MemberConfirmationNotPending =
        new("Scheduling.MemberConfirmationNotPending", "This session is not waiting for your confirmation.");

    public static readonly Error SessionNotDisputed =
        new("Scheduling.SessionNotDisputed", "Only a session the trainee disputed can be reversed.");

    public static readonly Error SessionNotRecorded =
        new("Scheduling.SessionNotRecorded.Conflict", "This session does not count: it was already taken back, or it never took place.");

    public static readonly Error SessionUndoTooLate =
        new("Scheduling.SessionUndoTooLate.Conflict", "A coach can undo a session on the day they recorded it. Ask the front desk to take it back.");

    public static readonly Error ClientNotAssignedToTrainer =
        new("Scheduling.ClientNotAssignedToTrainer.Forbidden", "This client has no active package with you.");

    public static readonly Error MemberNotYourClient =
        new("Scheduling.MemberNotYourClient.Forbidden", "This member is not one of your clients.");

    public static readonly Error NoSessionsRemaining =
        new("Scheduling.NoSessionsRemaining", "This client has no sessions left in their package.");

    public static readonly Error QuickLogTooOld =
        new("Scheduling.QuickLog.TooOld.Conflict", "A session can be recorded up to 7 days after it happened. Ask the front desk for older sessions.");

    /// <param name="meta">The day and start of the session already recorded, for the question the app asks.</param>
    public static Error QuickLogOverlaps(object meta) =>
        new("Scheduling.QuickLog.Overlaps.Conflict", "This client already has a session recorded at that time.", meta);

    public static readonly Error QuickLogNotStarted =
        new("Scheduling.QuickLog.NotStarted.Conflict", "This session hasn't started yet. Record it once it begins.");
}
