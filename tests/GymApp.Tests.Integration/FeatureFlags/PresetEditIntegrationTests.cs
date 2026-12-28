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

    // The admin's page of plans: every switch must show what the plan really has.
    [Fact]
    public async Task Each_preset_is_shown_with_its_own_switches_and_the_gyms_on_it()
    {
        async Task<(bool Pt, bool Nutrition, int Gyms)> ShownAsync(string preset)
        {
            var row = (await ReadAsync("presets")).EnumerateArray().Single(p => p.GetProperty("code").GetString() == preset);
            var values = row.GetProperty("values");
            return (values.GetProperty(FeatureKeys.PtPackages).GetBoolean(), values.GetProperty(FeatureKeys.Nutrition).GetBoolean(),
                row.GetProperty("gymCount").GetInt32());
        }

        var (small, full) = (await ShownAsync(Preset), await ShownAsync(FeatureRegistry.BusinessPreset));
        await PtTestGym.RegisterAsync(Factory.Services, Guid.NewGuid(), Preset);

        (await ShownAsync(Preset)).Should().Be((true, false, small.Gyms + 1));
        (await ShownAsync(FeatureRegistry.BusinessPreset)).Should().Be((true, true, full.Gyms));
    }

    [Fact]
    public async Task Taking_a_gyms_exception_back_leaves_its_others_and_other_gyms_alone_and_is_written_down()
    {
        var (gym, other) = (await PtTestGym.RegisterAsync(Factory.Services, Guid.NewGuid(), Preset), await PtTestGym.RegisterAsync(Factory.Services, Guid.NewGuid(), Preset));
        async Task OverrideAsync(Guid at, string key) => (await CreateAdminClient().PutAsJsonAsync(
            $"{Flags}/gyms/{at}/overrides/{key}", new { enabled = true, reason = "Trial" })).EnsureSuccessStatusCode();
        await OverrideAsync(other, FeatureKeys.Nutrition);
        await OverrideAsync(gym, FeatureKeys.Classes);
        await OverrideAsync(gym, FeatureKeys.Nutrition);

        (await CreateAdminClient().DeleteAsync($"{Flags}/gyms/{gym}/overrides/{FeatureKeys.Nutrition}")).EnsureSuccessStatusCode();

        var flags = GetService<IFeatureFlagService>();
        (await flags.IsEnabledAsync(gym, FeatureKeys.Nutrition)).Should().BeFalse();
        (await flags.IsEnabledAsync(gym, FeatureKeys.Classes)).Should().BeTrue();
        (await flags.IsEnabledAsync(other, FeatureKeys.Nutrition)).Should().BeTrue();
        var log = (await ReadAsync($"audit?gymId={gym}")).GetProperty("items").EnumerateArray()
            .Where(e => e.GetProperty("changeType").GetString()!.StartsWith("override"))
            .Select(e => (e.GetProperty("changeType").GetString(), e.GetProperty("featureKey").GetString())).ToList();
        log.Should().Equal(("override_cleared", FeatureKeys.Nutrition), ("override_set", FeatureKeys.Nutrition), ("override_set", FeatureKeys.Classes));
        var nextPage = (await ReadAsync($"audit?gymId={gym}&page=2&pageSize=1")).GetProperty("items");
        nextPage[0].GetProperty("changeType").GetString().Should().Be("override_set");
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
