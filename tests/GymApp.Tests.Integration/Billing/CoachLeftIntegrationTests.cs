using GymApp.Tests.Integration.Abstractions;

namespace GymApp.Tests.Integration.Billing;

/// <summary>
/// The coach left the gym with a member's paid sessions unused, and the desk gives her a new coach:
/// what she paid for goes with her, and what the old coach already gave stays his.
/// </summary>
public sealed class CoachLeftIntegrationTests : DeskSalesTest
{
    private readonly Guid _newCoach = Guid.NewGuid();
    private Guid _bought;

    public CoachLeftIntegrationTests(IntegrationTestWebAppFactory factory) : base(factory) { }

    public override async Task InitializeAsync()
    {
        await base.InitializeAsync();
        await Desk.CreateAsync("api/v1/billing/payments", SessionsPayment(Coach));
        _bought = (await PackagesAsync()).Single().GetProperty("id").GetGuid();
        await EditPackageAsync(_bought, package => { package.UseSession(Guid.NewGuid()); package.UseSession(Guid.NewGuid()); });
    }

    private async Task LeavesAndSheIsSoldToTheNewCoachAsync()
    {
        await CoachLeavesAsync();
        await Desk.CreateAsync("api/v1/billing/packages/quick-assign", new
        {
            gymId = GymId, memberId = Member, trainerId = _newCoach, sessionCount = 4, totalPrice = 800m, paymentMethod = "Cash",
        });
    }

    [Fact]
    public async Task The_new_coach_and_the_member_see_the_same_number_of_sessions_left()
    {
        await LeavesAndSheIsSoldToTheNewCoachAsync();

        var coach = InTheGym(CreateTrainerClient(_newCoach, GymId));
        var member = InTheGym(CreateTraineeClient(Member, GymId));
        (await coach.ReadAsync("api/v1/billing/packages/my-clients")).Column<int>("remainingSessions").Sum().Should().Be(10);
        (await member.ReadAsync("api/v1/billing/me/packages")).GetProperty("items").Column<int>("remainingSessions").Sum().Should().Be(10);
    }

    // The app locked the sale to the coach who had left, and the server refused it: a dead end.
    [Fact]
    public async Task The_desk_is_told_that_the_members_coach_left()
    {
        (await PackagesAsync()).Single().GetProperty("coachLeft").GetBoolean().Should().BeFalse();

        await CoachLeavesAsync();

        (await PackagesAsync()).Single().GetProperty("coachLeft").GetBoolean().Should().BeTrue();
    }

    [Fact]
    public async Task What_the_old_coach_sold_and_gave_stays_his_in_the_owners_reports()
    {
        await LeavesAndSheIsSoldToTheNewCoachAsync();
        await EditPackageAsync(_bought, package => package.UseSession(Guid.NewGuid()));

        var sales = (await Owner.ReadAsync("api/v1/billing/revenue/by-trainer")).EnumerateArray()
            .ToDictionary(row => row.GetProperty("trainerId").GetGuid(), row => row.GetProperty("totalRevenue").GetDecimal());
        sales.Should().BeEquivalentTo(new Dictionary<Guid, decimal> { [Coach] = 1200m, [_newCoach] = 800m });

        var coaches = (await Owner.ReadAsync("api/v1/billing/pt-dashboard")).GetProperty("coaches").EnumerateArray()
            .ToDictionary(row => row.GetProperty("trainerId").GetGuid(), row => row.GetProperty("sessionsLogged").GetInt32());
        coaches.Should().BeEquivalentTo(new Dictionary<Guid, int> { [Coach] = 2, [_newCoach] = 1 });
    }

    [Fact]
    public async Task Sessions_stay_with_a_coach_who_is_still_in_the_gym()
    {
        (await Desk.PostAsync("api/v1/billing/packages/quick-assign", new { gymId = GymId, memberId = Member, trainerId = _newCoach, sessionCount = 4 })
            .ErrorCodeAsync()).Should().Be("Billing.Coach.AlreadyExists");

        (await PackagesAsync()).Single().GetProperty("trainerId").GetGuid().Should().Be(Coach);
    }
}
