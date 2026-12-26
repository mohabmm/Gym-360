using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Infrastructure.FeatureFlags;
using GymApp.Common.Infrastructure.Tenancy.Registry;
using GymApp.Tests.Integration.Abstractions;
using GymApp.Tests.Integration.Pt;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.Tenancy;

/// <summary>
/// What the owner asked to open for First Gym (the diet, and plans the member sees) opens at the
/// next start even where it was switched off before, for that gym only, and once: switching it off
/// again in the dashboard stays.
/// </summary>
public sealed class RequestedFeatureIntegrationTests : BaseIntegrationTest
{
    private static readonly string[] Requested = { FeatureKeys.Nutrition, FeatureKeys.PtPlanAssignment };

    public RequestedFeatureIntegrationTests(IntegrationTestWebAppFactory factory) : base(factory) { }

    [Fact]
    public async Task Opens_for_first_gym_only_and_once()
    {
        var firstGym = await PtTestGym.RegisterAsync(Factory.Services, Guid.NewGuid());
        var otherGym = await PtTestGym.RegisterAsync(Factory.Services, Guid.NewGuid());
        await RenameAsync(firstGym, "First Gym");
        await SwitchOffAsync(firstGym, FeatureKeys.PtPlanAssignment);

        await FeatureFlagSeeder.SeedAsync(Factory.Services);

        (await StatesAsync(firstGym)).Should().Equal(true, true);
        (await StatesAsync(otherGym)).Should().Equal(new[] { false, true }, "another gym keeps its preset");

        await SwitchOffAsync(firstGym, FeatureKeys.Nutrition);
        await FeatureFlagSeeder.SeedAsync(Factory.Services);

        (await StatesAsync(firstGym)).Should().Equal(new[] { false, true }, "the dashboard owns it from now on");
        await RenameAsync(firstGym, "Closed Gym");
    }

    private async Task<List<bool>> StatesAsync(Guid gymId)
    {
        using var scope = Factory.Services.CreateScope();
        var flags = scope.ServiceProvider.GetRequiredService<IFeatureFlagService>();
        var states = new List<bool>();
        foreach (var key in Requested)
            states.Add(await flags.IsEnabledAsync(gymId, key));
        return states;
    }

    private async Task SwitchOffAsync(Guid gymId, string key)
    {
        using var scope = Factory.Services.CreateScope();
        var admin = scope.ServiceProvider.GetRequiredService<IFeatureFlagAdminService>();
        (await admin.SetOverrideAsync(gymId, new FlagOverrideChange(key, false, "test"), new AdminActor(Guid.NewGuid(), "test")))
            .IsSuccess.Should().BeTrue();
    }

    private async Task RenameAsync(Guid gymId, string name)
    {
        using var scope = Factory.Services.CreateScope();
        var registry = scope.ServiceProvider.GetRequiredService<TenantRegistryDbContext>();
        (await registry.Gyms.FirstAsync(g => g.GymId == gymId)).Name = name;
        await registry.SaveChangesAsync();
    }
}
