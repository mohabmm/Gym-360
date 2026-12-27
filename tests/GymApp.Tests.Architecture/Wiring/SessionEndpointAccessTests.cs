using FluentAssertions;
using GymApp.Common.Domain;
using GymApp.Modules.Scheduling.Application.Commands.RejectSessionDispute;
using GymApp.Modules.Scheduling.Application.DTOs;
using GymApp.Modules.Scheduling.Application.Queries.GetSessions;
using GymApp.Modules.Scheduling.Application.Queries.GetSessionStats;
using Microsoft.AspNetCore.Http;

namespace GymApp.Tests.Architecture.Wiring;

/// <summary>
/// What the session endpoints let each caller ask for. These rules live in the endpoints
/// themselves, so testing the handlers alone would not notice them going missing.
/// </summary>
public class SessionEndpointAccessTests : BaseTest
{
    private const string StatsRoute = "GET api/v1/scheduling/sessions/stats";

    private static readonly Guid Gym = Guid.NewGuid();
    private static readonly Guid Coach = Guid.NewGuid();
    private static readonly Guid Member = Guid.NewGuid();
    private static readonly Error Stub = new("Test.Stub", "Reached the application layer.");

    private readonly EndpointCaller _endpoints = new(
        GetAssembly("Scheduling", "Presentation"),
        "GetSessionsEndpoint", "GetSessionStatsEndpoint", "ReviewSessionsEndpoint");

    // The list kept the trainerId / memberId a member asked for, so a member could read another
    // member's sessions or a coach's whole client list.
    [Theory]
    [InlineData(true, false)]
    [InlineData(false, true)]
    [InlineData(true, true)]
    [InlineData(false, false)]
    public async Task A_member_gets_only_their_own_sessions_whatever_ids_they_ask_for(bool askForACoach, bool askForAMember)
    {
        GetSessionsQuery? asked = null;
        _endpoints.Sender.Send(Arg.Do<GetSessionsQuery>(q => asked = q), Arg.Any<CancellationToken>())
            .Returns(Result.Failure<PagedResponse<SessionDto>>(Stub));
        var query = $"?gymId={Gym}&page=1&pageSize=20"
            + (askForACoach ? $"&trainerId={Coach}" : "")
            + (askForAMember ? $"&memberId={Guid.NewGuid()}" : "");

        await _endpoints.CallAsync(
            "GET api/v1/scheduling/sessions", Callers.Member(Member), request => request.QueryString = new(query));

        asked.Should().NotBeNull();
        asked!.TrainerId.Should().BeNull();
        asked.MemberId.Should().Be(Member);
    }

    // The stats had no role check at all: a member could read any coach's session counts.
    [Fact]
    public async Task A_member_cannot_read_a_coachs_session_stats()
    {
        var status = await _endpoints.CallAsync(StatsRoute, Callers.Member(Member), AskForTheCoachsStats);

        status.Should().Be(StatusCodes.Status403Forbidden);
        await StatsShouldBeRead(times: 0);
    }

    [Fact]
    public async Task A_coach_cannot_read_another_coachs_session_stats()
    {
        var status = await _endpoints.CallAsync(StatsRoute, Callers.Coach(Guid.NewGuid()), AskForTheCoachsStats);

        status.Should().Be(StatusCodes.Status403Forbidden);
        await StatsShouldBeRead(times: 0);
    }

    [Fact]
    public async Task The_coach_themself_and_gym_staff_can_read_the_session_stats()
    {
        _endpoints.Sender.Send(Arg.Any<GetSessionStatsQuery>(), Arg.Any<CancellationToken>())
            .Returns(Result.Failure<SessionStatsResponse>(Stub));

        await _endpoints.CallAsync(StatsRoute, Callers.Coach(Coach), AskForTheCoachsStats);
        await _endpoints.CallAsync(StatsRoute, Callers.Staff(Gym), AskForTheCoachsStats);

        await StatsShouldBeRead(times: 2);
    }

    // A disputed session that did happen could only be reversed: the desk had no way to close it.
    [Fact]
    public async Task The_desk_has_a_route_that_closes_a_dispute()
    {
        var session = Guid.NewGuid();
        _endpoints.Sender.Send(new RejectSessionDisputeCommand(session, Gym), Arg.Any<CancellationToken>())
            .Returns(Result.Success());

        var status = await _endpoints.CallAsync(
            "POST api/v1/scheduling/sessions/{sessionId:guid}/dispute/reject",
            Callers.Staff(Gym),
            request => request.RouteValues["sessionId"] = session.ToString());

        status.Should().Be(StatusCodes.Status204NoContent);
    }

    private static void AskForTheCoachsStats(HttpRequest request) =>
        request.QueryString = new($"?trainerId={Coach}&gymId={Gym}");

    private Task StatsShouldBeRead(int times) =>
        _endpoints.Sender.Received(times).Send(
            Arg.Is<GetSessionStatsQuery>(q => q.TrainerId == Coach), Arg.Any<CancellationToken>());
}
