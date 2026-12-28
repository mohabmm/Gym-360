using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Shared;
using GymApp.Tests.Integration.Abstractions;

namespace GymApp.Tests.Integration.Identity;

/// <summary>
/// An old sheet names people by the number on their card, and coaches by their phone. The wrong person
/// here means someone else's sessions and money.
/// </summary>
public sealed class FindByNumberInTheGymTests : BaseIntegrationTest
{
    private readonly Guid _gym = Guid.NewGuid();

    public FindByNumberInTheGymTests(IntegrationTestWebAppFactory factory)
        : base(factory) { }

    private Task<User> JoinsAsync(Guid gym, UserRole role = UserRole.Trainer, string? card = null) =>
        AccountSeed.CreateAsync(Factory.Services, role, person => person.LinkToGym(new() { GymId = gym, Role = role, MemberNumber = card }).IsSuccess.Should().BeTrue());

    private Task<Guid?> FindAsync(string typed, Guid? gym = null) =>
        GetService<IGymMemberLookup>().GetUserIdByMemberNumberAsync(gym ?? _gym, typed);

    [Fact]
    public async Task A_coach_is_found_by_their_phone_only_in_the_gym_they_work_at()
    {
        var coach = await JoinsAsync(_gym);
        await JoinsAsync(_gym);
        var elsewhere = await JoinsAsync(Guid.NewGuid());

        (await FindAsync(coach.PhoneNumber!.Value)).Should().Be(coach.Id);
        (await FindAsync(elsewhere.PhoneNumber!.Value)).Should().BeNull("they work at another gym");
    }

    [Fact]
    public async Task A_member_is_found_by_the_number_on_their_card_and_not_by_their_phone()
    {
        var member = await JoinsAsync(_gym, UserRole.Trainee, "M-0007");
        var nextDoor = Guid.NewGuid();
        var sameNumber = await JoinsAsync(nextDoor, UserRole.Trainee, "M-0007");

        (await FindAsync("M-0007")).Should().Be(member.Id);
        (await FindAsync("M-0007", nextDoor)).Should().Be(sameNumber.Id);
        (await FindAsync(member.PhoneNumber!.Value)).Should().BeNull();
    }
}
