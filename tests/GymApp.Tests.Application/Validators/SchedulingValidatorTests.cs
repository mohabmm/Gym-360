using FluentValidation;
using GymApp.Modules.Scheduling.Application.Commands.BlockDate;
using GymApp.Modules.Scheduling.Application.Commands.BookSession;
using GymApp.Modules.Scheduling.Application.Commands.CancelSession;
using GymApp.Modules.Scheduling.Application.Commands.CreateRecurringSessions;
using GymApp.Modules.Scheduling.Application.Commands.LogMemberSession;
using GymApp.Modules.Scheduling.Application.Commands.LogTrainerSession;
using GymApp.Modules.Scheduling.Application.Commands.RespondToSession;
using GymApp.Modules.Scheduling.Application.Commands.SetAvailability;
using GymApp.Modules.Scheduling.Application.DTOs;

namespace GymApp.Tests.Application.Validators;

/// <summary>
/// What the server refuses before it touches a session. Each row changes one thing in a good
/// request and names the field the person is told about; <see cref="Fine"/> means the request goes through.
/// </summary>
public sealed class SchedulingValidatorTests
{
    private static readonly Guid Id = Guid.NewGuid();
    private static readonly DateOnly FarAhead = new(2099, 1, 1);

    private static string Text(int length) => new('x', length);

    /// <summary>The fields the person is told to correct.</summary>
    public sealed record Told(params string[] Fields);

    private static readonly Told Fine = new();

    private static void Check<T>(IValidator<T> validator, T command, Told told) =>
        validator.Validate(command).Errors.Select(e => e.PropertyName).Distinct().Should().Equal(told.Fields);

    private static readonly BookSessionCommand Booking = new(Id, Id, Id, FarAhead, new TimeOnly(10, 0), 60, "PersonalTraining", null);

    public static TheoryData<BookSessionCommand, Told> Bookings => new()
    {
        { Booking with { DurationMinutes = 15, Focus = Text(500) }, Fine },
        { Booking with { DurationMinutes = 180 }, Fine },
        { Booking with { DurationMinutes = 14 }, new Told("DurationMinutes") },
        { Booking with { DurationMinutes = 181 }, new Told("DurationMinutes") },
        { Booking with { Date = new DateOnly(2020, 1, 1) }, new Told("Date") },
        { Booking with { SessionType = "" }, new Told("SessionType") },
        { Booking with { Focus = Text(501) }, new Told("Focus") },
    };

    [Theory]
    [MemberData(nameof(Bookings))]
    public void Booking_a_session(BookSessionCommand command, Told told) => Check(new BookSessionCommandValidator(), command, told);

    private static readonly CancelSessionCommand Cancel = new(Id, Id, null);

    public static TheoryData<CancelSessionCommand, Told> Cancels => new()
    {
        { Cancel, Fine },
        { Cancel with { Reason = Text(500) }, Fine },
        { Cancel with { Reason = Text(501) }, new Told("Reason") },
        { Cancel with { SessionId = Guid.Empty }, new Told("SessionId") },
        { Cancel with { CancelledBy = Guid.Empty }, new Told("CancelledBy") },
    };

    [Theory]
    [MemberData(nameof(Cancels))]
    public void Cancelling_a_session(CancelSessionCommand command, Told told) => Check(new CancelSessionCommandValidator(), command, told);

    private static readonly CreateRecurringSessionsCommand Weekly = new(Id, Id, Id, DayOfWeek.Monday, new TimeOnly(10, 0), 60, "PersonalTraining", 12);

    public static TheoryData<CreateRecurringSessionsCommand, Told> Weeklies => new()
    {
        { Weekly, Fine },
        { Weekly with { WeeksAhead = 1 }, Fine },
        { Weekly with { WeeksAhead = 0 }, new Told("WeeksAhead") },
        { Weekly with { WeeksAhead = 13 }, new Told("WeeksAhead") },
        { Weekly with { DurationMinutes = 14 }, new Told("DurationMinutes") },
        { Weekly with { MemberId = Guid.Empty }, new Told("MemberId") },
    };

    [Theory]
    [MemberData(nameof(Weeklies))]
    public void Booking_every_week(CreateRecurringSessionsCommand command, Told told) =>
        Check(new CreateRecurringSessionsCommandValidator(), command, told);

    private static readonly LogMemberSessionCommand Rating = new(Id, Id, 1, 1, null, null, 1);

    public static TheoryData<LogMemberSessionCommand, Told> Ratings => new()
    {
        { Rating, Fine },
        { Rating with { Rating = 5, PerceivedExertion = 10, Satisfaction = 5 }, Fine },
        { Rating with { Rating = null, Satisfaction = null }, Fine }, // only "how hard was it?" was answered
        { Rating with { Rating = 0 }, new Told("Rating") },
        { Rating with { Rating = 6 }, new Told("Rating") },
        { Rating with { PerceivedExertion = 11 }, new Told("PerceivedExertion") },
        { Rating with { Satisfaction = 6 }, new Told("Satisfaction") },
        { Rating with { PersonalNotes = Text(1001) }, new Told("PersonalNotes") },
        { Rating with { Discomfort = Text(501) }, new Told("Discomfort") },
    };

    [Theory]
    [MemberData(nameof(Ratings))]
    public void Member_rates_a_session(LogMemberSessionCommand command, Told told) =>
        Check(new LogMemberSessionCommandValidator(), command, told);

    private static readonly LogTrainerSessionCommand Recap = new(Id, Id, "Bench", null, 1, null, null, null, null, true);

    public static TheoryData<LogTrainerSessionCommand, Told> Recaps => new()
    {
        { Recap, Fine },
        { Recap with { ClientEffortRating = 0 }, new Told("ClientEffortRating") },
        { Recap with { ClientEffortRating = 6 }, new Told("ClientEffortRating") },
        { Recap with { ExercisesPerformed = "" }, new Told("ExercisesPerformed") },
        { Recap with { ExercisesPerformed = Text(2001) }, new Told("ExercisesPerformed") },
        { Recap with { ActualVsPlanned = Text(2001) }, new Told("ActualVsPlanned") },
        { Recap with { Feedback = Text(1001) }, new Told("Feedback") },
        { Recap with { NextSessionFocus = Text(501) }, new Told("NextSessionFocus") },
    };

    [Theory]
    [MemberData(nameof(Recaps))]
    public void Coach_writes_the_recap(LogTrainerSessionCommand command, Told told) =>
        Check(new LogTrainerSessionCommandValidator(), command, told);

    private static readonly AvailabilitySlotDto Morning = new(DayOfWeek.Sunday, new TimeOnly(9, 0), new TimeOnly(12, 0));
    private static readonly SetAvailabilityCommand Hours = new(Id, Id, 60, 0, [Morning]);

    public static TheoryData<SetAvailabilityCommand, Told> CoachHours => new()
    {
        { Hours, Fine },
        { Hours with { BufferMinutes = 60, SessionDurationMinutes = 180 }, Fine },
        { Hours with { SessionDurationMinutes = 14 }, new Told("SessionDurationMinutes") },
        { Hours with { BufferMinutes = -1 }, new Told("BufferMinutes") },
        { Hours with { BufferMinutes = 61 }, new Told("BufferMinutes") },
        { Hours with { WeeklySlots = [] }, new Told("WeeklySlots") },
        { Hours with { WeeklySlots = [Morning with { EndTime = new TimeOnly(9, 0) }] }, new Told("WeeklySlots[0].StartTime") },
    };

    [Theory]
    [MemberData(nameof(CoachHours))]
    public void Coach_sets_hours(SetAvailabilityCommand command, Told told) => Check(new SetAvailabilityCommandValidator(), command, told);

    [Fact]
    public void A_day_off_is_not_in_the_past_and_a_dispute_reason_is_short()
    {
        var off = new BlockDateCommand(Id, Id, FarAhead, "Eid", false);
        Check(new BlockDateCommandValidator(), off, Fine);
        Check(new BlockDateCommandValidator(), off with { Date = new DateOnly(2020, 1, 1) }, new Told("Date"));
        Check(new BlockDateCommandValidator(), off with { Reason = Text(501) }, new Told("Reason"));

        var dispute = new RespondToSessionCommand(Id, Id, false, Text(500));
        Check(new RespondToSessionCommandValidator(), dispute, Fine);
        Check(new RespondToSessionCommandValidator(), dispute with { Reason = Text(501) }, new Told("Reason"));
    }
}
