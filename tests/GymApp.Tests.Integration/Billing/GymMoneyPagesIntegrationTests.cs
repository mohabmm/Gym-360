using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Application.Time;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Domain.ValueObjects;
using GymApp.Modules.Billing.Infrastructure.Data;
using GymApp.Tests.Integration.Abstractions;
using GymApp.Tests.Integration.Pt;

namespace GymApp.Tests.Integration.Billing;

/// <summary>The money the desk and the owner read: one member's account, the gym's income, and the memberships it sells.</summary>
public sealed class GymMoneyPagesIntegrationTests : BaseIntegrationTest
{
    private readonly Guid _member = Guid.NewGuid();
    private Guid _gym;
    private HttpClient _desk = null!;
    private HttpClient _owner = null!;

    public GymMoneyPagesIntegrationTests(IntegrationTestWebAppFactory factory) : base(factory) { }

    public override async Task InitializeAsync()
    {
        _gym = await PtTestGym.RegisterAsync(Factory.Services, _member, FeatureRegistry.BusinessPreset);
        _desk = CreateStaffClient(gymId: _gym);
        _owner = CreateGymOwnerClient(gymId: _gym);
        foreach (var client in new[] { _desk, _owner })
            client.DefaultRequestHeaders.Add("X-Gym-Id", _gym.ToString());
    }

    private Payment Paid(decimal amount, DateTime? at = null, SessionPackage? forPackage = null) => Payment.Create(new PaymentDetails
    {
        GymId = _gym,
        MemberId = _member,
        Amount = Money.Create(amount),
        PaymentMethod = PaymentMethod.Cash,
        Purpose = forPackage is null ? PaymentPurpose.Membership : PaymentPurpose.SessionPackage,
        ReferenceId = forPackage?.Id,
        ReceiptNumber = $"RCP-{Guid.NewGuid():N}"[..20],
        RecordedBy = Guid.NewGuid(),
        PaidAt = at,
    });

    private static Payment Cancelled(Payment payment)
    {
        payment.Void("typed twice");
        return payment;
    }

    private SessionPackage Package(int remaining, Guid? coach = null) => SessionPackage.Create(new SessionPackageDetails
    {
        GymId = _gym,
        TrainerId = coach ?? Guid.NewGuid(),
        MemberId = _member,
        TemplateId = Guid.NewGuid(),
        Name = "12 Sessions",
        TotalSessions = 12,
        RemainingSessions = remaining,
        PricePerSession = Money.Create(100m),
        TotalPrice = Money.Create(1200m),
        AssignedBy = Guid.NewGuid(),
    });

    private async Task SaveAsync(params object[] records)
    {
        var billing = GetService<BillingDbContext>();
        billing.AddRange(records);
        await billing.SaveChangesAsync();
    }

    private Task<JsonElement> ReadAsync(string url) => PtTestGym.DataAsync(_desk, $"api/v1/billing/{url}");

    /// <summary>What the gym earns is for its owner and manager, not for the desk.</summary>
    private Task<JsonElement> IncomeAsync(string url) => PtTestGym.DataAsync(_owner, $"api/v1/billing/revenue{url}");

    [Fact]
    public async Task A_members_account_counts_what_was_paid_and_the_sessions_still_left()
    {
        await SaveAsync(Paid(700m), Paid(300m), Cancelled(Paid(5000m)), Package(remaining: 5), Package(remaining: 2), Package(remaining: 0));

        var account = await ReadAsync($"members/{_member}/balance");

        account.GetProperty("totalPaid").GetDecimal().Should().Be(1000m);
        account.GetProperty("totalVoided").GetDecimal().Should().Be(5000m);
        account.GetProperty("netBalance").GetDecimal().Should().Be(1000m);
        account.GetProperty("activePackageCount").GetInt32().Should().Be(2);
        account.GetProperty("totalRemainingSessions").GetInt32().Should().Be(7);
    }

    [Fact]
    public async Task A_members_payments_are_theirs_only_newest_first_and_no_member_can_open_them()
    {
        var now = DateTime.UtcNow;
        await SaveAsync(Paid(1m, now.AddDays(-9)), Paid(3m, now), Paid(2m, now.AddDays(-5)));

        (await ReadAsync($"members/{_member}/payments")).EnumerateArray()
            .Select(p => p.GetProperty("amount").GetDecimal()).Should().Equal(3m, 2m, 1m);
        (await ReadAsync($"members/{Guid.NewGuid()}/payments")).GetArrayLength().Should().Be(0);
        (await CreateTraineeClient(Guid.NewGuid(), _gym).GetAsync($"api/v1/billing/members/{_member}/payments?gymId={_gym}"))
            .StatusCode.Should().Be(HttpStatusCode.Forbidden);
    }

    [Fact]
    public async Task Income_counts_the_first_and_last_moment_of_the_days_asked_for_and_no_cancelled_payment()
    {
        var (first, last) = (new DateOnly(2026, 3, 1), new DateOnly(2026, 3, 31));
        await SaveAsync(
            Paid(1m, GymCalendar.StartOfDayUtc(first)),
            Paid(10m, GymCalendar.EndOfDayUtc(last).AddSeconds(-1)),
            Paid(100m, GymCalendar.StartOfDayUtc(first).AddSeconds(-1)),
            Paid(1000m, GymCalendar.StartOfDayUtc(last.AddDays(1))),
            Cancelled(Paid(10000m, GymCalendar.StartOfDayUtc(first).AddDays(3))));

        (await IncomeAsync("?from=2026-03-01&to=2026-03-31")).GetProperty("totalRevenue").GetDecimal().Should().Be(11m);
    }

    [Fact]
    public async Task Income_per_coach_adds_up_the_packages_sold_with_that_coach()
    {
        var (coach, otherCoach) = (Guid.NewGuid(), Guid.NewGuid());
        var (one, two, third) = (Package(12, coach), Package(12, coach), Package(12, otherCoach));
        await SaveAsync(one, two, third);
        await SaveAsync(Paid(1200m, forPackage: one), Paid(800m, forPackage: two), Paid(50m, forPackage: third), Cancelled(Paid(9m, forPackage: one)), Paid(7m));

        var perCoach = (await IncomeAsync("/by-trainer")).EnumerateArray()
            .ToDictionary(r => r.GetProperty("trainerId").GetGuid(), r => r.GetProperty("totalRevenue").GetDecimal());

        perCoach.Should().BeEquivalentTo(new Dictionary<Guid, decimal> { [coach] = 2000m, [otherCoach] = 50m });
    }

    [Fact]
    public async Task The_owner_adds_changes_and_switches_off_a_membership()
    {
        var created = await _owner.PostAsJsonAsync("api/v1/billing/plans", new
        {
            gymId = _gym, name = "شهر", durationDays = 30, price = 900m, features = new[] { "Sauna", "Pool" },
        });
        created.StatusCode.Should().Be(HttpStatusCode.Created, await created.Content.ReadAsStringAsync());

        var membership = (await ReadAsync("plans")).EnumerateArray().Single();
        membership.GetProperty("name").GetString().Should().Be("شهر");
        membership.GetProperty("price").GetDecimal().Should().Be(900m);
        membership.GetProperty("features").EnumerateArray().Select(f => f.GetString()).Should().Equal("Sauna", "Pool");
        var url = $"api/v1/billing/plans/{membership.GetProperty("id").GetGuid()}";

        (await _owner.PutAsJsonAsync(url, new { price = 950m, isActive = false, features = new[] { "Sauna" } })).EnsureSuccessStatusCode();
        var changed = (await ReadAsync("plans")).EnumerateArray().Single();
        changed.GetProperty("price").GetDecimal().Should().Be(950m);
        changed.GetProperty("durationDays").GetInt32().Should().Be(30, "what was not sent stays");
        changed.GetProperty("isActive").GetBoolean().Should().BeFalse();
        changed.GetProperty("features").EnumerateArray().Select(f => f.GetString()).Should().Equal("Sauna");

        (await _owner.PutAsJsonAsync(url, new { isActive = true })).EnsureSuccessStatusCode();
        (await ReadAsync("plans"))[0].GetProperty("isActive").GetBoolean().Should().BeTrue();
    }

    [Theory]
    [InlineData("", 30, 900)]
    [InlineData("Month", 0, 900)]
    [InlineData("Month", 30, -1)]
    public async Task A_membership_without_a_name_a_length_or_with_a_minus_price_is_refused(string name, int days, int price)
    {
        var response = await CreateGymOwnerClient(gymId: _gym).PostAsJsonAsync(
            "api/v1/billing/plans", new { gymId = _gym, name, durationDays = days, price });

        response.StatusCode.Should().Be(HttpStatusCode.BadRequest);
        (await ReadAsync("plans")).GetArrayLength().Should().Be(0);
    }

    [Theory]
    [InlineData("members/{0}/balance")]
    [InlineData("members/{0}/payments")]
    [InlineData("plans")]
    [InlineData("revenue")]
    public async Task A_page_asked_for_without_naming_the_gym_says_so(string url)
    {
        var response = await CreateGymOwnerClient(gymId: _gym).GetAsync($"api/v1/billing/{string.Format(url, _member)}");

        response.StatusCode.Should().Be(HttpStatusCode.BadRequest);
        (await response.Content.ReadAsStringAsync()).Should().Contain("GYM_CONTEXT_REQUIRED");
    }
}
