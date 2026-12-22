using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Gyms.Application.Queries.IsTrainerClient;

namespace GymApp.Tests.Application.Gyms;

/// <summary>
/// The check behind a coach's access to a member's card, notes and intake form
/// (/gyms/{gymId}/members/{memberId}…): own client yes, another coach's member no.
/// </summary>
public class IsTrainerClientQueryHandlerTests
{
    private readonly ITrainerAssignmentLookup _assignments = Substitute.For<ITrainerAssignmentLookup>();
    private readonly Guid _gymId = Guid.NewGuid();
    private readonly Guid _coach = Guid.NewGuid();
    private readonly Guid _otherCoach = Guid.NewGuid();
    private readonly Guid _member = Guid.NewGuid();

    public IsTrainerClientQueryHandlerTests()
    {
        // The member has a package with _coach only.
        _assignments.IsClientOfTrainerAsync(_coach, _gymId, _member, Arg.Any<CancellationToken>()).Returns(true);
    }

    private Task<GymApp.Common.Domain.Result<bool>> Ask(Guid trainerId, Guid gymId) =>
        new IsTrainerClientQueryHandler(_assignments).Handle(
            new IsTrainerClientQuery(gymId, trainerId, _member), CancellationToken.None);

    [Fact]
    public async Task Coach_of_the_member_is_allowed()
    {
        var result = await Ask(_coach, _gymId);

        result.IsSuccess.Should().BeTrue();
        result.Value.Should().BeTrue();
    }

    [Fact]
    public async Task Another_coach_of_the_gym_is_refused()
    {
        var result = await Ask(_otherCoach, _gymId);

        result.IsSuccess.Should().BeTrue();
        result.Value.Should().BeFalse();
    }

    [Fact]
    public async Task The_package_must_be_in_the_same_gym()
    {
        var result = await Ask(_coach, Guid.NewGuid());

        result.Value.Should().BeFalse();
    }
}
