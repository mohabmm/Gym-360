using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Modules.Gyms.Domain.Entities;
using GymApp.Modules.Gyms.Domain.ValueObjects;
using GymApp.Modules.Gyms.Infrastructure.Data;
using GymApp.Modules.Scheduling.Domain.Entities;
using GymApp.Modules.Scheduling.Domain.Enums;
using GymApp.Modules.Scheduling.Domain.ValueObjects;
using GymApp.Modules.Scheduling.Infrastructure.Persistence;
using GymApp.Tests.Integration.Abstractions;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.Gyms;

/// <summary>
/// A coach reaches a member by id only when the member is their own client: on "My clients"
/// (an active package with them) or on "Finished packages" (a package with them that ran out).
/// Before, any coach of the gym could open any member's card, notes, intake form and sessions.
/// Staff, owners, admins and the member themself are not affected.
/// </summary>
public sealed class CoachOwnClientsIntegrationTests : BaseIntegrationTest
{
    public CoachOwnClientsIntegrationTests(IntegrationTestWebAppFactory factory)
        : base(factory) { }

    private Guid _gymId;
    private readonly Guid _coachId = Guid.NewGuid();
    private readonly Guid _otherCoachId = Guid.NewGuid();
    private readonly Guid _activeClient = Guid.NewGuid();
    private readonly Guid _finishedClient = Guid.NewGuid();
    private readonly Guid _otherCoachsClient = Guid.NewGuid();

    public override async Task InitializeAsync()
    {
        var gymsDb = Scope.ServiceProvider.GetRequiredService<GymsDbContext>();
        var gym = Gym.Create(
            Guid.NewGuid(),
            new GymDetails
            {
                Name = $"Coach Clients Gym {Guid.NewGuid():N}",
                Description = null,
                Address = new Address("Street", "Cairo", "Cairo", "Egypt", "11111"),
                ContactInfo = new ContactInfo("gym@test.com", "+201234567890"),
                GymCode = GymCode.Generate()
            });
        gym.Approve();
        foreach (var member in new[] { _activeClient, _finishedClient, _otherCoachsClient })
            gym.AddMember(new MemberId(member));
        gymsDb.Gyms.Add(gym);
        await gymsDb.SaveChangesAsync();
        _gymId = gym.Id;

        await AssignAsync(_coachId, _activeClient);
        await AssignAsync(_coachId, _finishedClient, finished: true);
        await AssignAsync(_otherCoachId, _otherCoachsClient);
    }

    private Task AssignAsync(Guid coachId, Guid memberId, bool finished = false) =>
        CoachClientSeed.AssignPackageAsync(
            Scope.ServiceProvider, new CoachClientSeed.CoachClient(_gymId, coachId, memberId), finished);

    /// <summary>A booked session tomorrow between the coach and the member.</summary>
    private async Task BookSessionAsync(Guid coachId, Guid memberId)
    {
        var session = Session.Create(
            new SessionParticipants(_gymId, coachId, memberId),
            new SessionSchedule(DateOnly.FromDateTime(DateTime.UtcNow.AddDays(1)), new TimeOnly(10, 0), 60),
            SessionType.PersonalTraining);
        var schedulingDb = Scope.ServiceProvider.GetRequiredService<SchedulingDbContext>();
        schedulingDb.Sessions.Add(session);
        await schedulingDb.SaveChangesAsync();
    }

    private HttpClient Coach => CreateTrainerClient(_coachId, _gymId);
    private HttpClient Staff => CreateStaffClient(gymId: _gymId);

    private string Member(Guid memberId) => $"api/v1/gyms/{_gymId}/members/{memberId}";
    private string Sessions(string filter) => $"api/v1/scheduling/sessions?gymId={_gymId}&page=1&pageSize=20&{filter}";

    private static async Task<HttpStatusCode> Status(Task<HttpResponseMessage> call) => (await call).StatusCode;

    // --- Member card, notes, intake form ------------------------------------------------

    [Theory]
    [InlineData("")]
    [InlineData("/notes")]
    [InlineData("/onboarding")]
    public async Task Coach_reads_own_clients_active_or_finished_but_not_another_coachs(string part)
    {
        (await Status(Coach.GetAsync(Member(_activeClient) + part))).Should().Be(HttpStatusCode.OK);
        (await Status(Coach.GetAsync(Member(_finishedClient) + part)))
            .Should().Be(HttpStatusCode.OK, "the app still lists a client whose package finished");

        (await Status(Coach.GetAsync(Member(_otherCoachsClient) + part))).Should().Be(HttpStatusCode.Forbidden);
    }

    [Fact]
    public async Task Coach_writes_notes_and_intake_only_for_own_clients()
    {
        var note = new { Content = "Lower back: avoid heavy deadlifts" };
        var form = new { FitnessGoals = "Fat loss", FitnessLevel = "beginner" };

        (await Status(Coach.PostAsJsonAsync(Member(_activeClient) + "/notes", note))).Should().Be(HttpStatusCode.Created);
        (await Status(Coach.PostAsJsonAsync(Member(_activeClient) + "/onboarding", form))).Should().Be(HttpStatusCode.Created);

        (await Status(Coach.PostAsJsonAsync(Member(_otherCoachsClient) + "/notes", note))).Should().Be(HttpStatusCode.Forbidden);
        (await Status(Coach.PostAsJsonAsync(Member(_otherCoachsClient) + "/onboarding", form))).Should().Be(HttpStatusCode.Forbidden);
    }

    [Fact]
    public async Task Refusal_uses_the_standard_forbidden_envelope()
    {
        var response = await Coach.GetAsync(Member(_otherCoachsClient));

        response.StatusCode.Should().Be(HttpStatusCode.Forbidden);
        var error = (await response.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("errors")[0];
        error.GetProperty("code").GetString().Should().Be("FORBIDDEN");
    }

    [Theory]
    [InlineData("")]
    [InlineData("/notes")]
    [InlineData("/onboarding")]
    public async Task Staff_owner_and_admin_read_any_member(string part)
    {
        foreach (var member in new[] { _activeClient, _finishedClient, _otherCoachsClient })
        {
            (await Status(Staff.GetAsync(Member(member) + part))).Should().Be(HttpStatusCode.OK);
            (await Status(CreateGymOwnerClient(gymId: _gymId).GetAsync(Member(member) + part))).Should().Be(HttpStatusCode.OK);
            (await Status(CreateAdminClient().GetAsync(Member(member) + part))).Should().Be(HttpStatusCode.OK);
        }
    }

    [Fact]
    public async Task Member_still_reads_their_own_card_and_intake()
    {
        var self = CreateTraineeClient(_otherCoachsClient, _gymId);

        (await Status(self.GetAsync(Member(_otherCoachsClient)))).Should().Be(HttpStatusCode.OK);
        (await Status(self.GetAsync(Member(_otherCoachsClient) + "/onboarding"))).Should().Be(HttpStatusCode.OK);
    }

    [Fact]
    public async Task Coachs_own_client_list_is_unchanged()
    {
        var response = await Coach.GetAsync($"api/v1/gyms/{_gymId}/members?page=1&pageSize=20");

        response.StatusCode.Should().Be(HttpStatusCode.OK);
        var data = (await response.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("data");
        data.GetProperty("totalCount").GetInt32().Should().Be(1, "My clients lists active packages only");
        data.GetProperty("items")[0].GetProperty("memberId").GetGuid().Should().Be(_activeClient);
    }

    // --- Sessions list --------------------------------------------------------------------

    [Fact]
    public async Task Coach_lists_sessions_of_own_clients_but_not_of_another_coachs_member()
    {
        (await Status(Coach.GetAsync(Sessions($"memberId={_activeClient}")))).Should().Be(HttpStatusCode.OK);
        (await Status(Coach.GetAsync(Sessions($"memberId={_finishedClient}")))).Should().Be(HttpStatusCode.OK);

        (await Status(Coach.GetAsync(Sessions($"memberId={_otherCoachsClient}")))).Should().Be(HttpStatusCode.Forbidden);
    }

    [Fact]
    public async Task Coach_still_lists_their_own_sessions()
    {
        (await Status(Coach.GetAsync(Sessions($"trainerId={_coachId}")))).Should().Be(HttpStatusCode.OK);
        // Asking for another coach's sessions answers with the caller's own, not an error.
        (await Status(Coach.GetAsync(Sessions($"trainerId={_otherCoachId}")))).Should().Be(HttpStatusCode.OK);
    }

    [Fact]
    public async Task Staff_list_sessions_as_before()
    {
        (await Status(Staff.GetAsync(Sessions($"memberId={_otherCoachsClient}")))).Should().Be(HttpStatusCode.OK);
        (await Status(Staff.GetAsync(Sessions($"trainerId={_otherCoachId}")))).Should().Be(HttpStatusCode.OK);
    }

    // A member used to keep the ids they asked for, so they could read another member's
    // sessions or a coach's whole client list. Now every filter answers with their own sessions.
    [Theory]
    [InlineData("own")]
    [InlineData("none")]
    [InlineData("anotherMember")]
    [InlineData("aCoach")]
    [InlineData("anotherMemberAndACoach")]
    public async Task Member_lists_only_their_own_sessions_whatever_ids_they_ask_for(string asked)
    {
        await BookSessionAsync(_coachId, _activeClient);
        await BookSessionAsync(_otherCoachId, _otherCoachsClient);
        var filter = asked switch
        {
            "own" => $"memberId={_activeClient}",
            "anotherMember" => $"memberId={_otherCoachsClient}",
            "aCoach" => $"trainerId={_otherCoachId}",
            "anotherMemberAndACoach" => $"trainerId={_otherCoachId}&memberId={_otherCoachsClient}",
            _ => string.Empty,
        };

        var response = await CreateTraineeClient(_activeClient, _gymId).GetAsync(Sessions(filter));

        response.StatusCode.Should().Be(HttpStatusCode.OK);
        var items = (await response.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("data").GetProperty("items");
        items.EnumerateArray().Select(s => s.GetProperty("memberId").GetGuid())
            .Should().Equal(_activeClient);
    }

    // --- Session statistics ---------------------------------------------------------------

    private string Stats(Guid coachId) => $"api/v1/scheduling/sessions/stats?trainerId={coachId}&gymId={_gymId}";

    [Fact]
    public async Task Session_stats_are_for_gym_staff_or_the_coach_themself()
    {
        (await Status(Staff.GetAsync(Stats(_otherCoachId)))).Should().Be(HttpStatusCode.OK);
        (await Status(Coach.GetAsync(Stats(_coachId)))).Should().Be(HttpStatusCode.OK);

        (await Status(Coach.GetAsync(Stats(_otherCoachId)))).Should().Be(HttpStatusCode.Forbidden);
        (await Status(CreateTraineeClient(_activeClient, _gymId).GetAsync(Stats(_coachId))))
            .Should().Be(HttpStatusCode.Forbidden);
    }
}
