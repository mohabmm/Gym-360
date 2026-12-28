using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Common.Application.Tenancy;
using GymApp.Modules.Gyms.Domain.ValueObjects;
using GymApp.Modules.Gyms.Infrastructure.Data;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Scheduling.Domain.Entities;
using GymApp.Modules.Scheduling.Domain.Enums;
using GymApp.Modules.Scheduling.Domain.ValueObjects;
using GymApp.Modules.Scheduling.Infrastructure.Persistence;
using GymApp.Tests.Integration.Abstractions;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.HardTenancy;

/// <summary>An owner's one page over all their gyms: members, money and sessions of the last 30 days.</summary>
public sealed class OwnerDashboardTests : HardTenancyTest
{
    private readonly Guid _owner = Guid.NewGuid();

    public OwnerDashboardTests(HardTenancyWebAppFactory factory) : base(factory) { }

    private async Task<JsonElement> DashboardAsync()
    {
        var response = await OwnerClient(Guid.NewGuid(), _owner).GetAsync($"api/v1/owners/{_owner}/dashboard");
        response.EnsureSuccessStatusCode();
        return JsonDocument.Parse(await response.Content.ReadAsStringAsync()).RootElement.Clone();
    }

    private static Session LoggedSession(GymRegistration gym, int daysAgo) => Session.LogCompleted(
        new SessionParticipants(gym.GymId, Guid.NewGuid(), Guid.NewGuid()), At(daysAgo), notes: null);

    private static SessionSchedule At(int daysAgo) =>
        new(DateOnly.FromDateTime(DateTime.UtcNow).AddDays(-daysAgo), new TimeOnly(10, 0), 60);

    private async Task SaveSessionsAsync(GymRegistration gym, params Session[] sessions)
    {
        using var scope = Factory.ScopeFor(gym);
        var scheduling = scope.ServiceProvider.GetRequiredService<SchedulingDbContext>();
        scheduling.Sessions.AddRange(sessions);
        await scheduling.SaveChangesAsync();
    }

    private async Task AddPeopleAsync(GymRegistration gym, int members, int coaches)
    {
        using var scope = Factory.ScopeFor(gym);
        var gyms = scope.ServiceProvider.GetRequiredService<GymsDbContext>();
        var row = await gyms.Gyms.SingleAsync(g => g.Id == gym.GymId);
        for (var i = 0; i < members; i++)
            row.AddMember(new MemberId(Guid.NewGuid()));
        for (var i = 0; i < coaches; i++)
            row.AddTrainer(new TrainerId(Guid.NewGuid()));
        await gyms.SaveChangesAsync();
    }

    [Fact]
    public async Task The_owner_sees_each_gyms_last_30_days_and_their_total()
    {
        var (first, second) = (await OpenGymAsync("O'Hara Gym", _owner), await OpenGymAsync("Second", _owner));
        await OpenGymAsync("Someone else's");
        await Factory.SaveAsync(first, BillingRecords.Payment(first, 700m), BillingRecords.Payment(first, 300m));
        await Factory.SaveAsync(second, BillingRecords.Payment(second, 50m));
        await Factory.SaveAsync(second, BillingRecords.Payment(second, 9000m, DateTime.UtcNow.AddDays(-40)));
        await SaveSessionsAsync(first, LoggedSession(first, 1), LoggedSession(first, 2), LoggedSession(first, 40));
        await SaveSessionsAsync(second, LoggedSession(second, 1));
        await AddPeopleAsync(first, members: 3, coaches: 2);
        await AddPeopleAsync(second, members: 1, coaches: 1);

        var dashboard = await DashboardAsync();

        dashboard.GetProperty("totalGyms").GetInt32().Should().Be(2);
        dashboard.GetProperty("totalRevenueLast30Days").GetDecimal().Should().Be(1050m);
        dashboard.GetProperty("totalSessionsLast30Days").GetInt32().Should().Be(3);
        dashboard.GetProperty("totalActiveMembers").GetInt32().Should().Be(4);
        dashboard.GetProperty("totalTrainers").GetInt32().Should().Be(3);
        var gyms = dashboard.GetProperty("byGym").EnumerateArray().ToList();
        gyms.Select(g => g.GetProperty("gymName").GetString()).Should().Equal("O'Hara Gym", "Second");
        gyms.Select(g => g.GetProperty("revenueLast30Days").GetDecimal()).Should().Equal(1000m, 50m);
    }

    [Fact]
    public async Task Money_that_was_cancelled_and_sessions_that_did_not_happen_are_not_counted()
    {
        var gym = await OpenGymAsync(ownerUserId: _owner);
        var cancelled = BillingRecords.Payment(gym, 5000m);
        cancelled.Void("wrong amount");
        await Factory.SaveAsync(gym, BillingRecords.Payment(gym, 700m), cancelled);
        var member = Guid.NewGuid();
        var reversed = Session.LogCompleted(new SessionParticipants(gym.GymId, Guid.NewGuid(), member), At(1), notes: null);
        reversed.DisputeByMember(new MemberResponse(member, DateTime.UtcNow, "I was not there")).IsSuccess.Should().BeTrue();
        reversed.ReverseDisputed().IsSuccess.Should().BeTrue();
        var nextWeek = Session.Create(
            new SessionParticipants(gym.GymId, Guid.NewGuid(), Guid.NewGuid()), At(-7), SessionType.PersonalTraining);
        await SaveSessionsAsync(gym, LoggedSession(gym, 1), reversed, nextWeek);

        var dashboard = await DashboardAsync();

        dashboard.GetProperty("totalRevenueLast30Days").GetDecimal().Should().Be(700m);
        dashboard.GetProperty("totalSessionsLast30Days").GetInt32().Should().Be(1);
    }

    [Fact]
    public async Task One_gym_in_trouble_does_not_turn_the_other_gyms_money_into_zero()
    {
        var (broken, healthy) = (await OpenGymAsync("Broken", _owner), await OpenGymAsync("Healthy", _owner));
        await Factory.SaveAsync(healthy, BillingRecords.Payment(healthy, 700m));

        await using (await BrokenTable.TakeAsync(SqlAsync, $"{broken.SchemaPrefix}_billing", "payments"))
            (await DashboardAsync()).GetProperty("totalRevenueLast30Days").GetDecimal().Should().Be(700m);
        await Factory.SaveAsync(broken, BillingRecords.Payment(broken, 100m));

        (await DashboardAsync()).GetProperty("totalRevenueLast30Days").GetDecimal()
            .Should().Be(800m, "a page with a gym missing is not kept for the next five minutes");
    }

    [Fact]
    public async Task Another_owner_cannot_open_the_page() =>
        (await OwnerClient(Guid.NewGuid(), Guid.NewGuid()).GetAsync($"api/v1/owners/{_owner}/dashboard"))
            .StatusCode.Should().Be(System.Net.HttpStatusCode.Forbidden);

    // The list an owner picks from, and the platform's search, read a copy of the name.
    [Fact]
    public async Task A_gym_that_changes_its_name_is_listed_and_found_by_the_new_one()
    {
        var owner = (await AccountSeed.CreateAsync(Factory.Services, UserRole.GymOwner)).Id;
        var gym = await OpenGymAsync("Opening Soon", owner);
        await RunJobAsync("ProcessOutboxMessagesJob");
        var newName = $"First Gym {Guid.NewGuid():N}";

        await DataAsync(await OwnerClient(owner).PutAsJsonAsync($"api/v1/gyms/{gym.GymId}", new { name = newName }));

        var me = await GetDataAsync(OwnerClient(owner), "api/v1/identity/me");
        me.GetProperty("ownedGyms").EnumerateArray().Select(g => g.GetProperty("name").GetString()).Should().Equal(newName);
        var found = await GetDataAsync(AdminClient(), $"api/v1/gyms?name={newName}");
        found.GetProperty("items").EnumerateArray().Select(g => g.GetProperty("name").GetString()).Should().Equal(newName);
    }
}
