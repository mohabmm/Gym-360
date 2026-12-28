using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Tests.Integration.Abstractions;

namespace GymApp.Tests.Integration.Billing;

/// <summary>The plans we sell to gyms, edited in the admin panel, and the extras one gym gets on top of its plan.</summary>
public sealed class PlanCatalogIntegrationTests : BaseIntegrationTest
{
    private const string Plans = "api/v1/admin/plans";

    private readonly HttpClient _admin;

    public PlanCatalogIntegrationTests(IntegrationTestWebAppFactory factory) : base(factory) => _admin = CreateAdminClient();

    /// <summary>What the panel shows of a plan, as one line per field.</summary>
    private static readonly string[] Shown =
        ["name", "description", "monthlyPriceEgp", "annualPriceEgp", "memberLimit", "trainerLimit", "staffLimit", "isPublic", "isActive", "sortOrder"];

    private async Task<Dictionary<string, string>> PlanAsync(string code)
    {
        var plan = (await _admin.GetDataAsync(Plans)).EnumerateArray().Single(p => p.GetProperty("code").GetString() == code);
        return Shown.Append("id").ToDictionary(field => field, field => Written(plan.GetProperty(field)));
    }

    /// <summary>A price reads the same with or without its .00.</summary>
    private static string Written(object value) =>
        decimal.TryParse(value.ToString(), out var number) ? number.ToString("0.##") : value.ToString()!;

    [Fact]
    public async Task Editing_a_plan_changes_only_what_was_typed_and_one_taken_off_sale_comes_back_as_it_was()
    {
        var code = $"p_{Guid.NewGuid():N}"[..20];
        await _admin.PostAsync(Plans, new
        {
            code, name = "Studio", description = "Small gyms", monthlyPrice = 299, annualPrice = 2990,
            memberLimit = 100, trainerLimit = 10, staffLimit = 5, isPublic = true, sortOrder = 7,
        }).ShouldBeAsync(HttpStatusCode.Created);
        (await _admin.PostAsync(Plans, new { code, name = "Same code", monthlyPrice = 1, annualPrice = 1, memberLimit = 1, trainerLimit = 1, staffLimit = 1 }))
            .IsSuccessStatusCode.Should().BeFalse("the code is taken");
        var expected = await PlanAsync(code);
        var url = $"{Plans}/{expected["id"]}";

        foreach (var (field, value) in new (string, object)[]
                 {
                     ("name", "Studio Plus"), ("description", "Any gym"), ("monthlyPrice", 350m), ("annualPrice", 3500m), ("memberLimit", 120),
                     ("trainerLimit", 12), ("staffLimit", 6), ("isPublic", false), ("sortOrder", 8),
                 })
        {
            await _admin.PutAsJsonAsync(url, new Dictionary<string, object> { [field] = value }).ShouldBeAsync(HttpStatusCode.NoContent);
            expected[field.EndsWith("Price", StringComparison.Ordinal) ? $"{field}Egp" : field] = Written(value);
            (await PlanAsync(code)).Should().BeEquivalentTo(expected, $"only {field} was typed");
        }

        await _admin.DeleteAsync(url).ShouldBeAsync(HttpStatusCode.NoContent);
        expected["isActive"] = Written(false);
        (await PlanAsync(code)).Should().BeEquivalentTo(expected, "its gyms are still on it, and it is switched on again from this list");
        expected["isActive"] = Written(true);
        await _admin.PutAsJsonAsync(url, new { isActive = true }).ShouldBeAsync(HttpStatusCode.NoContent);
        (await PlanAsync(code)).Should().BeEquivalentTo(expected);
        await _admin.DeleteAsync($"{Plans}/{Guid.NewGuid()}").ShouldBeAsync(HttpStatusCode.NotFound);
    }

    [Fact]
    public async Task An_extra_switched_for_one_gym_touches_no_other_gym_and_the_log_says_why()
    {
        const string feature = "early_session_start";
        var (gym, other) = (Guid.NewGuid(), Guid.NewGuid());
        Task SwitchAsync(Guid id, bool enabled, string reason) =>
            _admin.PostAsync($"api/v1/admin/gyms/{id}/feature-overrides", new { featureCode = feature, enabled, reason }).ShouldBeAsync(HttpStatusCode.NoContent);
        async Task<(bool On, string? Why)> ExtraAsync(Guid id)
        {
            var extra = (await _admin.GetDataAsync($"api/v1/admin/gyms/{id}/feature-overrides")).EnumerateArray().Single();
            return (extra.GetProperty("overrideValue").GetBoolean(), extra.GetProperty("reason").GetString());
        }

        await SwitchAsync(gym, enabled: true, "demo");
        await SwitchAsync(other, enabled: false, "they asked");
        await SwitchAsync(gym, enabled: false, "demo is over");

        (await ExtraAsync(gym)).Should().Be((false, "demo is over"));
        (await ExtraAsync(other)).Should().Be((false, "they asked"));
        var log = (await _admin.GetDataAsync($"api/v1/admin/plan-change-log?gymId={gym}&page=1&pageSize=10")).GetProperty("items");
        log.EnumerateArray().Select(entry => entry.GetProperty("reason").GetString()).Should().Equal("demo is over", "demo");
    }
}
