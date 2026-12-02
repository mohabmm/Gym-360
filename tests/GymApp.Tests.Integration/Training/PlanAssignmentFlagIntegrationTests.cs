using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Tests.Integration.Abstractions;
using GymApp.Tests.Integration.Pt;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.Training;

/// <summary>
/// pt.plan_assignment on a real SQL Server: when off, coaches cannot give members plans and members
/// see none, but the coach's library (templates and ready programs) stays open for session exercises.
/// </summary>
public sealed class PlanAssignmentFlagIntegrationTests : BaseIntegrationTest
{
    private const string Plans = "api/v1/training/plans";

    private readonly Guid _coachId = Guid.NewGuid();
    private readonly Guid _traineeId = Guid.NewGuid();
    private readonly Guid _deskId = Guid.NewGuid();
    private Guid _gymId;

    public PlanAssignmentFlagIntegrationTests(IntegrationTestWebAppFactory factory) : base(factory) { }

    [Fact]
    public async Task On_by_default_in_pt_module()
    {
        var (coach, _) = await StartAsync();

        var access = await PtTestGym.DataAsync(coach, $"api/v1/training/trainees/{_traineeId}/plan-access");
        access.GetProperty("canAssign").GetBoolean().Should().BeTrue();
        (await AssignAsync(coach)).StatusCode.Should().Be(HttpStatusCode.OK);
    }

    [Fact]
    public async Task Off_members_get_no_plans_and_the_coach_keeps_the_library()
    {
        var (coach, trainee) = await StartAsync();
        (await AssignAsync(coach)).StatusCode.Should().Be(HttpStatusCode.OK, "given before it is switched off");
        await SetFlagAsync(FeatureKeys.PtPlanAssignment, false);

        var refused = await AssignAsync(coach);
        refused.StatusCode.Should().Be(HttpStatusCode.Forbidden);
        (await refused.Content.ReadAsStringAsync()).Should().Contain("FEATURE_DISABLED:pt.plan_assignment");
        (await PtTestGym.DataAsync(coach, $"api/v1/training/trainees/{_traineeId}/plan-access"))
            .GetProperty("canAssign").GetBoolean().Should().BeFalse();
        (await PtTestGym.DataAsync(trainee, "api/v1/training/me/plan")).ValueKind.Should().Be(JsonValueKind.Null,
            "a plan given earlier is hidden too");

        (await PtTestGym.DataAsync(coach, "api/v1/training/plan-templates")).GetArrayLength().Should().BeGreaterThan(0);
        (await PtTestGym.DataAsync(coach, "api/v1/training/plan-programs")).GetArrayLength().Should().BeGreaterThan(0);
        (await coach.GetAsync("api/v1/training/plan-programs/strength_5x5_3d")).StatusCode.Should().Be(HttpStatusCode.OK);
    }

    // ------------------------------------------------------------------ helpers

    private async Task<(HttpClient Coach, HttpClient Trainee)> StartAsync()
    {
        _gymId = await PtTestGym.RegisterAsync(Factory.Services, _traineeId);
        var desk = WithGym(CreateStaffClient(_deskId, _gymId));
        (await desk.PostAsJsonAsync("api/v1/billing/packages/quick-assign", new
        {
            gymId = _gymId, trainerId = _coachId, memberId = _traineeId, sessionCount = 4, assignedBy = _deskId, isTrial = true,
        })).StatusCode.Should().Be(HttpStatusCode.Created);
        return (WithGym(CreateTrainerClient(_coachId, _gymId)), WithGym(CreateTraineeClient(_traineeId, _gymId)));
    }

    private HttpClient WithGym(HttpClient client)
    {
        client.DefaultRequestHeaders.Add("X-Gym-Id", _gymId.ToString());
        return client;
    }

    private Task<HttpResponseMessage> AssignAsync(HttpClient coach) =>
        coach.PostAsJsonAsync(Plans, new
        {
            traineeId = _traineeId,
            content = new
            {
                name = "Plan",
                goal = "GeneralFitness",
                document = new
                {
                    schemaVersion = 1,
                    weeks = new[]
                    {
                        new { week = 1, days = new[] { new { title = "Day 1", exercises = new object[] { new { name = "Squat", sets = 3, reps = "10" } } } } },
                    },
                },
            },
        });

    private async Task SetFlagAsync(string key, bool enabled)
    {
        using var scope = Factory.Services.CreateScope();
        var admin = scope.ServiceProvider.GetRequiredService<IFeatureFlagAdminService>();
        (await admin.SetOverrideAsync(_gymId, new FlagOverrideChange(key, enabled, "test"), new AdminActor(Guid.NewGuid(), "test")))
            .IsSuccess.Should().BeTrue();
    }
}
