using System.Net;
using GymApp.Tests.Integration.Abstractions;

namespace GymApp.Tests.Integration.Authorization;

/// <summary>
/// Endpoints that used to accept any signed-in user. A member of the gym could change the
/// gym's hours and classes, read the check-in log, start or complete sessions, log workouts
/// alone, assign workouts, broadcast messages as a coach and moderate testimonials. Each test checks that the wrong role now gets 403 and
/// that the right role gets past authorization (the handler may still answer 400/404 for
/// the made-up ids used here).
/// </summary>
public sealed class RoleGapsAuthorizationIntegrationTests : GymRolesIntegrationTest
{
    public RoleGapsAuthorizationIntegrationTests(IntegrationTestWebAppFactory factory)
        : base(factory) { }

    // --- Gym settings and classes: owner or manager only --------------------------

    [Fact]
    public async Task SeasonalHours_Update_ForbiddenForMemberCoachAndReceptionist()
    {
        var url = $"api/v1/gyms/{GymId}/seasonal-hours";
        var body = new { overrides = Array.Empty<object>() };

        (await Status(Put(Member, url, body))).Should().Be(HttpStatusCode.Forbidden);
        (await Status(Put(Coach, url, body))).Should().Be(HttpStatusCode.Forbidden);
        (await Status(Put(Receptionist, url, body))).Should().Be(HttpStatusCode.Forbidden);
        (await Status(Put(Manager, url, body))).Should().NotBe(HttpStatusCode.Forbidden);
        (await Status(Put(Owner, url, body))).Should().NotBe(HttpStatusCode.Forbidden);
    }

    [Theory]
    [InlineData("operating-hours")]
    [InlineData("sections")]
    [InlineData("session-policy")]
    public async Task GymSettings_Update_ForbiddenForMember(string resource)
    {
        (await Status(Put(Member, $"api/v1/gyms/{GymId}/{resource}"))).Should().Be(HttpStatusCode.Forbidden);
    }

    [Fact]
    public async Task Classes_CreateAndCancel_OwnerOrManagerOnly()
    {
        var classes = $"api/v1/gyms/{GymId}/classes";

        (await Status(Post(Member, classes))).Should().Be(HttpStatusCode.Forbidden);
        (await Status(Post(Receptionist, classes))).Should().Be(HttpStatusCode.Forbidden);
        (await Status(Post(Manager, classes))).Should().NotBe(HttpStatusCode.Forbidden);
        (await Status(Member.DeleteAsync($"{classes}/{Guid.NewGuid()}"))).Should().Be(HttpStatusCode.Forbidden);
    }

    [Fact]
    public async Task ClassAttendance_StaffAndCoachesOnly()
    {
        var url = $"api/v1/gyms/{GymId}/classes/{Guid.NewGuid()}/attendance";

        (await Status(Member.GetAsync(url))).Should().Be(HttpStatusCode.Forbidden);
        (await Status(Coach.GetAsync(url))).Should().NotBe(HttpStatusCode.Forbidden);
        (await Status(Receptionist.GetAsync(url))).Should().NotBe(HttpStatusCode.Forbidden);
    }

    [Fact]
    public async Task Announcements_Post_ForbiddenForMember()
    {
        (await Status(Post(Member, $"api/v1/gyms/{GymId}/announcements", new { title = "x", content = "y" })))
            .Should().Be(HttpStatusCode.Forbidden);
    }

    // --- Staff-only reads ----------------------------------------------------------

    [Theory]
    [InlineData("check-ins?page=1&pageSize=20")]
    [InlineData("analytics")]
    [InlineData("staff")]
    [InlineData("imports")]
    public async Task StaffReads_ForbiddenForMemberAndCoach(string resource)
    {
        var url = $"api/v1/gyms/{GymId}/{resource}";

        (await Status(Member.GetAsync(url))).Should().Be(HttpStatusCode.Forbidden);
        (await Status(Coach.GetAsync(url))).Should().Be(HttpStatusCode.Forbidden);
        (await Status(Receptionist.GetAsync(url))).Should().NotBe(HttpStatusCode.Forbidden);
    }

    [Fact]
    public async Task CheckIn_Record_ForbiddenForMember()
    {
        (await Status(Post(Member, $"api/v1/gyms/{GymId}/check-in", new { method = "Manual" })))
            .Should().Be(HttpStatusCode.Forbidden);
    }

    [Fact]
    public async Task GymDirectory_PlatformAdminOnly()
    {
        (await Status(Member.GetAsync("api/v1/gyms"))).Should().Be(HttpStatusCode.Forbidden);
        (await Status(Owner.GetAsync("api/v1/gyms/pending"))).Should().Be(HttpStatusCode.Forbidden);
        (await Status(Admin.GetAsync("api/v1/gyms"))).Should().NotBe(HttpStatusCode.Forbidden);
    }

    // --- Sessions, workouts and coaching tools ---------------------------------------

    [Theory]
    [InlineData("start")]
    [InlineData("complete")]
    [InlineData("confirm")]
    [InlineData("no-show")]
    public async Task SessionLifecycle_ForbiddenForMember(string action)
    {
        (await Status(Post(Member, $"api/v1/scheduling/sessions/{Guid.NewGuid()}/{action}")))
            .Should().Be(HttpStatusCode.Forbidden);
    }

    [Fact]
    public async Task WorkoutLog_MemberCannotLogAlone()
    {
        (await Status(Post(Member, "api/v1/training/workout-logs", new { gymId = GymId })))
            .Should().Be(HttpStatusCode.Forbidden);
    }

    [Fact]
    public async Task CoachingTools_ForbiddenForMember()
    {
        var body = new { clientId = Guid.NewGuid(), gymId = GymId, workoutId = Guid.NewGuid() };

        (await Status(Post(Member, "api/v1/training/assignments/workout", body))).Should().Be(HttpStatusCode.Forbidden);
        (await Status(Post(Member, "api/v1/communication/broadcast", new { gymId = GymId, content = "hi", recipientIds = new[] { Guid.NewGuid() } })))
            .Should().Be(HttpStatusCode.Forbidden);
        (await Status(Post(Member, "api/v1/nutrition/meal-plans"))).Should().Be(HttpStatusCode.Forbidden);
    }

    [Fact]
    public async Task AssignWorkout_CoachCannotAssignToSomeoneElsesMember()
    {
        var body = new { clientId = Guid.NewGuid(), gymId = GymId, workoutId = Guid.NewGuid(), startDate = DateTime.UtcNow };

        (await Status(Post(Coach, "api/v1/training/assignments/workout", body))).Should().Be(HttpStatusCode.Forbidden);
    }

    [Fact]
    public async Task Testimonials_Moderation_ForbiddenForMemberAndCoach()
    {
        var url = $"api/v1/gamification/testimonials/{Guid.NewGuid()}/moderate";

        (await Status(Put(Member, url, new { status = "Approved" }))).Should().Be(HttpStatusCode.Forbidden);
        (await Status(Put(Coach, url, new { status = "Approved" }))).Should().Be(HttpStatusCode.Forbidden);
        (await Status(Member.GetAsync("api/v1/gamification/testimonials/pending"))).Should().Be(HttpStatusCode.Forbidden);
    }
}
