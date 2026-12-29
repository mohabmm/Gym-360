using System.Net;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Tests.Integration.Abstractions;
using GymApp.Tests.Integration.Pt;

namespace GymApp.Tests.Integration.Gyms;

/// <summary>Adding staff and coaches when the account is there already, or the first answer was lost.</summary>
public sealed class AddingPeopleWhoWorkHereTests : BaseIntegrationTest
{
    private Guid _gymId;
    private HttpClient _owner = default!;
    private HttpClient _desk = default!;

    public AddingPeopleWhoWorkHereTests(IntegrationTestWebAppFactory factory) : base(factory) { }

    public override async Task InitializeAsync()
    {
        _gymId = await PtTestGym.RegisterAsync(Factory.Services, Guid.NewGuid());
        _owner = CreateGymOwnerClient(gymId: _gymId);
        _desk = CreateStaffClient(gymId: _gymId);
    }

    private sealed record NewCoach(string FirstName, string LastName, string Phone, string Email)
    {
        public static NewCoach Dina() => new("Dina", "Adel", AccountSeed.NewPhone(), $"{Guid.NewGuid():N}@test.local");
    }

    private Task<HttpResponseMessage> CreateAsync(NewCoach coach) => _desk.PostAsync("api/v1/identity/users/staff-create-trainer", coach);

    private Task<HttpResponseMessage> SignInAsync(NewCoach coach, string password) =>
        HttpClient.PostAsync("api/v1/identity/login", new { email = coach.Email, password });

    // D-13: "she signs in with her old password", about a coach who never had one.
    [Fact]
    public async Task Pressing_again_after_a_lost_answer_tells_the_new_coachs_first_password()
    {
        var dina = NewCoach.Dina();
        await CreateAsync(dina).ShouldBeAsync(HttpStatusCode.Created);

        var again = (await (await CreateAsync(dina)).DataAsync(HttpStatusCode.Created)).GetProperty("initialPassword").GetString();

        again.Should().NotBeNullOrEmpty();
        await SignInAsync(dina, again!).ShouldBeAsync(HttpStatusCode.OK);
        var later = (await (await CreateAsync(dina)).DataAsync(HttpStatusCode.Created)).GetProperty("initialPassword").GetString();
        later.Should().BeNull("she has been in, so the password is hers now");
        await SignInAsync(dina, again!).ShouldBeAsync(HttpStatusCode.OK);
    }

    // D-12: "check the details", with nothing to see wrong in them.
    [Fact]
    public async Task An_email_of_somebody_on_the_staff_is_said_to_be_theirs()
    {
        var hana = new { firstName = "Hana", lastName = "Ali", email = $"{Guid.NewGuid():N}@test.local", staffSubRole = "Receptionist" };
        await _owner.PostAsync($"api/v1/gyms/{_gymId}/staff/create", hana).ShouldBeAsync(HttpStatusCode.Created);

        var again = _owner.PostAsync($"api/v1/gyms/{_gymId}/staff/create", hana);

        await again.ShouldBeAsync(HttpStatusCode.Conflict);
        (await again.ErrorCodeAsync()).Should().Be("User.StaffHere.AlreadyExists");
    }

    private Task<HttpResponseMessage> AddRegisteredAsync(string contact) =>
        _desk.PostAsync("api/v1/identity/users/staff-add-registered-trainer", new { contact });

    // D-35: he waits in the coach app, and the gym was only told "no requests".
    [Fact]
    public async Task A_coach_who_signed_up_himself_is_added_with_his_phone_or_email_alone()
    {
        var (byPhone, byEmail) = (await CoachAccountAsync(), await CoachAccountAsync());

        (await (await AddRegisteredAsync($" 0{byPhone.PhoneNumber.Value[3..]} ")).DataAsync()).GetProperty("userId").GetGuid().Should().Be(byPhone.Id);
        await AddRegisteredAsync(byEmail.Email.Value).ShouldBeAsync(HttpStatusCode.OK);
        await AddRegisteredAsync(byEmail.Email.Value).ShouldBeAsync(HttpStatusCode.OK);

        (await _owner.GetDataAsync($"api/v1/gyms/{_gymId}/trainers")).Column<Guid>("trainerId").Should().BeEquivalentTo(new[] { byPhone.Id, byEmail.Id });
        var session = await (await HttpClient.PostAsync("api/v1/identity/login", new { email = byPhone.Email.Value, password = AccountSeed.Password })).DataAsync();
        session.GetProperty("user").GetProperty("gymId").GetGuid().Should().Be(_gymId);
    }

    [Fact]
    public async Task Nobody_else_is_added_as_a_coach_this_way()
    {
        var member = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainee);
        var elsewhere = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainer,
            u => u.LinkToGym(new() { GymId = Guid.NewGuid(), Role = UserRole.Trainer }));

        foreach (var contact in new[] { member.Email.Value, "nobody@test.local", "01000000000", "x" })
            (await AddRegisteredAsync(contact).ErrorCodeAsync()).Should().Be("User.RegisteredCoachNotFound");
        await AddRegisteredAsync("").ShouldBeAsync(HttpStatusCode.BadRequest);
        await AddRegisteredAsync(elsewhere.Email.Value).ShouldBeAsync(HttpStatusCode.Conflict);
        (await _owner.GetDataAsync($"api/v1/gyms/{_gymId}/trainers")).GetArrayLength().Should().Be(0);
    }

    private Task<User> CoachAccountAsync() => AccountSeed.CreateAsync(Factory.Services, UserRole.Trainer);
}
