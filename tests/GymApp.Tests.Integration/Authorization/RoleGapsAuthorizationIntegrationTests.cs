using System.Net;
using System.Net.Http.Json;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Tests.Integration.Abstractions;
using GymApp.Tests.Integration.Pt;

namespace GymApp.Tests.Integration.Authorization;

/// <summary>
/// Endpoints that used to accept any signed-in user. A member of the gym could change the
/// gym's hours and classes, read the check-in log and revenue, record or void payments,
/// start or complete sessions, log workouts alone, assign workouts, broadcast messages as a
/// coach and moderate testimonials. Each test checks that the wrong role now gets 403 and
/// that the right role gets past authorization (the handler may still answer 400/404 for
/// the made-up ids used here).
/// </summary>
public sealed class RoleGapsAuthorizationIntegrationTests : BaseIntegrationTest
{
    public RoleGapsAuthorizationIntegrationTests(IntegrationTestWebAppFactory factory)
        : base(factory) { }

    private readonly Guid _gymId = Guid.NewGuid();
    private readonly Guid _coachId = Guid.NewGuid();

    private HttpClient Member => CreateTraineeClient(Guid.NewGuid(), _gymId);
    private HttpClient Coach => CreateTrainerClient(_coachId, _gymId);
    private HttpClient OtherCoach => CreateTrainerClient(Guid.NewGuid(), _gymId);
    private HttpClient Receptionist => CreateAuthenticatedClient(
        new TestPrincipal("gym_staff") { GymId = _gymId, StaffRole = "staff", StaffSubRole = "Receptionist" });
    private HttpClient Manager => CreateAuthenticatedClient(
        new TestPrincipal("gym_staff") { GymId = _gymId, StaffRole = "staff", StaffSubRole = "Manager" });
    private HttpClient Owner => CreateGymOwnerClient(gymId: _gymId);
    private HttpClient Admin => CreateAdminClient();

    private static async Task<HttpStatusCode> Status(Task<HttpResponseMessage> call) => (await call).StatusCode;

    private static Task<HttpResponseMessage> Post(HttpClient client, string url, object? body = null) =>
        client.PostAsJsonAsync(url, body ?? new { });

    private static Task<HttpResponseMessage> Put(HttpClient client, string url, object? body = null) =>
        client.PutAsJsonAsync(url, body ?? new { });

    // --- Gym settings and classes: owner or manager only --------------------------

    [Fact]
    public async Task SeasonalHours_Update_ForbiddenForMemberCoachAndReceptionist()
    {
        var url = $"api/v1/gyms/{_gymId}/seasonal-hours";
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
        (await Status(Put(Member, $"api/v1/gyms/{_gymId}/{resource}"))).Should().Be(HttpStatusCode.Forbidden);
    }

    [Fact]
    public async Task Classes_CreateAndCancel_OwnerOrManagerOnly()
    {
        var classes = $"api/v1/gyms/{_gymId}/classes";

        (await Status(Post(Member, classes))).Should().Be(HttpStatusCode.Forbidden);
        (await Status(Post(Receptionist, classes))).Should().Be(HttpStatusCode.Forbidden);
        (await Status(Post(Manager, classes))).Should().NotBe(HttpStatusCode.Forbidden);
        (await Status(Member.DeleteAsync($"{classes}/{Guid.NewGuid()}"))).Should().Be(HttpStatusCode.Forbidden);
    }

    [Fact]
    public async Task ClassAttendance_StaffAndCoachesOnly()
    {
        var url = $"api/v1/gyms/{_gymId}/classes/{Guid.NewGuid()}/attendance";

        (await Status(Member.GetAsync(url))).Should().Be(HttpStatusCode.Forbidden);
        (await Status(Coach.GetAsync(url))).Should().NotBe(HttpStatusCode.Forbidden);
        (await Status(Receptionist.GetAsync(url))).Should().NotBe(HttpStatusCode.Forbidden);
    }

    [Fact]
    public async Task Announcements_Post_ForbiddenForMember()
    {
        (await Status(Post(Member, $"api/v1/gyms/{_gymId}/announcements", new { title = "x", content = "y" })))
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
        var url = $"api/v1/gyms/{_gymId}/{resource}";

        (await Status(Member.GetAsync(url))).Should().Be(HttpStatusCode.Forbidden);
        (await Status(Coach.GetAsync(url))).Should().Be(HttpStatusCode.Forbidden);
        (await Status(Receptionist.GetAsync(url))).Should().NotBe(HttpStatusCode.Forbidden);
    }

    [Fact]
    public async Task CheckIn_Record_ForbiddenForMember()
    {
        (await Status(Post(Member, $"api/v1/gyms/{_gymId}/check-in", new { method = "Manual" })))
            .Should().Be(HttpStatusCode.Forbidden);
    }

    [Fact]
    public async Task GymDirectory_PlatformAdminOnly()
    {
        (await Status(Member.GetAsync("api/v1/gyms"))).Should().Be(HttpStatusCode.Forbidden);
        (await Status(Owner.GetAsync("api/v1/gyms/pending"))).Should().Be(HttpStatusCode.Forbidden);
        (await Status(Admin.GetAsync("api/v1/gyms"))).Should().NotBe(HttpStatusCode.Forbidden);
    }

    // --- Billing ------------------------------------------------------------------

    [Fact]
    public async Task Payments_RecordVoidAndRevenue_StaffOnly()
    {
        (await Status(Post(Member, "api/v1/billing/payments"))).Should().Be(HttpStatusCode.Forbidden);
        (await Status(Post(Coach, "api/v1/billing/payments"))).Should().Be(HttpStatusCode.Forbidden);
        (await Status(Post(Member, $"api/v1/billing/payments/{Guid.NewGuid()}/void"))).Should().Be(HttpStatusCode.Forbidden);
        (await Status(Member.GetAsync($"api/v1/billing/revenue?gymId={_gymId}"))).Should().Be(HttpStatusCode.Forbidden);
        (await Status(Post(Member, "api/v1/billing/plans"))).Should().Be(HttpStatusCode.Forbidden);
        (await Status(Post(Receptionist, "api/v1/billing/payments"))).Should().NotBe(HttpStatusCode.Forbidden);
    }

    [Fact]
    public async Task TrainerEarnings_OwnOrTheGymsManagersOnly()
    {
        var url = $"api/v1/billing/trainers/{_coachId}/earnings?gymId={_gymId}";

        (await Status(Member.GetAsync(url))).Should().Be(HttpStatusCode.Forbidden);
        (await Status(OtherCoach.GetAsync(url))).Should().Be(HttpStatusCode.Forbidden);
        (await Status(Coach.GetAsync(url))).Should().NotBe(HttpStatusCode.Forbidden);
        (await Status(Receptionist.GetAsync(url))).Should().Be(HttpStatusCode.Forbidden);
        (await Status(Manager.GetAsync(url))).Should().NotBe(HttpStatusCode.Forbidden);
    }

    // PRODUCT_SPEC 1.4: what a coach is paid and how the gym looks are for the owner and the manager.
    [Fact]
    public async Task Reception_does_not_read_a_coachs_rate_or_change_the_gyms_look()
    {
        var rate = $"api/v1/gyms/{_gymId}/trainers/{_coachId}/rate";
        Task<HttpResponseMessage> PaintAsync(HttpClient who) =>
            who.PutAsJsonAsync($"api/v1/gyms/{_gymId}/branding", new { primaryColor = "#112233" });

        (await Status(Receptionist.GetAsync(rate))).Should().Be(HttpStatusCode.Forbidden);
        (await Status(PaintAsync(Receptionist))).Should().Be(HttpStatusCode.Forbidden);
        (await Status(Manager.GetAsync(rate))).Should().NotBe(HttpStatusCode.Forbidden);
        (await Status(PaintAsync(Manager))).Should().NotBe(HttpStatusCode.Forbidden);
    }

    // The manager's app and site have the "add staff" button; the server refused it.
    [Theory]
    [InlineData("Receptionist", true)]
    [InlineData("Manager", true)]
    [InlineData("Owner", false)]
    [InlineData("0", false)]
    public async Task A_manager_adds_staff_but_never_an_owner(string role, bool may)
    {
        var gym = await PtTestGym.RegisterAsync(Factory.Services, Guid.NewGuid(), FeatureRegistry.BusinessPreset);
        var manager = CreateAuthenticatedClient(new TestPrincipal("gym_staff") { GymId = gym, StaffRole = "staff", StaffSubRole = "Manager" });

        (await Status(AddStaffAsync(manager, role, gym))).Should().Be(may ? HttpStatusCode.Created : HttpStatusCode.Forbidden);
    }

    [Fact]
    public async Task Reception_and_another_gyms_manager_add_no_staff()
    {
        var elsewhere = CreateAuthenticatedClient(
            new TestPrincipal("gym_staff") { GymId = Guid.NewGuid(), StaffRole = "staff", StaffSubRole = "Manager" });

        (await Status(AddStaffAsync(Receptionist, "Receptionist"))).Should().Be(HttpStatusCode.Forbidden);
        (await Status(AddStaffAsync(elsewhere, "Receptionist"))).Should().BeOneOf(HttpStatusCode.Forbidden, HttpStatusCode.NotFound);
    }

    private Task<HttpResponseMessage> AddStaffAsync(HttpClient who, string role, Guid? gym = null) =>
        who.PostAsJsonAsync($"api/v1/gyms/{gym ?? _gymId}/staff/create", new
        {
            email = $"{Guid.NewGuid():N}@staff.test", password = $"Aa1{Guid.NewGuid():N}", firstName = "Huda", lastName = "Samir", staffSubRole = role,
        });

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
        (await Status(Post(Member, "api/v1/training/workout-logs", new { gymId = _gymId })))
            .Should().Be(HttpStatusCode.Forbidden);
    }

    [Fact]
    public async Task CoachingTools_ForbiddenForMember()
    {
        var body = new { clientId = Guid.NewGuid(), gymId = _gymId, workoutId = Guid.NewGuid() };

        (await Status(Post(Member, "api/v1/training/assignments/workout", body))).Should().Be(HttpStatusCode.Forbidden);
        (await Status(Post(Member, "api/v1/communication/broadcast", new { gymId = _gymId, content = "hi", recipientIds = new[] { Guid.NewGuid() } })))
            .Should().Be(HttpStatusCode.Forbidden);
        (await Status(Post(Member, "api/v1/nutrition/meal-plans"))).Should().Be(HttpStatusCode.Forbidden);
    }

    [Fact]
    public async Task AssignWorkout_CoachCannotAssignToSomeoneElsesMember()
    {
        var body = new { clientId = Guid.NewGuid(), gymId = _gymId, workoutId = Guid.NewGuid(), startDate = DateTime.UtcNow };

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
