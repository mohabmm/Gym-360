using System.Net;
using GymApp.Api.Seed;
using GymApp.Common.Infrastructure.Tenancy.Registry;
using GymApp.Modules.Identity.Infrastructure.Seed;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.HardTenancy;

/// <summary>The demo people and gym a server may be started with, next to real gyms.</summary>
public sealed class DemoDataTests : HardTenancyTest
{
    public DemoDataTests(HardTenancyWebAppFactory factory) : base(factory) { }

    [Fact]
    public async Task Starting_with_demo_data_never_takes_a_gym_from_its_owner()
    {
        var owner = Guid.NewGuid();
        var gym = await OpenGymAsync(ownerUserId: owner);
        using var scope = Factory.ScopeFor(gym);
        await IdentityDevSeeder.SeedAsync(scope.ServiceProvider, $"Aa1{Guid.NewGuid():N}");

        await DemoGymSeeder.SeedAsync(scope.ServiceProvider);

        var registry = scope.ServiceProvider.GetRequiredService<TenantRegistryDbContext>();
        (await registry.Gyms.AsNoTracking().SingleAsync(g => g.GymId == gym.GymId)).OwnerId.Should().Be(gym.OwnerId);
        (await OwnerClient(owner).GetAsync($"api/v1/gyms/{gym.GymId}/members?page=1&pageSize=20")).StatusCode.Should().Be(HttpStatusCode.OK);
    }
}
