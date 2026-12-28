using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Modules.Gyms.Domain.Entities;
using GymApp.Modules.Gyms.Domain.ValueObjects;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Tests.Integration.Abstractions;
using GymApp.Tests.Integration.Pt;

namespace GymApp.Tests.Integration.Gyms;

/// <summary>The gym's coaches as the desk sees them: who works here, who asked to, and their clients.</summary>
public sealed class CoachListIntegrationTests : BaseIntegrationTest
{
    private Guid _gymId;
    private User _coach = default!;
    private User _applicant = default!;
    private User _member = default!;
    private HttpClient _owner = default!;

    public CoachListIntegrationTests(IntegrationTestWebAppFactory factory)
        : base(factory) { }

    public override async Task InitializeAsync()
    {
        _coach = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainer);
        _applicant = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainer);
        _member = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainee);
        _gymId = await PtTestGym.RegisterAsync(Factory.Services, _member.Id, FeatureRegistry.BusinessPreset);
        _owner = CreateGymOwnerClient(gymId: _gymId);
        await _owner.PostAsync(Gym("trainers"), new { trainerId = _coach.Id }).ShouldBeAsync(HttpStatusCode.OK);
        await GymSeed.SaveAsync(Factory.Services, GymTrainerRequest.CreatePending(_gymId, _applicant.Id));
    }

    private string Gym(string rest) => $"api/v1/gyms/{_gymId}/{rest}";

    private async Task<List<(Guid, string?)>> CoachesAsync(string filter = "") =>
        (await _owner.GetDataAsync(Gym($"trainers{filter}"))).EnumerateArray()
            .Select(c => (c.GetProperty("trainerId").GetGuid(), c.GetProperty("status").GetString())).ToList();

    [Fact]
    public async Task The_list_has_the_coaches_and_the_ones_waiting_for_an_answer()
    {
        (await CoachesAsync()).Should().Equal((_coach.Id, "Approved"), (_applicant.Id, "Pending"));
        (await CoachesAsync("?status=pending")).Should().Equal((_applicant.Id, "Pending"));

        await _owner.PostAsync(Gym($"trainers/{_applicant.Id}/approve"), new { }).ShouldBeAsync(HttpStatusCode.OK);
        await _owner.PostAsync(Gym($"trainers/{_coach.Id}/reject"), new { }).ShouldBeAsync(HttpStatusCode.OK);

        (await CoachesAsync()).Should().Equal((_applicant.Id, "Approved"));
    }

    [Fact]
    public async Task What_the_owner_writes_about_a_coach_is_kept_also_for_one_who_never_asked_to_join()
    {
        var old = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainer);
        var gym = await GymSeed.ActiveGymAsync(Factory.Services, g => g.AddTrainer(new TrainerId(old.Id)));
        var owner = CreateGymOwnerClient(gymId: gym.Id);
        string About(Guid coach) => $"api/v1/gyms/{gym.Id}/trainers/{coach}";

        foreach (var bio in new[] { "10 years in rehab", "11 years in rehab" })
        {
            await owner.PutAsJsonAsync($"{About(old.Id)}/profile", new { bio, specializations = new[] { "Rehab" } }).ShouldBeAsync(HttpStatusCode.OK);
            var page = await owner.GetDataAsync(About(old.Id));
            page.GetProperty("bio").GetString().Should().Be(bio);
            page.GetProperty("specializations").EnumerateArray().Select(s => s.GetString()).Should().Equal("Rehab");
        }

        await owner.PutAsJsonAsync($"{About(_coach.Id)}/profile", new { bio = "Not ours" }).ShouldBeAsync(HttpStatusCode.NotFound);
    }

    [Fact]
    public async Task A_coach_whose_account_is_gone_is_not_an_empty_row()
    {
        var gone = Guid.NewGuid();
        var gym = await GymSeed.ActiveGymAsync(Factory.Services, g => g.AddTrainer(new TrainerId(gone)));
        var owner = CreateGymOwnerClient(gymId: gym.Id);

        (await owner.GetDataAsync($"api/v1/gyms/{gym.Id}/trainers")).GetArrayLength().Should().Be(0);
        await owner.GetAsync($"api/v1/gyms/{gym.Id}/trainers/{gone}").ShouldBeAsync(HttpStatusCode.NotFound);
        await _owner.GetAsync(Gym($"trainers/{Guid.NewGuid()}")).ShouldBeAsync(HttpStatusCode.NotFound);
    }

    [Fact]
    public async Task A_coachs_page_shows_what_the_gym_wrote_and_their_running_clients()
    {
        var finished = Guid.NewGuid();
        await SellAsync(_member.Id);
        await SellAsync(finished, isFinished: true);
        await SaveProfileAsync(_coach.Id, new { bio = "Ten years in rehab", specializations = new[] { "Rehab", " rehab ", "" } }, HttpStatusCode.OK);
        await SaveProfileAsync(_coach.Id, new { bio = new string('x', 2001) }, HttpStatusCode.BadRequest);
        await SaveProfileAsync(Guid.NewGuid(), new { bio = "Nobody" }, HttpStatusCode.NotFound);

        var page = await _owner.GetDataAsync(Gym($"trainers/{_coach.Id}"));
        page.GetProperty("bio").GetString().Should().Be("Ten years in rehab");
        page.GetProperty("specializations").EnumerateArray().Select(s => s.GetString()).Should().Equal("Rehab");
        page.GetProperty("activeMemberCount").GetInt32().Should().Be(1);
        (await ClientsAsync(_coach.Id)).Should().Equal((_member.Id, "Mona"));
        (await ClientsAsync(_applicant.Id)).Should().BeEmpty();
        await _owner.GetAsync(Gym($"trainers/{Guid.NewGuid()}/clients")).ShouldBeAsync(HttpStatusCode.NotFound);
    }

    private Task SellAsync(Guid memberId, bool isFinished = false) => CoachClientSeed.AssignPackageAsync(
        Scope.ServiceProvider, new CoachClientSeed.CoachClient(_gymId, _coach.Id, memberId), isFinished);

    private Task SaveProfileAsync(Guid coachId, object body, HttpStatusCode expected) =>
        _owner.PutAsJsonAsync(Gym($"trainers/{coachId}/profile"), body).ShouldBeAsync(expected);

    private async Task<List<(Guid, string?)>> ClientsAsync(Guid coachId) =>
        (await _owner.GetDataAsync(Gym($"trainers/{coachId}/clients"))).EnumerateArray()
            .Select(c => (c.GetProperty("memberId").GetGuid(), c.GetProperty("firstName").GetString())).ToList();

    [Fact]
    public async Task The_staff_list_names_people_and_their_role()
    {
        var manager = await AccountSeed.CreateAsync(Factory.Services, UserRole.GymStaff);
        Task<HttpResponseMessage> Add(string role) => _owner.PostAsync(Gym("staff"), new { userId = manager.Id, role });

        await Add("Boss").ShouldBeAsync(HttpStatusCode.BadRequest);
        await Add("Manager").ShouldBeAsync(HttpStatusCode.OK);

        var row = (await _owner.GetDataAsync(Gym("staff"))).EnumerateArray().Single();
        row.GetProperty("userId").GetGuid().Should().Be(manager.Id);
        row.GetProperty("role").GetString().Should().Be("Manager");
        row.GetProperty("firstName").GetString().Should().Be("Mona");
        row.GetProperty("phoneNumber").GetString().Should().Be(manager.PhoneNumber.Value);
    }

    [Fact]
    public async Task A_leftover_row_with_the_gyms_own_id_is_never_shown_as_a_member()
    {
        var gym = await GymSeed.ActiveGymAsync(Factory.Services, g => g.AddMember(new MemberId(g.Id)));
        var owner = CreateGymOwnerClient(gymId: gym.Id);

        (await owner.GetDataAsync($"api/v1/gyms/{gym.Id}/members?page=1&pageSize=20")).GetProperty("totalCount").GetInt32().Should().Be(0);
        await owner.GetAsync($"api/v1/gyms/{gym.Id}/members/{gym.Id}").ShouldBeAsync(HttpStatusCode.NotFound);
    }
}
