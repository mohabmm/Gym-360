using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Tests.Integration.Abstractions;
using GymApp.Tests.Integration.Pt;

namespace GymApp.Tests.Integration.Gyms;

/// <summary>
/// A slip of the finger on a settings screen: the gym is told which box is wrong, nothing is saved,
/// and the screen never ends in "something went wrong".
/// </summary>
public sealed class ImpossibleInputIntegrationTests : BaseIntegrationTest
{
    private static readonly string TooLong = new('x', 5000);

    private Guid _gymId;
    private readonly Guid _member = Guid.NewGuid();
    private readonly Guid _coach = Guid.NewGuid();

    public ImpossibleInputIntegrationTests(IntegrationTestWebAppFactory factory) : base(factory) { }

    public override async Task InitializeAsync() =>
        _gymId = await PtTestGym.RegisterAsync(Factory.Services, _member, FeatureRegistry.BusinessPreset);

    private static object Class(string name = "Yoga", int minutes = 60, int places = 10) => new
    {
        name, trainerId = Guid.NewGuid(), capacity = places, waitlistEnabled = false,
        schedule = new { dayOfWeek = 1, startTime = "18:00:00", durationMinutes = minutes, isRecurring = true },
    };

    private static object Rule(int hours = 24, int missed = 3, int days = 30) => new
    {
        cancellationWindowHours = hours, noshowThreshold = missed, noshowWindowDays = days, noshowAction = "FlagOnly",
    };

    private async Task<List<string>> WrongBoxesAsync(HttpMethod method, string url, object body)
    {
        var request = new HttpRequestMessage(method, $"api/v1/gyms/{_gymId}/{url}") { Content = JsonContent.Create(body) };
        var response = await CreateGymOwnerClient(gymId: _gymId).SendAsync(request);
        var text = await response.Content.ReadAsStringAsync();
        response.StatusCode.Should().Be(HttpStatusCode.BadRequest, $"{url}: {text}");
        return JsonDocument.Parse(text).RootElement.GetProperty("errors").EnumerateArray()
            .Select(e => e.GetProperty("meta").GetProperty("field").GetString()!).ToList();
    }

    [Fact]
    public async Task A_class_needs_a_name_a_length_and_places()
    {
        (await WrongBoxesAsync(HttpMethod.Post, "classes", Class(name: ""))).Should().Equal("Name");
        (await WrongBoxesAsync(HttpMethod.Post, "classes", Class(minutes: 0))).Should().Equal("Schedule.DurationMinutes");
        (await WrongBoxesAsync(HttpMethod.Post, "classes", Class(places: 0))).Should().Equal("Capacity");
    }

    [Fact]
    public async Task The_cancellation_rule_the_coachs_rate_and_the_kiosk_code_have_limits()
    {
        (await WrongBoxesAsync(HttpMethod.Put, "session-policy", Rule(hours: 169))).Should().Equal("CancellationWindowHours");
        (await WrongBoxesAsync(HttpMethod.Put, "session-policy", Rule(missed: 0, days: 366))).Should().Equal("NoshowThreshold", "NoshowWindowDays");
        (await WrongBoxesAsync(HttpMethod.Put, $"trainers/{_coach}/rate", new { ratePerSession = -1 })).Should().Equal("RatePerSession");
        foreach (var code in new[] { "123", "12a4", "" })
            (await WrongBoxesAsync(HttpMethod.Put, "kiosk-pin", new { newPin = code })).Should().Contain("NewPin").And.OnlyContain(f => f == "NewPin");
    }

    [Fact]
    public async Task What_is_written_about_a_member_or_to_all_has_words_in_it_and_fits()
    {
        (await WrongBoxesAsync(HttpMethod.Post, $"members/{_member}/notes", new { content = "" })).Should().Equal("Content");
        (await WrongBoxesAsync(HttpMethod.Post, $"members/{_member}/onboarding", new { injuries = TooLong, medications = TooLong }))
            .Should().Equal("Injuries", "Medications");
        (await WrongBoxesAsync(HttpMethod.Post, "announcements", new { title = "", content = "", category = "General", targetAudience = "All" }))
            .Should().Equal("Title", "Content");
        (await WrongBoxesAsync(HttpMethod.Put, "branding", new { primaryColor = "dark blue" })).Should().Equal("PrimaryColor");
        (await WrongBoxesAsync(HttpMethod.Patch, $"members/{_member}", new { section = TooLong })).Should().Equal("Section");
    }
}
