using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Infrastructure.Tenancy.Registry;
using GymApp.Tests.Integration.Abstractions;
using GymApp.Tests.Integration.Pt;
using Microsoft.EntityFrameworkCore;

namespace GymApp.Tests.Integration.FeatureFlags;

/// <summary>The super admin's feature page: one switch on a preset moves every gym on it, and only those.</summary>
public sealed class PresetEditIntegrationTests : BaseIntegrationTest
{
    private const string Flags = "api/v1/admin/feature-flags";
    private const string Preset = FeatureRegistry.PtModulePreset;
    private const string Feature = FeatureKeys.CoachLeaderboard;

    public PresetEditIntegrationTests(IntegrationTestWebAppFactory factory) : base(factory) { }

    private async Task<int> SwitchAsync(bool on)
    {
        var response = await CreateAdminClient().PutAsJsonAsync(
            $"{Flags}/presets/{Preset}", new { values = new Dictionary<string, bool> { [Feature] = on } });
        response.EnsureSuccessStatusCode();
        return JsonDocument.Parse(await response.Content.ReadAsStringAsync()).RootElement.GetProperty("data").GetProperty("affectedGyms").GetInt32();
    }

    private Task<bool> IsOnAsync(Guid gym) => GetService<IFeatureFlagService>().IsEnabledAsync(gym, Feature);

    private Task<JsonElement> ReadAsync(string url) => PtTestGym.DataAsync(CreateAdminClient(), $"{Flags}/{url}");

    [Fact]
    public async Task Switching_a_feature_on_a_preset_reaches_its_gyms_at_once_and_no_others()
    {
        var onPreset = await PtTestGym.RegisterAsync(Factory.Services, Guid.NewGuid(), Preset);
        var onBusiness = await PtTestGym.RegisterAsync(Factory.Services, Guid.NewGuid(), FeatureRegistry.BusinessPreset);
        await SwitchAsync(false);
        (await IsOnAsync(onPreset)).Should().BeFalse();
        var before = await IsOnAsync(onBusiness);
        try
        {
            (await SwitchAsync(true)).Should().BePositive();
            (await IsOnAsync(onPreset)).Should().BeTrue();
            (await IsOnAsync(onBusiness)).Should().Be(before);
            (await SwitchAsync(true)).Should().Be(0, "nothing changed the second time");

            var logged = (await ReadAsync($"audit?featureKey={Feature}&pageSize=1")).GetProperty("items")[0];
            logged.GetProperty("presetCode").GetString().Should().Be(Preset);
            logged.GetProperty("oldValue").GetString().Should().Be("off (preset)");
            logged.GetProperty("newValue").GetString().Should().Be("on (preset)");
        }
        finally
        {
            await SwitchAsync(false);
        }
        (await IsOnAsync(onPreset)).Should().BeFalse();
    }

    [Fact]
    public async Task The_gym_list_is_searched_by_name_filtered_by_preset_and_cut_in_pages()
    {
        var tag = $"Zed{Guid.NewGuid():N}"[..12];
        foreach (var (name, preset) in new[] { ("C", Preset), ("A", Preset), ("B", FeatureRegistry.BusinessPreset) })
        {
            var gym = await PtTestGym.RegisterAsync(Factory.Services, Guid.NewGuid(), preset);
            await GetService<TenantRegistryDbContext>().Gyms.Where(g => g.GymId == gym)
                .ExecuteUpdateAsync(set => set.SetProperty(g => g.Name, $"{tag} {name}"));
        }
        async Task<(int Total, List<string?> Names)> ListAsync(string more)
        {
            var page = await ReadAsync($"gyms?search={tag.ToLowerInvariant()}{more}");
            return (page.GetProperty("totalCount").GetInt32(), page.GetProperty("items").EnumerateArray()
                .Select(g => g.GetProperty("name").GetString()![^1..]).ToList<string?>());
        }

        (await ListAsync("")).Names.Should().Equal("A", "B", "C");
        (await ListAsync($"&preset={Preset}")).Names.Should().Equal("A", "C");
        var second = await ListAsync("&page=2&pageSize=2");
        second.Names.Should().Equal("C");
        second.Total.Should().Be(3);
    }
}
