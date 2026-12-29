using System.Net;
using System.Net.Http.Headers;
using System.Text.Json;
using GymApp.Modules.Gyms.Domain.Enums;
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

    private readonly Guid _member = Guid.NewGuid();
    private Place _here = default!;
    private HttpClient _owner = default!;
    private User _managerPerson = default!;
    private HttpClient _manager = default!;

    public SomeoneLeavesTheGymTests(IntegrationTestWebAppFactory factory) : base(factory) { }

    /// <summary>A gym, and its owner at the screen.</summary>
    private sealed record Place(Guid Id, HttpClient Owner)
    {
        public string Url(string rest) => $"api/v1/gyms/{Id}/{rest}";
    }

    public override async Task InitializeAsync()
    {
        _here = await NewGymAsync();
        _owner = _here.Owner;
        (_managerPerson, _manager) = await NewManagerAsync();
    }

    private async Task<Place> NewGymAsync()
    {
        var gymId = await PtTestGym.RegisterAsync(Factory.Services, _member);
        return new Place(gymId, CreateGymOwnerClient(gymId: gymId));
    }

    private string Gym(string rest) => _here.Url(rest);

    private Task AddStaffAsync(User person, StaffRoleType role) =>
        _owner.PostAsync(Gym("staff"), new { userId = person.Id, role = role.ToString() }).ShouldBeAsync(HttpStatusCode.OK);

    /// <summary>What the staff form sends.</summary>
    private static Task<HttpResponseMessage> AddByEmailAsync(Place gym, User person) =>
        gym.Owner.PostAsync(gym.Url("staff/create"),
            new { firstName = "Rana", lastName = "Ali", email = person.Email.Value, staffSubRole = "Receptionist" });

    private async Task<User> NewAtTheDeskAsync(StaffRoleType role)
    {
        var person = await AccountSeed.CreateAsync(Factory.Services, UserRole.GymStaff,
            u => u.LinkToGym(new() { GymId = _here.Id, Role = UserRole.GymStaff }));
        await AddStaffAsync(person, role);
        return person;
    }

    private Task<User> NewReceptionistAsync() => NewAtTheDeskAsync(StaffRoleType.Receptionist);

    private async Task<(User Person, HttpClient Phone)> NewManagerAsync()
    {
        var person = await NewAtTheDeskAsync(StaffRoleType.Manager);
        return (person, CreateAuthenticatedClient(new TestPrincipal("gym_staff")
        {
            UserId = person.Id, GymId = _here.Id, StaffRole = "staff", StaffSubRole = "Manager"
        }));
    }

    private async Task<User> NewCoachAsync()
    {
        var coach = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainer,
            u => u.LinkToGym(new() { GymId = _here.Id, Role = UserRole.Trainer }));
        await AddCoachAsync(_here, coach);
        return coach;
    }

    private static Task AddCoachAsync(Place gym, User person) =>
        gym.Owner.PostAsync(gym.Url("trainers"), new { trainerId = person.Id }).ShouldBeAsync(HttpStatusCode.OK);

    private Task SellAsync(User coach, User member) => CoachClientSeed.AssignPackageAsync(
        Scope.ServiceProvider, new CoachClientSeed.CoachClient(_here.Id, coach.Id, member.Id));

    private async Task<User> NewMemberAsync()
    {
        var member = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainee);
        await PtTestGym.AddMemberAsync(Factory.Services, _here.Id, member.Id);
        return member;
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

    private Task<HttpResponseMessage> StaffLeavesAsync(HttpClient by, User person) => by.PostAsync(Gym($"staff/{person.Id}/leave"), new { });

    private Task<HttpResponseMessage> CoachLeavesAsync(HttpClient by, User coach, object body) =>
        by.PostAsync(Gym($"trainers/{coach.Id}/leave"), body);

    private Task<HttpResponseMessage> TurnDownCoachAsync(HttpClient by, User person) =>
        by.PostAsync(Gym($"trainers/{person.Id}/reject"), new { });

    private async Task<Dictionary<Guid, int>> ClientsAsync(User coach) =>
        (await _owner.GetDataAsync(Gym($"trainers/{coach.Id}/work"))).GetProperty("clients").EnumerateArray()
            .ToDictionary(c => c.GetProperty("memberId").GetGuid(), c => c.GetProperty("sessionsLeft").GetInt32());

    private static async Task ShouldBeOutAsync(Task<HttpResponseMessage> call) =>
        (await call.ErrorCodeAsync()).Should().Be(RemovedCode);

    // The address for turning down a coach took any number: a manager ended the other manager's job with it.
    [Fact]
    public async Task Turning_down_a_coach_ends_nobody_elses_job()
    {
        var (other, _) = await NewManagerAsync();
        var rana = await NewReceptionistAsync();
        var stranger = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainer);
        var (managerPhone, _) = await SignInAsync(other);

        foreach (var notACoachHere in new[] { other, rana, stranger })
            await TurnDownCoachAsync(_manager, notACoachHere).ShouldBeAsync(HttpStatusCode.NotFound);

        await managerPhone.GetAsync(Gym("staff")).ShouldBeAsync(HttpStatusCode.OK);
        await SignInAsync(other);
        await SignInAsync(rana);
        (await _owner.GetDataAsync(Gym("trainers?status=left"))).GetArrayLength().Should().Be(0);
    }

    // A manager who also trains: they stop training, and stay the manager.
    [Theory]
    [InlineData("leave")]
    [InlineData("reject")]
    public async Task A_manager_who_stops_training_keeps_the_job_at_the_desk(string door)
    {
        var (other, _) = await NewManagerAsync();
        await AddCoachAsync(_here, other);
        var (phone, _) = await SignInAsync(other);

        await _manager.PostAsync(Gym($"trainers/{other.Id}/{door}"), new { }).ShouldBeAsync(HttpStatusCode.OK);

        await phone.GetAsync(Gym("staff")).ShouldBeAsync(HttpStatusCode.OK);
        await SignInAsync(other);
        (await _owner.GetDataAsync(Gym("staff"))).EnumerateArray().Select(s => s.GetProperty("userId").GetGuid()).Should().Contain(other.Id);
    }

    [Fact]
    public async Task A_receptionist_who_left_is_stopped_at_once_on_a_phone_still_signed_in()
    {
        var rana = await NewReceptionistAsync();
        var (phone, refreshToken) = await SignInAsync(rana);
        await phone.GetAsync(Gym("staff")).ShouldBeAsync(HttpStatusCode.OK);

        await StaffLeavesAsync(_owner, rana).ShouldBeAsync(HttpStatusCode.OK);

        await phone.GetAsync(Gym("staff")).ShouldBeAsync(HttpStatusCode.Unauthorized);
        await ShouldBeOutAsync(LoginAsync(rana));
        await ShouldBeOutAsync(HttpClient.PostAsync("api/v1/identity/refresh-token", new { token = refreshToken }));
        (await _owner.GetDataAsync(Gym("staff"))).EnumerateArray().Select(s => s.GetProperty("userId").GetGuid()).Should().Equal(_managerPerson.Id);
    }

    [Fact]
    public async Task Pressing_twice_says_the_same_and_the_person_can_come_back()
    {
        var rana = await NewReceptionistAsync();
        var (phone, _) = await SignInAsync(rana);
        await StaffLeavesAsync(_owner, rana).ShouldBeAsync(HttpStatusCode.OK);
        await StaffLeavesAsync(_owner, rana).ShouldBeAsync(HttpStatusCode.OK);

        await AddByEmailAsync(_here, rana).ShouldBeAsync(HttpStatusCode.Created);

        var (again, _) = await SignInAsync(rana);
        await again.GetAsync(Gym("staff")).ShouldBeAsync(HttpStatusCode.OK);
    }

    [Fact]
    public async Task Another_gym_can_add_the_receptionist_who_left()
    {
        var rana = await NewReceptionistAsync();
        var other = await NewGymAsync();
        Task<HttpResponseMessage> Add() => AddByEmailAsync(other, rana);
        (await Add()).IsSuccessStatusCode.Should().BeFalse("she still works here");

        await StaffLeavesAsync(_owner, rana).ShouldBeAsync(HttpStatusCode.OK);

        (await (await Add()).DataAsync(HttpStatusCode.Created)).GetProperty("userId").GetGuid().Should().Be(rana.Id);
    }

    [Fact]
    public async Task A_manager_lets_go_of_reception_and_coaches_only()
    {
        var (otherManager, _) = await NewManagerAsync();
        var rana = await NewReceptionistAsync();
        var coach = await NewCoachAsync();
        var reception = CreateStaffClient(gymId: _here.Id);

        await StaffLeavesAsync(_manager, otherManager).ShouldBeAsync(HttpStatusCode.Forbidden);
        await StaffLeavesAsync(_manager, _managerPerson).ShouldBeAsync(HttpStatusCode.Forbidden);
        await StaffLeavesAsync(reception, rana).ShouldBeAsync(HttpStatusCode.Forbidden);
        await CoachLeavesAsync(reception, coach, new { }).ShouldBeAsync(HttpStatusCode.Forbidden);
        await StaffLeavesAsync(_manager, await AccountSeed.CreateAsync(Factory.Services, UserRole.GymStaff)).ShouldBeAsync(HttpStatusCode.NotFound);

        await StaffLeavesAsync(_manager, rana).ShouldBeAsync(HttpStatusCode.OK);
        await CoachLeavesAsync(_manager, coach, new { }).ShouldBeAsync(HttpStatusCode.OK);
        await StaffLeavesAsync(_owner, otherManager).ShouldBeAsync(HttpStatusCode.OK);
    }

    [Fact]
    public async Task A_coach_who_left_hands_the_clients_over_with_the_sessions_they_have()
    {
        var (leaving, karim, bassem) = (await NewCoachAsync(), await NewCoachAsync(), await NewCoachAsync());
        var (first, second) = (await NewMemberAsync(), await NewMemberAsync());
        await SellAsync(leaving, first);
        await SellAsync(leaving, second);
        (await ClientsAsync(leaving)).Should().BeEquivalentTo(new Dictionary<Guid, int> { [first.Id] = 10, [second.Id] = 10 });
        var (phone, _) = await SignInAsync(leaving);

        await CoachLeavesAsync(_owner, leaving, new { }).ShouldBeAsync(HttpStatusCode.Conflict);
        await CoachLeavesAsync(_owner, leaving, new { toTrainerId = leaving.Id }).ShouldBeAsync(HttpStatusCode.BadRequest);
        await CoachLeavesAsync(_owner, leaving, new { toTrainerId = Guid.NewGuid() }).ShouldBeAsync(HttpStatusCode.BadRequest);
        await phone.GetAsync("api/v1/identity/me").ShouldBeAsync(HttpStatusCode.OK);

        var plan = new { toTrainerId = karim.Id, clients = new[] { new { memberId = second.Id, trainerId = bassem.Id } } };
        await CoachLeavesAsync(_owner, leaving, plan).ShouldBeAsync(HttpStatusCode.OK);
        await CoachLeavesAsync(_owner, leaving, plan).ShouldBeAsync(HttpStatusCode.OK);

        await phone.GetAsync("api/v1/identity/me").ShouldBeAsync(HttpStatusCode.Unauthorized);
        await ShouldBeOutAsync(LoginAsync(leaving));
        (await ClientsAsync(karim)).Should().BeEquivalentTo(new Dictionary<Guid, int> { [first.Id] = 10 });
        (await ClientsAsync(bassem)).Should().BeEquivalentTo(new Dictionary<Guid, int> { [second.Id] = 10 });
        await ShouldReadOnceAsync(CreateTraineeClient(first.Id, _here.Id), "coach_changed");
        await ShouldReadOnceAsync(CreateTraineeClient(second.Id, _here.Id), "coach_changed");
        await ShouldReadOnceAsync(CreateTrainerClient(karim.Id, _here.Id), "clients_received");
        await ShouldReadOnceAsync(CreateTrainerClient(bassem.Id, _here.Id), "clients_received");
    }

    // The coach saves the last session and leaves: it is counted a moment later, when the package is
    // already with the next coach. It stayed uncounted and the client kept one session too many.
    [Fact]
    public async Task A_session_trained_just_before_the_coach_left_is_still_counted_and_is_the_coachs()
    {
        var (leaving, next) = (await NewCoachAsync(), await NewCoachAsync());
        var client = await NewMemberAsync();
        await SellAsync(leaving, client);
        await CoachLeavesAsync(_owner, leaving, new { toTrainerId = next.Id }).ShouldBeAsync(HttpStatusCode.OK);

        using var later = Factory.Services.CreateScope();
        await later.ServiceProvider.GetRequiredService<IPublisher>().Publish(
            new SessionCompletedIntegrationEvent(Guid.NewGuid(), leaving.Id, client.Id, _here.Id));

        (await ClientsAsync(next))[client.Id].Should().Be(9);
        async Task<int> ThisMonthAsync(User coach) =>
            (await _owner.GetDataAsync(Gym($"trainers/{coach.Id}/work"))).GetProperty("sessionsThisMonth").GetInt32();
        (await ThisMonthAsync(leaving)).Should().Be(1);
        (await ThisMonthAsync(next)).Should().Be(0);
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
        await SellAsync(only, client);

        await CoachLeavesAsync(_owner, only, new { withoutCoach = true }).ShouldBeAsync(HttpStatusCode.OK);
        var left = await _owner.GetDataAsync(Gym("trainers?status=left"));
        left.EnumerateArray().Select(c => c.GetProperty("trainerId").GetGuid()).Should().Equal(only.Id);
        (await ClientsAsync(only)).Keys.Should().Equal(client.Id);

        var next = await NewCoachAsync();
        await CoachLeavesAsync(_owner, only, new { toTrainerId = next.Id }).ShouldBeAsync(HttpStatusCode.OK);

        (await ClientsAsync(next)).Keys.Should().Equal(client.Id);
        (await _owner.GetDataAsync(Gym("trainers?status=left"))).GetArrayLength().Should().Be(0);
    }

    // The old address keeps working for old apps, and it frees the account too.
    [Theory]
    [InlineData("leave")]
    [InlineData("reject")]
    public async Task Another_gym_can_add_the_coach_who_left_and_so_can_this_one(string door)
    {
        var coach = await NewCoachAsync();
        var other = await NewGymAsync();
        Task<HttpResponseMessage> AddAt(Place gym) => gym.Owner.PostAsync("api/v1/identity/users/staff-create-trainer",
            new { firstName = "Tarek", lastName = "Ali", phone = coach.PhoneNumber.Value, email = coach.Email.Value });
        Task<HttpResponseMessage> LeaveAsync(Place gym) => gym.Owner.PostAsync(gym.Url($"trainers/{coach.Id}/{door}"), new { });
        async Task WorksAtAsync(Place gym)
        {
            var (phone, _) = await SignInAsync(coach);
            (await phone.GetDataAsync("api/v1/identity/me")).GetProperty("gymId").GetGuid().Should().Be(gym.Id);
        }
        await AddAt(other).ShouldBeAsync(HttpStatusCode.Conflict);

        await LeaveAsync(_here).ShouldBeAsync(HttpStatusCode.OK);

        await AddAt(other).ShouldBeAsync(HttpStatusCode.Created);
        await AddCoachAsync(other, coach);
        await WorksAtAsync(other);

        await LeaveAsync(other).ShouldBeAsync(HttpStatusCode.OK);
        await AddAt(_here).ShouldBeAsync(HttpStatusCode.Created);
        await AddCoachAsync(_here, coach);
        await WorksAtAsync(_here);
    }
}
