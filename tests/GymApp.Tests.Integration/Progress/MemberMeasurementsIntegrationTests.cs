using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Common.Application.Time;
using GymApp.Tests.Integration.Abstractions;

namespace GymApp.Tests.Integration.Progress;

/// <summary>A member's measurements, written by them and by their coach, and read back as the apps read them.</summary>
public sealed class MemberMeasurementsIntegrationTests : BaseIntegrationTest
{
    private const string Metrics = "api/v1/progress/body-metrics";

    private readonly Guid _gym = Guid.NewGuid();
    private readonly Guid _coach = Guid.NewGuid();
    private readonly Guid _member = Guid.NewGuid();
    private readonly DateOnly _today = GymCalendar.LocalDate(DateTime.UtcNow);
    private readonly HttpClient _memberApp;

    public MemberMeasurementsIntegrationTests(IntegrationTestWebAppFactory factory)
        : base(factory)
    {
        _memberApp = CreateTraineeClient(_member, _gym);
        _memberApp.DefaultRequestHeaders.Add("X-Gym-Id", _gym.ToString());
    }

    public override async Task InitializeAsync()
    {
        await GymSeed.WithMembersAsync(Factory.Services, _gym, _member);
        await CoachClientSeed.AssignPackageAsync(Scope.ServiceProvider, new(_gym, _coach, _member));
    }

    private Task<HttpResponseMessage> CoachMeasuresAsync(Guid coach, int daysAgo, decimal weight, decimal waist) =>
        CreateTrainerClient(coach, _gym).PostAsJsonAsync($"{Metrics}/client", new
        {
            ClientId = _member, GymId = _gym, Date = _today.AddDays(-daysAgo), Weight = weight, WeightUnit = "Kg", Measurements = new { Waist = waist },
        });

    private Task<JsonElement> MemberWeighsInAsync(int daysAgo, decimal weight) =>
        _memberApp.CreateAsync(Metrics, new { Date = _today.AddDays(-daysAgo), Weight = weight, WeightUnit = "Kg" });

    [Fact]
    public async Task The_member_sees_how_far_they_came_since_the_first_measurement()
    {
        await CoachMeasuresAsync(_coach, daysAgo: 30, weight: 92m, waist: 104m).DataAsync();
        await MemberWeighsInAsync(daysAgo: 0, weight: 88.5m);
        await MemberWeighsInAsync(daysAgo: 7, weight: 90m);

        var dashboard = await _memberApp.ReadAsync($"api/v1/progress/dashboard?gymId={_gym}");
        dashboard.GetProperty("latestMetrics").GetProperty("weight").GetDecimal().Should().Be(88.5m);
        dashboard.GetProperty("weightChangeFromFirst").GetDecimal().Should().Be(-3.5m);

        (await _memberApp.ReadAsync($"{Metrics}?gymId={_gym}")).Column<decimal>("weight").Should().Equal(88.5m, 90m, 92m);
        var trends = await _memberApp.ReadAsync($"{Metrics}/trends?gymId={_gym}&from={_today.AddDays(-30):yyyy-MM-dd}&to={_today:yyyy-MM-dd}");
        trends.GetProperty("weightValues").Deserialize<decimal?[]>().Should().Equal(92m, 90m, 88.5m);
        trends.GetProperty("waistValues").Deserialize<decimal?[]>().Should().Equal(104m, null, null);
    }

    // 176 pounds kept as 176 kg would ruin every number after it.
    [Fact]
    public async Task Pounds_and_inches_are_kept_as_pounds_and_inches_whoever_measures()
    {
        object Typed(int daysAgo) => new
        {
            ClientId = _member, GymId = _gym, Date = _today.AddDays(-daysAgo), Weight = 176m, WeightUnit = "lbs", Source = "InBodyScan",
            Measurements = new { Waist = 34m, MeasurementUnit = "inches" },
        };
        await CreateTrainerClient(_coach, _gym).PostAsJsonAsync($"{Metrics}/client", Typed(daysAgo: 9)).DataAsync();
        await _memberApp.PostAsJsonAsync(Metrics, Typed(daysAgo: 1)).DataAsync();

        var kept = await _memberApp.ReadAsync($"{Metrics}?gymId={_gym}");

        kept.Column<decimal>("weight").Should().Equal(176m, 176m);
        kept.Column<string>("weightUnit").Should().Equal("Lbs", "Lbs");
        kept.Column<string>("source").Should().Equal("InBodyScan", "TrainerMeasured");
        kept.EnumerateArray().Select(entry => entry.GetProperty("measurements").GetProperty("measurementUnit").GetString()).Should().Equal("Inches", "Inches");
    }

    // "inch" was let through as inches and then kept as centimetres: a 34 cm waist.
    [Fact]
    public async Task A_tape_unit_the_app_does_not_know_is_refused_not_kept_as_centimetres()
    {
        var typed = new { Date = _today, Measurements = new { Waist = 34m, MeasurementUnit = "inch" } };

        await _memberApp.PostAsJsonAsync(Metrics, typed).ShouldBeAsync(HttpStatusCode.BadRequest);

        (await _memberApp.ReadAsync($"{Metrics}?gymId={_gym}")).GetArrayLength().Should().Be(0);
    }

    [Fact]
    public async Task Only_the_members_own_coach_measures_them_and_reads_their_numbers()
    {
        await MemberWeighsInAsync(daysAgo: 1, weight: 90m);
        var url = $"api/v1/progress/clients/{_member}?gymId={_gym}";

        (await CoachMeasuresAsync(Guid.NewGuid(), daysAgo: 0, weight: 70m, waist: 80m)).StatusCode.Should().Be(HttpStatusCode.Forbidden);
        (await CreateTrainerClient(gymId: _gym).GetAsync(url)).StatusCode.Should().Be(HttpStatusCode.Forbidden);

        (await CreateTrainerClient(_coach, _gym).ReadAsync(url)).GetProperty("latestMetrics").GetProperty("weight").GetDecimal().Should().Be(90m);
        (await CreateTraineeClient(gymId: _gym).ReadAsync($"{Metrics}?gymId={_gym}")).GetArrayLength().Should().Be(0);
    }
}
