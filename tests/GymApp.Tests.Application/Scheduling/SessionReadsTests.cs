using GymApp.Common.Domain;
using GymApp.Modules.Identity.IntegrationEvents;
using GymApp.Modules.Scheduling.Application.Abstractions;
using GymApp.Modules.Scheduling.Application.IntegrationEvents;
using GymApp.Modules.Scheduling.Application.Queries.GetSessionExerciseLogs;
using GymApp.Modules.Scheduling.Application.Queries.GetUpcomingSessions;
using GymApp.Modules.Scheduling.Domain.Entities;
using GymApp.Modules.Scheduling.Domain.Enums;
using GymApp.Modules.Scheduling.Domain.Errors;
using GymApp.Modules.Scheduling.Domain.Repositories;
using GymApp.Modules.Scheduling.Domain.ValueObjects;
using Microsoft.Extensions.Logging.Abstractions;

namespace GymApp.Tests.Application.Scheduling;

/// <summary>The sessions still to come, for the member and the coach, and what was trained in one.</summary>
public sealed class SessionReadsTests
{
    private static readonly DateOnly Monday = new(2099, 1, 5);

    private static readonly DateTime WeekBefore = Monday.AddDays(-7).ToDateTime(TimeOnly.MinValue);

    private readonly Guid _gym = Guid.NewGuid();
    private readonly Guid _coach = Guid.NewGuid();
    private readonly Guid _member = Guid.NewGuid();
    private readonly ISessionRepository _sessions = Substitute.For<ISessionRepository>();
    private readonly ISchedulingUnitOfWork _unitOfWork = Substitute.For<ISchedulingUnitOfWork>();

    private Session Booked(DateOnly date, int hour, Guid? gym = null) =>
        Session.Create(new SessionParticipants(gym ?? _gym, _coach, _member), new SessionSchedule(date, new TimeOnly(hour, 0), 60), SessionType.PersonalTraining);

    private void MemberHas(params Session[] sessions) =>
        _sessions.GetUpcomingByMemberAsync(_member, Arg.Any<CancellationToken>()).Returns(sessions);

    private async Task<IEnumerable<Guid>> Upcoming(Guid user, string role) =>
        (await new GetUpcomingSessionsQueryHandler(_sessions).Handle(new GetUpcomingSessionsQuery(user, _gym, role), default)).Value.Select(s => s.Id);

    [Fact]
    public async Task The_next_session_is_first_and_other_gyms_are_left_out()
    {
        var (evening, morning, nextDay) = (Booked(Monday, 18), Booked(Monday, 9), Booked(Monday.AddDays(1), 8));
        MemberHas(nextDay, evening, Booked(Monday, 7, gym: Guid.NewGuid()), morning);

        (await Upcoming(_member, "trainee")).Should().Equal(morning.Id, evening.Id, nextDay.Id);
    }

    [Fact]
    public async Task A_coach_sees_the_sessions_he_gives()
    {
        var given = Booked(Monday, 18);
        _sessions.GetUpcomingByTrainerAsync(_coach, Arg.Any<CancellationToken>()).Returns([given]);

        (await Upcoming(_coach, "Trainer")).Should().Equal(given.Id);
    }

    private Task DeleteAccount() =>
        new AccountDeletionRequestedIntegrationEventHandler(_sessions, _unitOfWork, NullLogger<AccountDeletionRequestedIntegrationEventHandler>.Instance)
            .Handle(new AccountDeletionRequestedIntegrationEvent(_member, DateTime.UtcNow.AddDays(30)), default);

    [Fact]
    public async Task Deleting_an_account_frees_the_hours_it_had_booked()
    {
        var (waiting, confirmed, started) = (Booked(Monday, 9), Booked(Monday, 18), Booked(Monday, 20));
        confirmed.Confirm(WeekBefore);
        started.Confirm(WeekBefore);
        started.StartSession(Monday.ToDateTime(new TimeOnly(20, 0)), new EarlyStartPolicy(EarlyWindowMinutes: 0, AllowEarlyStart: false));
        MemberHas(waiting, confirmed, started);

        await DeleteAccount();

        new[] { waiting, confirmed, started }.Select(s => s.Status)
            .Should().Equal(SessionStatus.CancelledByMember, SessionStatus.CancelledByMember, SessionStatus.InProgress);
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task What_was_trained_is_read_in_order_by_the_coach_and_the_member_only()
    {
        var session = Session.LogCompleted(new SessionParticipants(_gym, _coach, _member), new SessionSchedule(new DateOnly(2026, 12, 1), new TimeOnly(18, 0), 60), notes: null);
        foreach (var (name, order) in new[] { ("Row", 1), ("Bench", 0) })
            session.AddExerciseLog(new ExerciseLogDetails { ExerciseName = name, OrderIndex = order, Sets = 3, Reps = "10" });
        _sessions.GetByIdAsync(session.Id, Arg.Any<CancellationToken>()).Returns(session);
        var handler = new GetSessionExerciseLogsQueryHandler(_sessions);

        foreach (var reader in new[] { _coach, _member })
            (await handler.Handle(new GetSessionExerciseLogsQuery(session.Id, reader), default)).Value.Select(l => l.ExerciseName).Should().Equal("Bench", "Row");
        (await handler.Handle(new GetSessionExerciseLogsQuery(session.Id, Guid.NewGuid()), default)).Error.Should().Be(SchedulingErrors.NotSessionParticipant);
    }
}
