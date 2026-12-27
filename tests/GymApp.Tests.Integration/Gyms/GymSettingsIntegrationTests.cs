using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Tests.Integration.Abstractions;
using GymApp.Tests.Integration.Pt;

namespace GymApp.Tests.Integration.Gyms;

/// <summary>What the owner sets up about the gym is what everybody then reads, and only that.</summary>
public sealed class GymSettingsIntegrationTests : BaseIntegrationTest
{
    private readonly Guid _memberId = Guid.NewGuid();
    private Guid _gymId;
    private HttpClient _owner = default!;
    private HttpClient _member = default!;

    public GymSettingsIntegrationTests(IntegrationTestWebAppFactory factory)
        : base(factory) { }

    public override async Task InitializeAsync()
    {
        _gymId = await PtTestGym.RegisterAsync(Factory.Services, _memberId, FeatureRegistry.BusinessPreset);
        _owner = CreateGymOwnerClient(gymId: _gymId);
        _member = CreateTraineeClient(_memberId, _gymId);
    }

    private string Gym(string rest) => $"api/v1/gyms/{_gymId}/{rest}";

    private Task SaveAsync(string page, object body) => _owner.PutAsJsonAsync(Gym(page), body).ShouldBeAsync(HttpStatusCode.OK);

    private Task RefusedAsync(string page, object body) =>
        _owner.PutAsJsonAsync(Gym(page), body).ShouldBeAsync(HttpStatusCode.BadRequest);

    // The forms of the settings pages, as the owner's app sends them.
    private sealed record Day(string DayOfWeek, string OpenTime, string CloseTime, bool IsClosed = false);

    private sealed record Season(string Name, bool IsActive, string EndDate = "2027-03-09");

    private sealed record Policy(int CancellationWindowHours, string NoshowAction, int NoshowThreshold = 2, int NoshowWindowDays = 14);

    private sealed record Look(string LogoUrl, string PrimaryColor, string SecondaryColor = "#FFFFFF", string CoverPhotoUrl = "https://cdn.test/cover.jpg");

    private static string Hours(JsonElement day) =>
        $"{day.GetProperty("dayOfWeek").GetString()} {day.GetProperty("openTime").GetString()}-{day.GetProperty("closeTime").GetString()} {day.GetProperty("isClosed").GetBoolean()}";

    [Fact]
    public async Task Opening_hours_saved_again_replace_the_old_week()
    {
        await SaveAsync("operating-hours", new { hours = new[] { new Day("Saturday", "06:00", "23:00"), new Day("Friday", "00:00", "00:00", true) } });
        await SaveAsync("operating-hours", new { hours = new[] { new Day("Saturday", "07:30", "22:00") } });

        await RefusedAsync("operating-hours", new { hours = new[] { new Day("Someday", "07:30", "22:00") } });
        await RefusedAsync("operating-hours", new { hours = new[] { new Day("Sunday", "", "22:00") } });

        (await _member.GetDataAsync(Gym("operating-hours"))).EnumerateArray().Select(Hours)
            .Should().Equal("Saturday 07:30-22:00 False");
    }

    [Fact]
    public async Task Ramadan_hours_saved_again_replace_the_old_ones()
    {
        static object Seasons(params Season[] seasons) => new
        {
            overrides = seasons.Select(s => new
            {
                s.Name, startDate = "2027-02-08", s.EndDate, s.IsActive, daySchedules = new[] { new Day("Sunday", "20:00", "02:00") },
            }),
        };
        await SaveAsync("seasonal-hours", Seasons(new("Old", true), new("Older", true)));
        await SaveAsync("seasonal-hours", Seasons(new Season("Ramadan", false)));
        await RefusedAsync("seasonal-hours", Seasons(new Season("Backwards", true, "2027-02-01")));

        var season = (await _member.GetDataAsync(Gym("seasonal-hours"))).EnumerateArray().Single();
        season.GetProperty("name").GetString().Should().Be("Ramadan");
        season.GetProperty("isActive").GetBoolean().Should().BeFalse();
        (season.GetProperty("startDate").GetString(), season.GetProperty("endDate").GetString()).Should().Be(("2027-02-08", "2027-03-09"));
        season.GetProperty("daySchedules").EnumerateArray().Select(Hours).Should().Equal("Sunday 20:00-02:00 False");
    }

    [Fact]
    public async Task A_section_switched_off_and_on_again_stays_one_section()
    {
        await SaveAsync("sections", new { sections = new[] { "Mens", "Womens" } });
        await SaveAsync("sections", new { sections = new[] { "Mens" } });
        (await SectionsAsync()).Should().BeEquivalentTo("Mens True", "Womens False");

        await SaveAsync("sections", new { sections = new[] { "Womens" } });
        await RefusedAsync("sections", new { sections = new[] { "Kids" } });

        (await SectionsAsync()).Should().BeEquivalentTo("Mens False", "Womens True");
    }

    private async Task<List<string>> SectionsAsync() =>
        (await _owner.GetDataAsync(Gym("sections"))).EnumerateArray()
            .Select(s => $"{s.GetProperty("sectionType").GetString()} {s.GetProperty("isActive").GetBoolean()}").ToList();

    [Fact]
    public async Task The_cancellation_rule_starts_at_24_hours_and_keeps_what_the_owner_sets()
    {
        (await PolicyAsync()).Should().Be("24h 3 in 30d FlagOnly");

        await SaveAsync("session-policy", new Policy(12, "NotifyTrainer"));
        (await PolicyAsync()).Should().Be("12h 2 in 14d NotifyTrainer");
        await SaveAsync("session-policy", new Policy(0, "SuspendBooking"));
        await RefusedAsync("session-policy", new Policy(169, "FlagOnly"));

        (await PolicyAsync()).Should().Be("0h 2 in 14d SuspendBooking");
    }

    private async Task<string> PolicyAsync()
    {
        var p = await _member.GetDataAsync(Gym("session-policy"));
        return $"{p.GetProperty("cancellationWindowHours")}h {p.GetProperty("noshowThreshold")} in {p.GetProperty("noshowWindowDays")}d {p.GetProperty("noshowAction").GetString()}";
    }

    [Fact]
    public async Task The_gyms_logo_and_colours_reach_its_members()
    {
        await SaveAsync("branding", new Look("https://cdn.test/logo.png", "#0A1B2C"));
        await RefusedAsync("branding", new Look("https://cdn.test/new.png", "#FF0A1B2C"));

        var look = await _member.GetDataAsync(Gym("branding"));
        look.GetProperty("logoUrl").GetString().Should().Be("https://cdn.test/logo.png");
        look.GetProperty("primaryColor").GetString().Should().Be("#0A1B2C");
        look.GetProperty("secondaryColor").GetString().Should().Be("#FFFFFF");
        look.GetProperty("coverPhotoUrl").GetString().Should().Be("https://cdn.test/cover.jpg");
    }

    [Fact]
    public async Task A_coachs_rate_can_be_set_and_changed()
    {
        var coach = Guid.NewGuid();
        var rate = $"trainers/{coach}/rate";
        await _owner.GetAsync(Gym(rate)).ShouldBeAsync(HttpStatusCode.NotFound);

        await SaveAsync(rate, new { ratePerSession = 200m });
        await SaveAsync(rate, new { ratePerSession = 275.5m });
        await RefusedAsync(rate, new { ratePerSession = 10001m });
        await RefusedAsync(rate, new { ratePerSession = -1m });

        var saved = await _owner.GetDataAsync(Gym(rate));
        saved.GetProperty("ratePerSession").GetDecimal().Should().Be(275.5m);
        saved.GetProperty("currency").GetString().Should().Be("EGP");
    }

    [Fact]
    public async Task The_gyms_address_can_be_changed_but_not_half_emptied()
    {
        object Move(string? state) => new
        {
            address = new { street = "9 Road 90", city = "New Cairo", state, country = "Egypt", zipCode = "11835" }
        };
        await SaveGymAsync(Move("Cairo"), HttpStatusCode.OK);
        await SaveGymAsync(Move(null), HttpStatusCode.BadRequest);

        var gym = await _owner.GetDataAsync($"api/v1/gyms/{_gymId}");
        gym.GetProperty("address").GetProperty("street").GetString().Should().Be("9 Road 90");
        gym.GetProperty("name").GetString().Should().Be("PT Pilot Gym", "what was not sent stays as it was");
    }

    private Task SaveGymAsync(object body, HttpStatusCode expected) =>
        _owner.PutAsJsonAsync($"api/v1/gyms/{_gymId}", body).ShouldBeAsync(expected);
}
