using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.ValueObjects;
using GymApp.Modules.Billing.Infrastructure.Data;
using GymApp.Modules.Scheduling.IntegrationEvents;
using GymApp.Tests.Integration.Abstractions;
using GymApp.Tests.Integration.Pt;
using MediatR;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.Billing;

/// <summary>
/// What the desk decides about money, and what everyone then sees: a payment typed by mistake is
/// cancelled, a request to buy is closed, and a session is taken from the right package and paid to
/// the right coach.
/// </summary>
public sealed class DeskMoneyDecisionsIntegrationTests : BaseIntegrationTest
{
    private readonly Guid _member = Guid.NewGuid();
    private readonly Guid _coach = Guid.NewGuid();
    private Guid _gym;

    public DeskMoneyDecisionsIntegrationTests(IntegrationTestWebAppFactory factory) : base(factory) { }

    public override async Task InitializeAsync() =>
        _gym = await PtTestGym.RegisterAsync(Factory.Services, _member, FeatureRegistry.BusinessPreset);

    private HttpClient InGym(HttpClient client)
    {
        client.DefaultRequestHeaders.Add("X-Gym-Id", _gym.ToString());
        return client;
    }

    private HttpClient Desk => InGym(CreateStaffClient(gymId: _gym));

    private HttpClient Owner => InGym(CreateGymOwnerClient(gymId: _gym));

    private HttpClient MemberPhone(Guid member) => InGym(CreateTraineeClient(member, _gym));

    /// <summary>A package of this member with this coach; the later the day, the newer it is.</summary>
    private async Task<Guid> SellAsync(int day, int sessions = 10, bool free = false, Guid? to = null)
    {
        using var scope = Factory.Services.CreateScope();
        var billing = scope.ServiceProvider.GetRequiredService<BillingDbContext>();
        var package = SessionPackage.Create(new SessionPackageDetails
        {
            GymId = _gym, TrainerId = _coach, MemberId = to ?? _member, TemplateId = Guid.NewGuid(), Name = "Private", TotalSessions = sessions,
            PricePerSession = Money.Create(100m), TotalPrice = Money.Create(100m * sessions), AssignedBy = Guid.NewGuid(), IsTrial = free,
        });
        billing.Add(package).Property(p => p.CreatedAt).CurrentValue = DateTime.UtcNow.AddDays(day - 30);
        await billing.SaveChangesAsync();
        return package.Id;
    }

    private async Task TrainAsync(Guid coach, Guid? member = null)
    {
        using var scope = Factory.Services.CreateScope();
        await scope.ServiceProvider.GetRequiredService<IPublisher>()
            .Publish(new SessionCompletedIntegrationEvent(Guid.NewGuid(), coach, member ?? _member, _gym));
    }

    private async Task<Dictionary<Guid, int>> SessionsLeftAsync() =>
        (await Desk.GetDataAsync("api/v1/billing/packages")).EnumerateArray()
        .ToDictionary(p => p.GetProperty("id").GetGuid(), p => p.GetProperty("remainingSessions").GetInt32());

    [Fact]
    public async Task A_payment_typed_by_mistake_is_cancelled_once_leaves_the_income_and_the_member_sees_why()
    {
        async Task PayAsync(decimal amount) => await Desk.PostAsync("api/v1/billing/payments",
            new { gymId = _gym, memberId = _member, amount, paymentMethod = "Cash", purpose = "Membership" }).ShouldBeAsync(HttpStatusCode.Created);
        Task<JsonElement> MineAsync() => MemberPhone(_member).GetDataAsync("api/v1/billing/me/payments");
        await PayAsync(900m);
        await PayAsync(9000m);
        var mistake = (await MineAsync()).GetProperty("items").EnumerateArray()
            .Single(p => p.GetProperty("amount").GetProperty("amount").GetDecimal() == 9000m).GetProperty("id").GetGuid();
        var cancel = $"api/v1/billing/payments/{mistake}/void";

        await Desk.PostAsync(cancel, new { reason = "One zero too many" }).ShouldBeAsync(HttpStatusCode.NoContent);

        var cancelled = (await MineAsync()).GetProperty("items").EnumerateArray().Single(p => p.GetProperty("status").GetString() == "Voided");
        cancelled.GetProperty("id").GetGuid().Should().Be(mistake);
        cancelled.GetProperty("voidReason").GetString().Should().Be("One zero too many");
        (await Owner.GetDataAsync("api/v1/billing/revenue")).GetProperty("totalRevenue").GetDecimal().Should().Be(900m);
        (await Desk.PostAsync(cancel, new { reason = "again" })).IsSuccessStatusCode.Should().BeFalse("it is cancelled already");
        await Desk.PostAsync($"api/v1/billing/payments/{Guid.NewGuid()}/void", new { reason = "x" }).ShouldBeAsync(HttpStatusCode.NotFound);
    }

    [Fact]
    public async Task A_request_to_buy_is_the_members_own_until_the_desk_closes_it()
    {
        var other = Guid.NewGuid();
        var package = await SellAsync(day: 1, sessions: 1);
        await SellAsync(day: 1, to: other);
        await TrainAsync(_coach);
        async Task<bool> WaitsAsync(Guid member) =>
            (await MemberPhone(member).GetDataAsync("api/v1/billing/package-interest/mine")).GetProperty("pending").GetBoolean();
        var request = (await (await MemberPhone(_member).PostAsync("api/v1/billing/package-interest", new { sourcePackageId = package })).DataAsync())
            .GetProperty("interestId").GetGuid();
        (await WaitsAsync(_member)).Should().BeTrue();
        (await WaitsAsync(other)).Should().BeFalse("their app would say a request they never made was sent");

        await Desk.PostAsync($"api/v1/billing/package-interest/{Guid.NewGuid()}/dismiss", new { }).ShouldBeAsync(HttpStatusCode.NotFound);
        (await WaitsAsync(_member)).Should().BeTrue();
        await Desk.PostAsync($"api/v1/billing/package-interest/{request}/dismiss", new { }).ShouldBeAsync(HttpStatusCode.OK);

        (await WaitsAsync(_member)).Should().BeFalse("they can ask again");
        (await Desk.GetDataAsync("api/v1/billing/package-interest?state=pending")).GetArrayLength().Should().Be(0);
    }

    [Fact]
    public async Task A_session_comes_off_the_free_ones_first_then_off_the_package_bought_first()
    {
        var other = Guid.NewGuid();
        await PtTestGym.AddMemberAsync(Factory.Services, _gym, other);
        var (someoneElses, bought, renewed) = (await SellAsync(day: 1, to: other), await SellAsync(day: 5), await SellAsync(day: 9));
        var free = await SellAsync(day: 12, sessions: 1, free: true);

        await TrainAsync(_coach);
        (await SessionsLeftAsync()).Should().BeEquivalentTo(
            new Dictionary<Guid, int> { [free] = 0, [bought] = 10, [renewed] = 10, [someoneElses] = 10 });

        await TrainAsync(_coach);
        (await SessionsLeftAsync()).Should().BeEquivalentTo(
            new Dictionary<Guid, int> { [free] = 0, [bought] = 9, [renewed] = 10, [someoneElses] = 10 });
    }

    [Fact]
    public async Task The_owner_reads_how_many_free_trials_turned_into_sales_and_how_many_are_running()
    {
        var (bought, thinking, stillTrying) = (Guid.NewGuid(), Guid.NewGuid(), Guid.NewGuid());
        async Task<JsonElement> TotalsAsync() => (await Owner.GetDataAsync("api/v1/billing/pt-dashboard")).GetProperty("totals");
        (await TotalsAsync()).GetProperty("conversionRate").GetDecimal().Should().Be(0m, "nobody finished a trial yet");
        foreach (var member in new[] { _member, bought, thinking })
        {
            await SellAsync(day: 20, sessions: 1, free: true, to: member);
            await TrainAsync(_coach, member);
        }
        await SellAsync(day: 20, free: true, to: stillTrying);
        await SellAsync(day: 30, to: bought);

        var totals = await TotalsAsync();

        totals.GetProperty("trialsFinished").GetInt32().Should().Be(3);
        totals.GetProperty("trialsConverted").GetInt32().Should().Be(1);
        totals.GetProperty("conversionRate").GetDecimal().Should().Be(33.3m);
        totals.GetProperty("activeTrials").GetInt32().Should().Be(1);
    }

    [Fact]
    public async Task Each_coach_is_paid_their_own_rate_for_the_session_and_one_without_a_rate_nothing()
    {
        var (cheaper, noRate) = (Guid.NewGuid(), Guid.NewGuid());
        foreach (var (coach, rate) in new[] { (cheaper, 80m), (_coach, 150m) })
            (await Owner.PutAsJsonAsync($"api/v1/gyms/{_gym}/trainers/{coach}/rate", new { ratePerSession = rate })).EnsureSuccessStatusCode();
        async Task<decimal> EarnedAsync(Guid coach) =>
            (await InGym(CreateTrainerClient(coach, _gym)).GetDataAsync($"api/v1/billing/trainers/{coach}/earnings")).GetProperty("totalEarningsEgp").GetDecimal();

        foreach (var coach in new[] { _coach, cheaper, noRate, _coach })
            await TrainAsync(coach);

        (await EarnedAsync(_coach)).Should().Be(300m);
        (await EarnedAsync(cheaper)).Should().Be(80m);
        (await EarnedAsync(noRate)).Should().Be(0m);
    }
}
