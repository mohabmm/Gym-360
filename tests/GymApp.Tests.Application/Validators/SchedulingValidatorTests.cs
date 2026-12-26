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
/// request and names the field the person is told about; null means the request is fine.
/// </summary>
public sealed class SchedulingValidatorTests
{
    private static readonly Guid Id = Guid.NewGuid();
    private static readonly DateOnly FarAhead = new(2099, 1, 1);

    private static string Text(int length) => new('x', length);

    private static void Check<T>(IValidator<T> validator, T command, string? field) =>
        validator.Validate(command).Errors.Select(e => e.PropertyName).Distinct()
            .Should().Equal(field is null ? [] : [field]);

    private static readonly BookSessionCommand Booking = new(Id, Id, Id, FarAhead, new TimeOnly(10, 0), 60, "PersonalTraining", null);

    public static TheoryData<BookSessionCommand, string?> Bookings => new()
    {
        { Booking with { DurationMinutes = 15, Focus = Text(500) }, null },
        { Booking with { DurationMinutes = 180 }, null },
        { Booking with { DurationMinutes = 14 }, "DurationMinutes" },
        { Booking with { DurationMinutes = 181 }, "DurationMinutes" },
        { Booking with { Date = new DateOnly(2020, 1, 1) }, "Date" },
        { Booking with { SessionType = "" }, "SessionType" },
        { Booking with { Focus = Text(501) }, "Focus" },
    };

    [Theory]
    [MemberData(nameof(Bookings))]
    public void Booking_a_session(BookSessionCommand command, string? field) => Check(new BookSessionCommandValidator(), command, field);

    private static readonly CancelSessionCommand Cancel = new(Id, Id, null);

    public static TheoryData<CancelSessionCommand, string?> Cancels => new()
    {
        { Cancel, null },
        { Cancel with { Reason = Text(500) }, null },
        { Cancel with { Reason = Text(501) }, "Reason" },
        { Cancel with { SessionId = Guid.Empty }, "SessionId" },
        { Cancel with { CancelledBy = Guid.Empty }, "CancelledBy" },
    };

    [Theory]
    [MemberData(nameof(Cancels))]
    public void Cancelling_a_session(CancelSessionCommand command, string? field) => Check(new CancelSessionCommandValidator(), command, field);

    private static readonly CreateRecurringSessionsCommand Weekly = new(Id, Id, Id, DayOfWeek.Monday, new TimeOnly(10, 0), 60, "PersonalTraining", 12);

    public static TheoryData<CreateRecurringSessionsCommand, string?> Weeklies => new()
    {
        { Weekly, null },
        { Weekly with { WeeksAhead = 1 }, null },
        { Weekly with { WeeksAhead = 0 }, "WeeksAhead" },
        { Weekly with { WeeksAhead = 13 }, "WeeksAhead" },
        { Weekly with { DurationMinutes = 14 }, "DurationMinutes" },
        { Weekly with { MemberId = Guid.Empty }, "MemberId" },
    };

    [Theory]
    [MemberData(nameof(Weeklies))]
    public void Booking_every_week(CreateRecurringSessionsCommand command, string? field) =>
        Check(new CreateRecurringSessionsCommandValidator(), command, field);

    private static readonly LogMemberSessionCommand Rating = new(Id, Id, 1, 1, null, null, 1);

    public static TheoryData<LogMemberSessionCommand, string?> Ratings => new()
    {
        { Rating, null },
        { Rating with { Rating = 5, PerceivedExertion = 10, Satisfaction = 5 }, null },
        { Rating with { Rating = 0 }, "Rating" },
        { Rating with { Rating = 6 }, "Rating" },
        { Rating with { PerceivedExertion = 11 }, "PerceivedExertion" },
        { Rating with { Satisfaction = 6 }, "Satisfaction" },
        { Rating with { PersonalNotes = Text(1001) }, "PersonalNotes" },
        { Rating with { Discomfort = Text(501) }, "Discomfort" },
    };

    [Theory]
    [MemberData(nameof(Ratings))]
    public void Member_rates_a_session(LogMemberSessionCommand command, string? field) =>
        Check(new LogMemberSessionCommandValidator(), command, field);

    private static readonly LogTrainerSessionCommand Recap = new(Id, Id, "Bench", null, 1, null, null, null, null, true);

    public static TheoryData<LogTrainerSessionCommand, string?> Recaps => new()
    {
        { Recap, null },
        { Recap with { ClientEffortRating = 0 }, "ClientEffortRating" },
        { Recap with { ClientEffortRating = 6 }, "ClientEffortRating" },
        { Recap with { ExercisesPerformed = "" }, "ExercisesPerformed" },
        { Recap with { ExercisesPerformed = Text(2001) }, "ExercisesPerformed" },
        { Recap with { ActualVsPlanned = Text(2001) }, "ActualVsPlanned" },
        { Recap with { Feedback = Text(1001) }, "Feedback" },
        { Recap with { NextSessionFocus = Text(501) }, "NextSessionFocus" },
    };

    [Theory]
    [MemberData(nameof(Recaps))]
    public void Coach_writes_the_recap(LogTrainerSessionCommand command, string? field) =>
        Check(new LogTrainerSessionCommandValidator(), command, field);

    private static readonly AvailabilitySlotDto Morning = new(DayOfWeek.Sunday, new TimeOnly(9, 0), new TimeOnly(12, 0));
    private static readonly SetAvailabilityCommand Hours = new(Id, Id, 60, 0, [Morning]);

    public static TheoryData<SetAvailabilityCommand, string?> CoachHours => new()
    {
        { Hours, null },
        { Hours with { BufferMinutes = 60, SessionDurationMinutes = 180 }, null },
        { Hours with { SessionDurationMinutes = 14 }, "SessionDurationMinutes" },
        { Hours with { BufferMinutes = -1 }, "BufferMinutes" },
        { Hours with { BufferMinutes = 61 }, "BufferMinutes" },
        { Hours with { WeeklySlots = [] }, "WeeklySlots" },
        { Hours with { WeeklySlots = [Morning with { EndTime = new TimeOnly(9, 0) }] }, "WeeklySlots[0].StartTime" },
    };

    [Theory]
    [MemberData(nameof(CoachHours))]
    public void Coach_sets_hours(SetAvailabilityCommand command, string? field) => Check(new SetAvailabilityCommandValidator(), command, field);

    [Fact]
    public void A_day_off_is_not_in_the_past_and_a_dispute_reason_is_short()
    {
        var off = new BlockDateCommand(Id, Id, FarAhead, "Eid", false);
        Check(new BlockDateCommandValidator(), off, null);
        Check(new BlockDateCommandValidator(), off with { Date = new DateOnly(2020, 1, 1) }, "Date");
        Check(new BlockDateCommandValidator(), off with { Reason = Text(501) }, "Reason");

        var dispute = new RespondToSessionCommand(Id, Id, false, Text(500));
        Check(new RespondToSessionCommandValidator(), dispute, null);
        Check(new RespondToSessionCommandValidator(), dispute with { Reason = Text(501) }, "Reason");
    }
}
