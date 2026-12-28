using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Scheduling.Application.Queries.GetCoachSessionScope;
using GymApp.Modules.Scheduling.Domain.Errors;

namespace GymApp.Tests.Application.Scheduling;

/// <summary>
/// GET /scheduling/sessions for a coach: own sessions, or one of their own clients' sessions.
/// Before, a coach could list any member's or any other coach's sessions by id.
/// A member only ever lists their own sessions.
/// </summary>
public class GetCoachSessionScopeQueryHandlerTests
{
    private static readonly Guid Gym = Guid.NewGuid();
    private static readonly Guid Coach = Guid.NewGuid();
    private static readonly Guid OtherCoach = Guid.NewGuid();
    private static readonly Guid Client = Guid.NewGuid();
    private static readonly Guid Stranger = Guid.NewGuid();

    private readonly ITrainerAssignmentLookup _assignments = Substitute.For<ITrainerAssignmentLookup>();

    public GetCoachSessionScopeQueryHandlerTests()
    {
        _assignments.IsClientOfTrainerAsync(Coach, Gym, Client, Arg.Any<CancellationToken>()).Returns(true);
        _assignments.GetClientsForTrainerAsync(Coach, Gym, Arg.Any<CancellationToken>()).Returns(new List<Guid> { Client });
    }

    private Task<GymApp.Common.Domain.Result<SessionListScope>> Scope(Guid? trainerId, Guid? memberId) =>
        new GetCoachSessionScopeQueryHandler(_assignments).Handle(
            new GetCoachSessionScopeQuery(Coach, Gym, new SessionListScope(trainerId, memberId)), CancellationToken.None);

    [Fact]
    public async Task Own_clients_sessions_are_listed_as_asked()
    {
        var result = await Scope(trainerId: null, memberId: Client);

        result.IsSuccess.Should().BeTrue();
        result.Value.Should().Be(new SessionListScope(null, Client));
    }

    [Fact]
    public async Task A_client_who_moved_to_another_coach_shows_only_the_sessions_they_had_together()
    {
        _assignments.GetClientsForTrainerAsync(Coach, Gym, Arg.Any<CancellationToken>()).Returns(new List<Guid>());

        var result = await Scope(trainerId: null, memberId: Client);

        result.Value.Should().Be(new SessionListScope(Coach, Client));
    }

    [Fact]
    public async Task Another_coachs_members_sessions_are_refused()
    {
        var result = await Scope(trainerId: null, memberId: Stranger);

        result.IsFailure.Should().BeTrue();
        result.Error.Should().Be(SchedulingErrors.MemberNotYourClient);
    }

    [Fact]
    public async Task Own_sessions_list_stays_as_it_was()
    {
        var result = await Scope(trainerId: Coach, memberId: null);

        result.Value.Should().Be(new SessionListScope(Coach, null));
        await _assignments.DidNotReceiveWithAnyArgs().IsClientOfTrainerAsync(default, default, default);
    }

    [Fact]
    public async Task Another_coachs_sessions_become_the_callers_own()
    {
        var result = await Scope(trainerId: OtherCoach, memberId: null);

        result.Value.TrainerId.Should().Be(Coach);
    }

    [Fact]
    public async Task No_filter_means_the_callers_own_sessions()
    {
        var result = await Scope(trainerId: null, memberId: null);

        result.Value.Should().Be(new SessionListScope(Coach, null));
    }

    [Fact]
    public async Task Another_coach_plus_a_member_is_still_the_callers_own_sessions()
    {
        var result = await Scope(trainerId: OtherCoach, memberId: Stranger);

        result.IsSuccess.Should().BeTrue();
        result.Value.TrainerId.Should().Be(Coach);
    }

    [Fact]
    public void A_member_lists_only_their_own_sessions()
    {
        var scope = SessionListScope.OwnSessionsOfMember(Client);

        scope.Should().Be(new SessionListScope(null, Client));
    }
}
