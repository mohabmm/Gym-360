using GymApp.Modules.Scheduling.Application.Queries.GetSessions;
using GymApp.Modules.Scheduling.Domain.Entities;
using GymApp.Modules.Scheduling.Domain.Enums;
using GymApp.Modules.Scheduling.Domain.Repositories;
using GymApp.Modules.Scheduling.Domain.ValueObjects;

namespace GymApp.Tests.Application.Scheduling;

/// <summary>GET /scheduling/sessions: which sessions the list loads for the filters it was given.</summary>
public class GetSessionsQueryHandlerTests
{
    private static readonly Guid Gym = Guid.NewGuid();

    private readonly ISessionRepository _sessions = Substitute.For<ISessionRepository>();

    private static Session Booked() =>
        Session.Create(
            new SessionParticipants(Gym, Guid.NewGuid(), Guid.NewGuid()),
            new SessionSchedule(DateOnly.FromDateTime(DateTime.UtcNow.AddDays(1)), new TimeOnly(10, 0), 60),
            SessionType.PersonalTraining);

    private static Session Done() => Session.LogCompleted(
        new SessionParticipants(Gym, Guid.NewGuid(), Guid.NewGuid()),
        new SessionSchedule(new DateOnly(2026, 12, 1), new TimeOnly(10, 0), 60),
        notes: null);

    // The staff list with no trainer or member used to ask for trainer Guid.Empty and came back empty.
    [Fact]
    public async Task With_no_trainer_or_member_the_whole_gym_is_listed()
    {
        _sessions.GetByGymAsync(Arg.Is<GymDateRange>(r => r.GymId == Gym), Arg.Any<CancellationToken>())
            .Returns(new[] { Booked(), Booked() });

        var result = await new GetSessionsQueryHandler(_sessions).Handle(
            new GetSessionsQuery(Gym, TrainerId: null, MemberId: null, From: null, To: null, Status: null, Page: 1, PageSize: 20),
            CancellationToken.None);

        result.Value.TotalCount.Should().Be(2);
        await _sessions.DidNotReceiveWithAnyArgs().GetByTrainerAsync(default, default!, default);
    }

    // X-11: a coach reads his own sessions with one member; the member used to be ignored next to a coach.
    [Fact]
    public async Task A_coach_and_a_member_together_list_the_sessions_they_had_with_each_other()
    {
        var together = Booked();
        _sessions.GetByTrainerAsync(together.TrainerId, Arg.Any<GymDateRange>(), Arg.Any<CancellationToken>())
            .Returns(new[] { together, Booked() });

        var result = await new GetSessionsQueryHandler(_sessions).Handle(
            new GetSessionsQuery(Gym, together.TrainerId, together.MemberId, null, null, null, 1, 20), CancellationToken.None);

        result.Value.Items.Should().ContainSingle().Which.Id.Should().Be(together.Id);
    }

    // Three sessions: waiting for the coach, done and waiting for the member, done and confirmed.
    [Theory]
    [InlineData("Pending", null, 1)]
    [InlineData("completed", null, 2)]
    [InlineData(null, "Pending", 1)]
    [InlineData("Completed", "Confirmed", 1)]
    [InlineData(null, null, 3)]
    [InlineData("", " ", 3)]
    public async Task A_status_or_confirmation_filter_shows_only_those(string? status, string? confirmation, int count)
    {
        var confirmed = Done();
        confirmed.ConfirmByMember(new MemberResponse(confirmed.MemberId, DateTime.UtcNow, null));
        _sessions.GetByGymAsync(Arg.Any<GymDateRange>(), Arg.Any<CancellationToken>()).Returns(new[] { Booked(), Done(), confirmed });

        var result = await new GetSessionsQueryHandler(_sessions).Handle(
            new GetSessionsQuery(Gym, null, null, null, null, status, 1, 20, confirmation), CancellationToken.None);

        result.Value.TotalCount.Should().Be(count);
    }
}
