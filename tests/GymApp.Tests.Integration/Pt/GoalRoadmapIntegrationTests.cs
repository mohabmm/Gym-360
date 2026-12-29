using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Infrastructure.Tenancy.Provisioning;
using GymApp.Common.Infrastructure.Tenancy.Registry;
using GymApp.Tests.Integration.Abstractions;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.Pt;

/// <summary>
/// pt.goal_roadmap over HTTP: refused while the flag is off; then the member sets the event and
/// date, only the coach sets the expected range, a goal change without a roadmap keeps both, and
/// the journey returns them.
/// </summary>
public sealed class GoalRoadmapIntegrationTests : BaseIntegrationTest
{
    private readonly Guid _coachId = Guid.NewGuid();
    private readonly Guid _traineeId = Guid.NewGuid();
    private readonly Guid _deskId = Guid.NewGuid();
    private Guid _gymId;

    public GoalRoadmapIntegrationTests(IntegrationTestWebAppFactory factory)
        : base(factory) { }

    [Fact]
    public async Task Member_sets_the_date_coach_sets_the_range_and_the_journey_returns_both()
    {
        _gymId = await PtTestGym.RegisterAsync(Factory.Services, _traineeId);
        var desk = WithGym(CreateStaffClient(_deskId, _gymId));
        var coach = WithGym(CreateTrainerClient(_coachId, _gymId));
        var trainee = WithGym(CreateTraineeClient(_traineeId, _gymId));
        (await desk.PostAsJsonAsync("api/v1/billing/packages/quick-assign", new
        {
            gymId = _gymId, trainerId = _coachId, memberId = _traineeId,
            sessionCount = 3, assignedBy = _deskId, isTrial = true,
        })).StatusCode.Should().Be(HttpStatusCode.Created);

        var eventDate = DateOnly.FromDateTime(DateTime.UtcNow.AddDays(98)).ToString("yyyy-MM-dd");
        var wedding = new { goal = "LoseFat", targetWeight = 84m, roadmap = new { eventType = "Wedding", eventDate, eventLabel = "فرح أختي" } };

        // Flag off: a roadmap is refused, a plain goal still works.
        var refused = await trainee.PutAsJsonAsync("api/v1/progress/goal", wedding);
        refused.StatusCode.Should().Be(HttpStatusCode.Forbidden);
        (await refused.Content.ReadAsStringAsync()).Should().Contain(FeatureKeys.PtGoalRoadmap);

        await EnableAsync(FeatureKeys.PtGoalRoadmap);

        (await trainee.PutAsJsonAsync("api/v1/progress/goal", wedding)).StatusCode.Should().Be(HttpStatusCode.OK);

        // The member can't set the expected result.
        var memberRange = await trainee.PutAsJsonAsync("api/v1/progress/goal", new
        {
            goal = "LoseFat", roadmap = new { eventType = "Wedding", eventDate, expectedMinKg = 5m, expectedMaxKg = 9m },
        });
        memberRange.StatusCode.Should().NotBe(HttpStatusCode.OK);
        (await memberRange.Content.ReadAsStringAsync()).Should().Contain("Progress.ExpectedChange.Forbidden");

        // The coach sets it: it is for this goal and this date.
        (await coach.PutAsJsonAsync($"api/v1/progress/clients/{_traineeId}/goal", new
        {
            goal = "LoseFat", targetWeight = 84m,
            roadmap = new { eventType = "Wedding", eventDate, eventLabel = "فرح أختي", expectedMinKg = 7m, expectedMaxKg = 11m },
        })).StatusCode.Should().Be(HttpStatusCode.OK);

        // A goal change from an older app (no roadmap) keeps the event and the range.
        (await trainee.PutAsJsonAsync("api/v1/progress/goal", new { goal = "LoseFat", targetWeight = 83m }))
            .StatusCode.Should().Be(HttpStatusCode.OK);

        var goal = (await DataAsync(trainee, "api/v1/progress/journey")).GetProperty("goal");
        goal.GetProperty("targetWeight").GetDecimal().Should().Be(83m);
        goal.GetProperty("eventType").GetString().Should().Be("Wedding");
        goal.GetProperty("eventDate").GetString().Should().Be(eventDate);
        goal.GetProperty("eventLabel").GetString().Should().Be("فرح أختي");
        goal.GetProperty("expectedMinKg").GetDecimal().Should().Be(7m);
        goal.GetProperty("expectedMaxKg").GetDecimal().Should().Be(11m);
        goal.GetProperty("expectedSetBy").GetGuid().Should().Be(_coachId);
        goal.GetProperty("expectedForGoal").GetString().Should().Be("LoseFat");
        goal.GetProperty("expectedForDate").GetString().Should().Be(eventDate);

        // A past date is refused.
        var past = await trainee.PutAsJsonAsync("api/v1/progress/goal", new
        {
            goal = "LoseFat", roadmap = new { eventType = "Summer", eventDate = DateOnly.FromDateTime(DateTime.UtcNow.AddDays(-1)).ToString("yyyy-MM-dd") },
        });
        (await past.Content.ReadAsStringAsync()).Should().Contain("Progress.InvalidGoalEventDate");
    }

    [Fact]
    public async Task Schema_patch_adds_the_roadmap_columns_to_old_gym_schemas_idempotently()
    {
        using var scope = Factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<TenantRegistryDbContext>().Database;
        var schema = $"g{Random.Shared.Next(900000, 999999)}_progress";

        await db.ExecuteSqlRawAsync($@"
EXEC('CREATE SCHEMA [{schema}]');
CREATE TABLE [{schema}].[body_metric_entries] (Id uniqueidentifier NOT NULL PRIMARY KEY);");
        await db.ExecuteSqlRawAsync(ProgressGoalsSchemaPatch.Sql);
        await db.ExecuteSqlRawAsync(GoalRoadmapSchemaPatch.Sql);
        await db.ExecuteSqlRawAsync(GoalRoadmapSchemaPatch.Sql); // second deploy: no-op

        var columns = await db.SqlQueryRaw<string>(
            "SELECT COLUMN_NAME AS Value FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA = {0} AND TABLE_NAME = 'progress_goals'",
            schema).ToListAsync();
        columns.Should().Contain(new[] { "EventType", "EventDate", "EventLabel", "ExpectedMinKg", "ExpectedMaxKg", "ExpectedSetBy" });
    }

    [Fact]
    public async Task An_estimate_given_before_the_update_is_for_the_goal_only_when_the_coach_touched_it_last()
    {
        using var scope = Factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<TenantRegistryDbContext>().Database;
        var schema = $"g{Random.Shared.Next(900000, 999999)}_progress";
        await db.ExecuteSqlRawAsync($@"
EXEC('CREATE SCHEMA [{schema}]');
CREATE TABLE [{schema}].[body_metric_entries] (Id uniqueidentifier NOT NULL PRIMARY KEY);");
        await db.ExecuteSqlRawAsync(ProgressGoalsSchemaPatch.Sql);
        await db.ExecuteSqlRawAsync(GoalRoadmapSchemaPatch.Sql);
        foreach (var lastChangedBy in new[] { _coachId, _traineeId })
            await db.ExecuteSqlRawAsync($@"
INSERT INTO [{schema}].[progress_goals] (Id, UserId, GymId, Goal, SetBy, UpdatedAt, EventDate, ExpectedMinKg, ExpectedMaxKg, ExpectedSetBy)
VALUES (NEWID(), NEWID(), NEWID(), 'LoseFat', '{lastChangedBy}', '2026-12-20', '2027-03-13', 5, 8, '{_coachId}');");

        await db.ExecuteSqlRawAsync(GoalRoadmapSchemaPatch.EstimateSql);
        await db.ExecuteSqlRawAsync(GoalRoadmapSchemaPatch.EstimateSql); // second deploy: no-op

        var known = await db.SqlQueryRaw<string>(
            $"SELECT CONCAT(IIF(SetBy = ExpectedSetBy, 'coach ', 'member '), ExpectedForGoal, ' ', ExpectedForDate) AS Value FROM [{schema}].[progress_goals]").ToListAsync();
        known.Should().BeEquivalentTo("coach LoseFat 2027-03-13", "member  ");
    }

    private HttpClient WithGym(HttpClient client)
    {
        client.DefaultRequestHeaders.Add("X-Gym-Id", _gymId.ToString());
        return client;
    }

    private async Task EnableAsync(string key)
    {
        using var scope = Factory.Services.CreateScope();
        var admin = scope.ServiceProvider.GetRequiredService<IFeatureFlagAdminService>();
        (await admin.SetOverrideAsync(_gymId, new FlagOverrideChange(key, true, "test"), new AdminActor(Guid.NewGuid(), "test")))
            .IsSuccess.Should().BeTrue();
    }

    private static async Task<JsonElement> DataAsync(HttpClient client, string url)
    {
        var response = await client.GetAsync(url);
        response.StatusCode.Should().Be(HttpStatusCode.OK);
        return JsonDocument.Parse(await response.Content.ReadAsStringAsync()).RootElement.GetProperty("data").Clone();
    }
}
