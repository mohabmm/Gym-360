using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Domain;
using GymApp.Modules.Training.Domain.Errors;
using GymApp.Tests.Integration.Abstractions;
using GymApp.Tests.Integration.Pt;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.Training;

/// <summary>
/// Plan lengths on a real SQL Server (pt.starter_plan off): plans are one week by default and end on
/// their own; 4-week plans need pt.plan_four_weeks and 3-day plans need pt.plan_three_days.
/// </summary>
public sealed class PlanLengthIntegrationTests : BaseIntegrationTest
{
    private const string Plans = "api/v1/training/plans";

    private readonly Guid _coachId = Guid.NewGuid();
    private readonly Guid _traineeId = Guid.NewGuid();
    private readonly Guid _deskId = Guid.NewGuid();
    private Guid _gymId;

    public PlanLengthIntegrationTests(IntegrationTestWebAppFactory factory) : base(factory) { }

    private string Access => $"api/v1/training/trainees/{_traineeId}/plan-access";

    [Fact]
    public async Task By_default_a_plan_is_one_week_and_ends_after_seven_days()
    {
        var coach = await StartAsync();

        var access = await PtTestGym.DataAsync(coach, Access);
        access.GetProperty("limit").GetString().Should().Be("WeekPlan");
        access.GetProperty("maxWeeks").GetInt32().Should().Be(1);
        Lengths(access).Should().Equal("OneWeek");

        await ShouldBeRefusedAsync(await AssignAsync(coach, new Request(new Shape(4, 3))), TrainingPlanErrors.WeekPlanOnly.Code);
        await ShouldBeRefusedAsync(await AssignAsync(coach, new Request(new Shape(1, 3), "FourWeeks")), "Training.PlanLength.Forbidden");
        await ShouldBeRefusedAsync(await AssignAsync(coach, new Request(new Shape(1, 3), "ThreeDays")), "Training.PlanLength.Forbidden");

        var summary = await AssignedAsync(coach, new Request(new Shape(1, 5)));
        summary.GetProperty("limit").GetString().Should().Be("WeekPlan");
        summary.GetProperty("endsOn").GetString().Should().Be(Iso(Today.AddDays(6)));
    }

    public static TheoryData<LengthCase> SwitchedOnLengths => new()
    {
        new(FeatureKeys.PtPlanFourWeeks, "FourWeeks", "FourWeekPlan", new[] { "OneWeek", "FourWeeks" },
            Fits: new Shape(4, 3), TooLong: new Shape(5, 3), LastDay: 27),
        new(FeatureKeys.PtPlanThreeDays, "ThreeDays", "ThreeDayPlan", new[] { "ThreeDays", "OneWeek" },
            Fits: new Shape(1, 3), TooLong: new Shape(1, 4), LastDay: 2),
    };

    [Theory]
    [MemberData(nameof(SwitchedOnLengths))]
    public async Task A_switched_on_length_is_offered_held_to_its_shape_and_ends_on_its_last_day(LengthCase c)
    {
        var coach = await StartAsync();
        await SetFlagAsync(c.Flag, true);

        Lengths(await PtTestGym.DataAsync(coach, Access)).Should().Equal(c.Offered);
        await ShouldBeRefusedAsync(await AssignAsync(coach, new Request(c.TooLong, c.Length)), $"Training.{c.Limit}.Forbidden");

        var summary = await AssignedAsync(coach, new Request(c.Fits, c.Length));
        summary.GetProperty("limit").GetString().Should().Be(c.Limit);
        summary.GetProperty("endsOn").GetString().Should().Be(Iso(Today.AddDays(c.LastDay)));
        (await PtTestGym.DataAsync(coach, Access)).GetProperty("limitedPlan").GetProperty("limit").GetString().Should().Be(c.Limit);
        (await AssignedAsync(coach, new Request(new Shape(1, 3)))).GetProperty("limit").GetString().Should().Be("WeekPlan", "one week stays the default");
    }

    [Fact]
    public async Task A_plan_is_gone_from_the_trainee_app_once_its_length_is_over()
    {
        var coach = await StartAsync();
        var trainee = Client(CreateTraineeClient(_traineeId, _gymId));
        (await AssignAsync(coach, new Request(new Shape(1, 3)) { Start = Today.AddDays(-7) })).StatusCode.Should().Be(HttpStatusCode.OK);

        (await PtTestGym.DataAsync(trainee, "api/v1/training/me/plan")).ValueKind.Should().Be(JsonValueKind.Null);
        (await PtTestGym.DataAsync(coach, Access)).GetProperty("limitedPlan").GetProperty("hasEnded").GetBoolean().Should().BeTrue();
    }

    [Fact]
    public async Task Editing_cannot_stretch_a_one_week_plan()
    {
        var coach = await StartAsync();
        var planId = (await AssignedAsync(coach, new Request(new Shape(1, 3)))).GetProperty("id").GetGuid();

        var edit = await coach.PutAsJsonAsync($"{Plans}/{planId}", new { expectedVersion = 1, content = Content(new Shape(2, 3)) });

        await ShouldBeRefusedAsync(edit, TrainingPlanErrors.WeekPlanOnly.Code);
    }

    [Fact]
    public async Task With_the_starter_plan_on_the_staff_limits_win_and_no_lengths_are_offered()
    {
        var coach = await StartAsync();
        await SetFlagAsync(FeatureKeys.PtStarterPlan, true);
        await SetFlagAsync(FeatureKeys.PtPlanFourWeeks, true);

        var access = await PtTestGym.DataAsync(coach, Access);
        access.GetProperty("limit").GetString().Should().Be("Starter");
        Lengths(access).Should().BeEmpty();
        await ShouldBeRefusedAsync(await AssignAsync(coach, new Request(new Shape(4, 3), "FourWeeks")), TrainingPlanErrors.StarterPlanOnly.Code);
    }

    // ------------------------------------------------------------------ helpers

    private static DateOnly Today => DateOnly.FromDateTime(DateTime.UtcNow);

    private static string Iso(DateOnly date) => date.ToString("yyyy-MM-dd");

    private static IEnumerable<string?> Lengths(JsonElement access) =>
        access.GetProperty("allowedLengths").EnumerateArray().Select(l => l.GetString()).ToList();

    private async Task<HttpClient> StartAsync()
    {
        _gymId = await PtTestGym.RegisterAsync(Factory.Services, _traineeId);
        var desk = Client(CreateStaffClient(_deskId, _gymId));
        var assigned = await desk.PostAsJsonAsync("api/v1/billing/packages/quick-assign", new
        {
            gymId = _gymId, trainerId = _coachId, memberId = _traineeId, sessionCount = 4, assignedBy = _deskId, isTrial = true,
        });
        assigned.StatusCode.Should().Be(HttpStatusCode.Created, await assigned.Content.ReadAsStringAsync());
        return Client(CreateTrainerClient(_coachId, _gymId));
    }

    private HttpClient Client(HttpClient client)
    {
        client.DefaultRequestHeaders.Add("X-Gym-Id", _gymId.ToString());
        return client;
    }

    /// <summary>A plan of <paramref name="Weeks"/> weeks with <paramref name="Days"/> workout days each.</summary>
    public sealed record Shape(int Weeks, int Days);

    /// <summary>An assign request: the plan's shape and the length the coach picked (null = default).</summary>
    private sealed record Request(Shape Shape, string? Length = null)
    {
        public DateOnly? Start { get; init; }
    }

    /// <summary>A length switched on by <paramref name="Flag"/>: what plan-access offers and what the plan must fit.</summary>
    public sealed record LengthCase(string Flag, string Length, string Limit, string[] Offered, Shape Fits, Shape TooLong, int LastDay);

    private static object Content(Shape shape) => new
    {
        name = "Plan",
        goal = "GeneralFitness",
        document = new
        {
            schemaVersion = 1,
            weeks = Enumerable.Range(1, shape.Weeks).Select(w => new
            {
                week = w,
                days = Enumerable.Range(1, shape.Days).Select(d => new
                {
                    title = $"Day {d}",
                    exercises = new object[] { new { name = "Squat", sets = 3, reps = "10" } },
                }).ToArray(),
            }).ToArray(),
        },
    };

    private Task<HttpResponseMessage> AssignAsync(HttpClient coach, Request request) =>
        coach.PostAsJsonAsync(Plans, new
        {
            traineeId = _traineeId,
            startDate = request.Start ?? Today,
            length = request.Length,
            content = Content(request.Shape),
        });

    private async Task<JsonElement> AssignedAsync(HttpClient coach, Request request)
    {
        var response = await AssignAsync(coach, request);
        var text = await response.Content.ReadAsStringAsync();
        response.StatusCode.Should().Be(HttpStatusCode.OK, text);
        return JsonDocument.Parse(text).RootElement.GetProperty("data").GetProperty("summary").Clone();
    }

    private static async Task ShouldBeRefusedAsync(HttpResponseMessage response, string code)
    {
        var text = await response.Content.ReadAsStringAsync();
        response.StatusCode.Should().Be(HttpStatusCode.Forbidden, text);
        text.Should().Contain(code);
    }

    private async Task SetFlagAsync(string key, bool enabled)
    {
        using var scope = Factory.Services.CreateScope();
        var admin = scope.ServiceProvider.GetRequiredService<IFeatureFlagAdminService>();
        (await admin.SetOverrideAsync(_gymId, new FlagOverrideChange(key, enabled, "test"), new AdminActor(Guid.NewGuid(), "test")))
            .IsSuccess.Should().BeTrue();
    }
}
