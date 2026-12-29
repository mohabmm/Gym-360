using System.Net;
using System.Net.Http.Headers;
using System.Text.Json;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Scheduling.IntegrationEvents;
using GymApp.Tests.Integration.Abstractions;
using GymApp.Tests.Integration.Pt;
using MediatR;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.Gyms;

/// <summary>
/// D-14, X-14: a receptionist, manager or coach stops working at the gym. Before, nobody in the gym
/// could stop them, and no other gym could ever add them.
/// </summary>
public sealed class SomeoneLeavesTheGymTests : BaseIntegrationTest
{
    private const string RemovedCode = "User.RemovedFromGym.Forbidden";

    private readonly Guid _managerId = Guid.NewGuid();
    private readonly Guid _member = Guid.NewGuid();
    private Guid _gymId;
    private HttpClient _owner = default!;
    private HttpClient _manager = default!;

    public SomeoneLeavesTheGymTests(IntegrationTestWebAppFactory factory) : base(factory) { }

    public override async Task InitializeAsync()
    {
        _gymId = await PtTestGym.RegisterAsync(Factory.Services, _member);
        _owner = CreateGymOwnerClient(gymId: _gymId);
        _manager = CreateAuthenticatedClient(new TestPrincipal("gym_staff")
        {
            UserId = _managerId, GymId = _gymId, StaffRole = "staff", StaffSubRole = "Manager"
        });
        await AddStaffAsync(_managerId, "Manager");
    }

    private string Gym(string rest) => $"api/v1/gyms/{_gymId}/{rest}";

    private Task AddStaffAsync(Guid userId, string role) =>
        _owner.PostAsync(Gym("staff"), new { userId, role }).ShouldBeAsync(HttpStatusCode.OK);

    /// <summary>What the staff form sends.</summary>
    private static Task<HttpResponseMessage> AddByEmailAsync(HttpClient owner, Guid gymId, User person) =>
        owner.PostAsync($"api/v1/gyms/{gymId}/staff/create",
            new { firstName = "Rana", lastName = "Ali", email = person.Email.Value, staffSubRole = "Receptionist" });

    private async Task<User> NewReceptionistAsync()
    {
        var person = await AccountSeed.CreateAsync(Factory.Services, UserRole.GymStaff,
            u => u.LinkToGym(new() { GymId = _gymId, Role = UserRole.GymStaff }));
        await AddStaffAsync(person.Id, "Receptionist");
        return person;
    }

    private async Task<User> NewCoachAsync(Guid? gymId = null)
    {
        var at = gymId ?? _gymId;
        var coach = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainer,
            u => u.LinkToGym(new() { GymId = at, Role = UserRole.Trainer }));
        await CreateGymOwnerClient(gymId: at).PostAsync($"api/v1/gyms/{at}/trainers", new { trainerId = coach.Id }).ShouldBeAsync(HttpStatusCode.OK);
        return coach;
    }

    private Task SellAsync(Guid coachId, Guid memberId) => CoachClientSeed.AssignPackageAsync(
        Scope.ServiceProvider, new CoachClientSeed.CoachClient(_gymId, coachId, memberId));

    private async Task<Guid> NewMemberAsync()
    {
        var member = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainee);
        await PtTestGym.AddMemberAsync(Factory.Services, _gymId, member.Id);
        return member.Id;
    }

    private Task<HttpResponseMessage> LoginAsync(User person) =>
        HttpClient.PostAsync("api/v1/identity/login", new { email = person.Email.Value, password = AccountSeed.Password });

    /// <summary>The person's own phone, signed in as they really sign in.</summary>
    private async Task<(HttpClient Phone, string RefreshToken)> SignInAsync(User person)
    {
        var session = await (await LoginAsync(person)).DataAsync();
        var phone = Factory.CreateClient();
        phone.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", session.GetProperty("accessToken").GetString());
        return (phone, session.GetProperty("refreshToken").GetString()!);
    }

    private Task<HttpResponseMessage> StaffLeavesAsync(HttpClient by, Guid userId) => by.PostAsync(Gym($"staff/{userId}/leave"), new { });

    private Task<HttpResponseMessage> CoachLeavesAsync(HttpClient by, Guid coachId, object body) =>
        by.PostAsync(Gym($"trainers/{coachId}/leave"), body);

    private async Task<Dictionary<Guid, int>> ClientsAsync(Guid coachId) =>
        (await _owner.GetDataAsync(Gym($"trainers/{coachId}/work"))).GetProperty("clients").EnumerateArray()
            .ToDictionary(c => c.GetProperty("memberId").GetGuid(), c => c.GetProperty("sessionsLeft").GetInt32());

    private static async Task ShouldBeOutAsync(Task<HttpResponseMessage> call) =>
        (await call.ErrorCodeAsync()).Should().Be(RemovedCode);

    [Fact]
    public async Task A_receptionist_who_left_is_stopped_at_once_on_a_phone_still_signed_in()
    {
        var rana = await NewReceptionistAsync();
        var (phone, refreshToken) = await SignInAsync(rana);
        await phone.GetAsync(Gym("staff")).ShouldBeAsync(HttpStatusCode.OK);

        await StaffLeavesAsync(_owner, rana.Id).ShouldBeAsync(HttpStatusCode.OK);

        await phone.GetAsync(Gym("staff")).ShouldBeAsync(HttpStatusCode.Unauthorized);
        await ShouldBeOutAsync(LoginAsync(rana));
        await ShouldBeOutAsync(HttpClient.PostAsync("api/v1/identity/refresh-token", new { token = refreshToken }));
        (await _owner.GetDataAsync(Gym("staff"))).EnumerateArray().Select(s => s.GetProperty("userId").GetGuid()).Should().Equal(_managerId);
    }

    [Fact]
    public async Task Pressing_twice_says_the_same_and_the_person_can_come_back()
    {
        var rana = await NewReceptionistAsync();
        var (phone, _) = await SignInAsync(rana);
        await StaffLeavesAsync(_owner, rana.Id).ShouldBeAsync(HttpStatusCode.OK);
        await StaffLeavesAsync(_owner, rana.Id).ShouldBeAsync(HttpStatusCode.OK);

        await AddByEmailAsync(_owner, _gymId, rana).ShouldBeAsync(HttpStatusCode.Created);

        var (again, _) = await SignInAsync(rana);
        await again.GetAsync(Gym("staff")).ShouldBeAsync(HttpStatusCode.OK);
    }

    [Fact]
    public async Task Another_gym_can_add_the_receptionist_who_left()
    {
        var rana = await NewReceptionistAsync();
        var other = await PtTestGym.RegisterAsync(Factory.Services, Guid.NewGuid());
        Task<HttpResponseMessage> Add() => AddByEmailAsync(CreateGymOwnerClient(gymId: other), other, rana);
        (await Add()).IsSuccessStatusCode.Should().BeFalse("she still works here");

        await StaffLeavesAsync(_owner, rana.Id).ShouldBeAsync(HttpStatusCode.OK);

        (await (await Add()).DataAsync(HttpStatusCode.Created)).GetProperty("userId").GetGuid().Should().Be(rana.Id);
    }

    [Fact]
    public async Task A_manager_lets_go_of_reception_and_coaches_only()
    {
        var otherManager = Guid.NewGuid();
        await AddStaffAsync(otherManager, "Manager");
        var rana = await NewReceptionistAsync();
        var coach = await NewCoachAsync();
        var reception = CreateStaffClient(gymId: _gymId);

        await StaffLeavesAsync(_manager, otherManager).ShouldBeAsync(HttpStatusCode.Forbidden);
        await StaffLeavesAsync(_manager, _managerId).ShouldBeAsync(HttpStatusCode.Forbidden);
        await StaffLeavesAsync(reception, rana.Id).ShouldBeAsync(HttpStatusCode.Forbidden);
        await CoachLeavesAsync(reception, coach.Id, new { }).ShouldBeAsync(HttpStatusCode.Forbidden);
        await StaffLeavesAsync(_manager, Guid.NewGuid()).ShouldBeAsync(HttpStatusCode.NotFound);

        await StaffLeavesAsync(_manager, rana.Id).ShouldBeAsync(HttpStatusCode.OK);
        await CoachLeavesAsync(_manager, coach.Id, new { }).ShouldBeAsync(HttpStatusCode.OK);
        await StaffLeavesAsync(_owner, otherManager).ShouldBeAsync(HttpStatusCode.OK);
    }

    [Fact]
    public async Task A_coach_who_left_hands_the_clients_over_with_the_sessions_they_have()
    {
        var (leaving, karim, bassem) = (await NewCoachAsync(), await NewCoachAsync(), await NewCoachAsync());
        var (first, second) = (await NewMemberAsync(), await NewMemberAsync());
        await SellAsync(leaving.Id, first);
        await SellAsync(leaving.Id, second);
        (await ClientsAsync(leaving.Id)).Should().BeEquivalentTo(new Dictionary<Guid, int> { [first] = 10, [second] = 10 });
        var (phone, _) = await SignInAsync(leaving);

        await CoachLeavesAsync(_owner, leaving.Id, new { }).ShouldBeAsync(HttpStatusCode.Conflict);
        await CoachLeavesAsync(_owner, leaving.Id, new { toTrainerId = leaving.Id }).ShouldBeAsync(HttpStatusCode.BadRequest);
        await CoachLeavesAsync(_owner, leaving.Id, new { toTrainerId = Guid.NewGuid() }).ShouldBeAsync(HttpStatusCode.BadRequest);
        await phone.GetAsync("api/v1/identity/me").ShouldBeAsync(HttpStatusCode.OK);

        var plan = new { toTrainerId = karim.Id, clients = new[] { new { memberId = second, trainerId = bassem.Id } } };
        await CoachLeavesAsync(_owner, leaving.Id, plan).ShouldBeAsync(HttpStatusCode.OK);
        await CoachLeavesAsync(_owner, leaving.Id, plan).ShouldBeAsync(HttpStatusCode.OK);

        await phone.GetAsync("api/v1/identity/me").ShouldBeAsync(HttpStatusCode.Unauthorized);
        await ShouldBeOutAsync(LoginAsync(leaving));
        (await ClientsAsync(karim.Id)).Should().BeEquivalentTo(new Dictionary<Guid, int> { [first] = 10 });
        (await ClientsAsync(bassem.Id)).Should().BeEquivalentTo(new Dictionary<Guid, int> { [second] = 10 });
        await ShouldReadOnceAsync(CreateTraineeClient(first, _gymId), "coach_changed");
        await ShouldReadOnceAsync(CreateTraineeClient(second, _gymId), "coach_changed");
        await ShouldReadOnceAsync(CreateTrainerClient(karim.Id, _gymId), "clients_received");
        await ShouldReadOnceAsync(CreateTrainerClient(bassem.Id, _gymId), "clients_received");
    }

    // The coach saves the last session and leaves: it is counted a moment later, when the package is
    // already with the next coach. It stayed uncounted and the client kept one session too many.
    [Fact]
    public async Task A_session_trained_just_before_the_coach_left_is_still_counted_and_is_the_coachs()
    {
        var (leaving, next) = (await NewCoachAsync(), await NewCoachAsync());
        var client = await NewMemberAsync();
        await SellAsync(leaving.Id, client);
        await CoachLeavesAsync(_owner, leaving.Id, new { toTrainerId = next.Id }).ShouldBeAsync(HttpStatusCode.OK);

        using var later = Factory.Services.CreateScope();
        await later.ServiceProvider.GetRequiredService<IPublisher>().Publish(
            new SessionCompletedIntegrationEvent(Guid.NewGuid(), leaving.Id, client, _gymId));

        (await ClientsAsync(next.Id))[client].Should().Be(9);
        async Task<int> ThisMonthAsync(Guid coach) =>
            (await _owner.GetDataAsync(Gym($"trainers/{coach}/work"))).GetProperty("sessionsThisMonth").GetInt32();
        (await ThisMonthAsync(leaving.Id)).Should().Be(1);
        (await ThisMonthAsync(next.Id)).Should().Be(0);
    }

    private static async Task ShouldReadOnceAsync(HttpClient person, string type)
    {
        async Task<int> CountAsync() => (await person.GetDataAsync("api/v1/communication/notifications?page=1&pageSize=50"))
            .GetProperty("items").EnumerateArray()
            .Count(n => n.GetProperty("data").ValueKind == JsonValueKind.Object && n.GetProperty("data").GetProperty("type").GetString() == type);
        await ApiCalls.EventuallyAsync(async () => await CountAsync() == 1, $"one {type}");
    }

    // The gym's only coach left: the door still has to close, and the clients wait for the next one.
    [Fact]
    public async Task With_no_other_coach_the_clients_wait_and_are_handed_over_later()
    {
        var only = await NewCoachAsync();
        var client = await NewMemberAsync();
        await SellAsync(only.Id, client);

        await CoachLeavesAsync(_owner, only.Id, new { withoutCoach = true }).ShouldBeAsync(HttpStatusCode.OK);
        var left = await _owner.GetDataAsync(Gym("trainers?status=left"));
        left.EnumerateArray().Select(c => c.GetProperty("trainerId").GetGuid()).Should().Equal(only.Id);
        (await ClientsAsync(only.Id)).Keys.Should().Equal(client);

        var next = await NewCoachAsync();
        await CoachLeavesAsync(_owner, only.Id, new { toTrainerId = next.Id }).ShouldBeAsync(HttpStatusCode.OK);

        (await ClientsAsync(next.Id)).Keys.Should().Equal(client);
        (await _owner.GetDataAsync(Gym("trainers?status=left"))).GetArrayLength().Should().Be(0);
    }

    // The old address keeps working for old apps, and it frees the account too.
    [Theory]
    [InlineData("leave")]
    [InlineData("reject")]
    public async Task Another_gym_can_add_the_coach_who_left_and_so_can_this_one(string door)
    {
        var coach = await NewCoachAsync();
        var other = await PtTestGym.RegisterAsync(Factory.Services, Guid.NewGuid());
        Task<HttpResponseMessage> AddAt(Guid gymId) => CreateGymOwnerClient(gymId: gymId).PostAsync("api/v1/identity/users/staff-create-trainer",
            new { firstName = "Tarek", lastName = "Ali", phone = coach.PhoneNumber.Value, email = coach.Email.Value });
        await AddAt(other).ShouldBeAsync(HttpStatusCode.Conflict);

        await _owner.PostAsync(Gym($"trainers/{coach.Id}/{door}"), new { }).ShouldBeAsync(HttpStatusCode.OK);

        await AddAt(other).ShouldBeAsync(HttpStatusCode.Created);
        await CreateGymOwnerClient(gymId: other).PostAsync($"api/v1/gyms/{other}/trainers", new { trainerId = coach.Id }).ShouldBeAsync(HttpStatusCode.OK);
        var (phone, _) = await SignInAsync(coach);
        (await phone.GetDataAsync("api/v1/identity/me")).GetProperty("gymId").GetGuid().Should().Be(other);

        await CreateGymOwnerClient(gymId: other).PostAsync($"api/v1/gyms/{other}/trainers/{coach.Id}/{door}", new { }).ShouldBeAsync(HttpStatusCode.OK);
        await AddAt(_gymId).ShouldBeAsync(HttpStatusCode.Created);
        await _owner.PostAsync(Gym("trainers"), new { trainerId = coach.Id }).ShouldBeAsync(HttpStatusCode.OK);
        var (back, _) = await SignInAsync(coach);
        (await back.GetDataAsync("api/v1/identity/me")).GetProperty("gymId").GetGuid().Should().Be(_gymId);
    }
}
