using System.IdentityModel.Tokens.Jwt;
using System.Net;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Infrastructure.Persistence;
using GymApp.Tests.Integration.Abstractions;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.Identity;

/// <summary>
/// The gym's lists and people's accounts live in two places and are joined by background messages.
/// What the person experiences: added at the desk, they can sign in to that gym; removed, they are
/// free to join another; and nobody belongs to two gyms.
/// </summary>
public sealed class GymPeopleIntegrationTests : BaseIntegrationTest
{
    private Guid _gymId;
    private HttpClient _owner = default!;

    public GymPeopleIntegrationTests(IntegrationTestWebAppFactory factory)
        : base(factory) { }

    public override async Task InitializeAsync()
    {
        _gymId = (await GymSeed.ActiveGymAsync(Factory.Services)).Id;
        _owner = CreateGymOwnerClient(gymId: _gymId);
    }

    private string Gym(string rest) => $"api/v1/gyms/{_gymId}/{rest}";

    private async Task<List<string>> TokenClaimsAsync(User user, string type)
    {
        var signIn = await (await HttpClient.PostAsync(
            "api/v1/identity/login", new { email = user.Email.Value, AccountSeed.Password })).DataAsync();
        var token = new JwtSecurityTokenHandler().ReadJwtToken(signIn.GetProperty("accessToken").GetString());
        return token.Claims.Where(c => c.Type == type).Select(c => c.Value).ToList();
    }

    private Task EventuallyBelongsAsync(User user, Guid gymId, UserRole role) =>
        ApiCalls.EventuallyAsync(async () => (await MembershipsAsync(user)).Any(m => m == (gymId, role, true)),
            $"the {role}'s account is linked to the gym");

    private async Task<List<(Guid GymId, UserRole Role, bool IsActive)>> MembershipsAsync(User user) =>
        (await AccountSeed.FindAsync(Factory.Services, user.Id))!.GymMemberships.Select(m => (m.GymId, m.Role, m.IsActive)).ToList();

    [Fact]
    public async Task Someone_added_to_the_gym_signs_in_to_it_in_their_role()
    {
        var member = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainee);
        var coach = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainer);
        var manager = await AccountSeed.CreateAsync(Factory.Services, UserRole.GymStaff);

        await _owner.PostAsync(Gym("members"), new { userId = member.Id, section = "Ladies" }).ShouldBeAsync(HttpStatusCode.OK);
        await _owner.PostAsync(Gym("trainers"), new { trainerId = coach.Id }).ShouldBeAsync(HttpStatusCode.OK);
        await _owner.PostAsync(Gym("staff"), new { userId = manager.Id, role = "Manager" }).ShouldBeAsync(HttpStatusCode.OK);

        await EventuallyBelongsAsync(member, _gymId, UserRole.Trainee);
        await EventuallyBelongsAsync(coach, _gymId, UserRole.Trainer);
        await EventuallyBelongsAsync(manager, _gymId, UserRole.GymStaff);
        (await TokenClaimsAsync(member, "gymId")).Should().Equal(_gymId.ToString());
        (await TokenClaimsAsync(manager, "staffSubRole")).Should().Equal("Manager");
        (await TokenClaimsAsync(coach, "staffSubRole")).Should().BeEmpty();
        var saved = (await AccountSeed.FindAsync(Factory.Services, member.Id))!.GymMemberships.Single();
        (saved.MemberNumber, saved.Section).Should().Be(("0001", "Ladies"), "the QR code shows the number the desk gave");
    }

    [Fact]
    public async Task Someone_who_belongs_to_another_gym_stays_there()
    {
        var otherGym = Guid.NewGuid();
        var member = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainee, u => u.LinkToGym(new() { GymId = otherGym, Role = UserRole.Trainee, MemberNumber = "5" }));
        var staff = await AccountSeed.CreateAsync(Factory.Services, UserRole.GymStaff, u => u.LinkToGym(new() { GymId = otherGym, Role = UserRole.GymStaff }));
        var coach = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainer, u => u.LinkToGym(new() { GymId = otherGym, Role = UserRole.Trainer }));
        var last = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainee);

        await _owner.PostAsync(Gym("members"), new { userId = member.Id });
        await _owner.PostAsync(Gym("staff"), new { userId = staff.Id, role = "Receptionist" });
        await _owner.PostAsync(Gym("trainers"), new { trainerId = coach.Id });
        await _owner.PostAsync(Gym("members"), new { userId = last.Id });

        await EventuallyBelongsAsync(last, _gymId, UserRole.Trainee); // messages are delivered in order
        (await MembershipsAsync(member)).Should().Equal((otherGym, UserRole.Trainee, true));
        (await MembershipsAsync(staff)).Should().Equal((otherGym, UserRole.GymStaff, true));
        (await MembershipsAsync(coach)).Should().Equal((otherGym, UserRole.Trainer, true));
    }

    [Fact]
    public async Task A_member_the_gym_removed_can_join_another_gym_and_come_back_with_their_number()
    {
        var member = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainee);
        await _owner.PostAsync(Gym("members"), new { userId = member.Id, memberNumber = "7824" }).ShouldBeAsync(HttpStatusCode.OK);
        await EventuallyBelongsAsync(member, _gymId, UserRole.Trainee);

        await _owner.DeleteAsync(Gym($"members/{member.Id}")).ShouldBeAsync(HttpStatusCode.NoContent);
        await ApiCalls.EventuallyAsync(async () => !(await MembershipsAsync(member)).Any(m => m.IsActive), "their account lets go of the gym");
        (await TokenClaimsAsync(member, "gymId")).Should().BeEmpty();

        var otherGym = (await GymSeed.ActiveGymAsync(Factory.Services)).Id;
        await CreateStaffClient(gymId: otherGym).PostAsync("api/v1/identity/users/staff-link-existing", new { phone = member.PhoneNumber.Value })
            .ShouldBeAsync(HttpStatusCode.Created);
        (await TokenClaimsAsync(member, "gymId")).Should().Equal(otherGym.ToString());

        await CreateGymOwnerClient(gymId: otherGym).DeleteAsync($"api/v1/gyms/{otherGym}/members/{member.Id}").ShouldBeAsync(HttpStatusCode.NoContent);
        await ApiCalls.EventuallyAsync(async () => !(await MembershipsAsync(member)).Any(m => m.IsActive), "they left the second gym too");
        var back = await (await CreateStaffClient(gymId: _gymId).PostAsync(
            "api/v1/identity/users/staff-link-existing", new { phone = member.PhoneNumber.Value })).DataAsync(HttpStatusCode.Created);
        back.GetProperty("memberNumber").GetString().Should().Be("7824");
        back.GetProperty("email").GetString().Should().Be(member.Email.Value, "the desk tells them what to sign in with");
        $"{back.GetProperty("firstName")} {back.GetProperty("lastName")}".Should().Be($"{member.FirstName} {member.LastName}");
    }

    private async Task<(string LastName, string Email, string Phone)> LookUpAsync(Guid gymId, User person)
    {
        var found = await (await CreateStaffClient(gymId: gymId)
            .GetAsync($"api/v1/identity/users/staff-lookup?phone={Uri.EscapeDataString(person.PhoneNumber.Value)}")).DataAsync();
        return (found.GetProperty("lastName").GetString()!, found.GetProperty("email").GetString()!, found.GetProperty("phone").GetString()!);
    }

    // The desk only has to know "is this the person standing here?". Trying phone numbers one after the
    // other read out the full names and email addresses of every other gym's clients.
    [Fact]
    public async Task A_desk_checking_a_phone_sees_who_it_is_but_not_another_gyms_client_in_full()
    {
        var member = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainee, u => u.LinkToGym(new() { GymId = _gymId, Role = UserRole.Trainee, MemberNumber = "5" }));

        (await LookUpAsync(_gymId, member)).Should().Be((member.LastName, member.Email.Value, member.PhoneNumber.Value));

        var stranger = await LookUpAsync(Guid.NewGuid(), member);
        stranger.Should().Be(($"{member.LastName[0]}.", $"{member.Email.Value[0]}***@{member.Email.Value.Split('@')[1]}", member.PhoneNumber.Value));
    }

    // They changed their number: the desk has the new one and the email they always had.
    [Fact]
    public async Task Someone_whose_phone_is_new_is_added_by_the_email_they_had()
    {
        var member = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainee);
        var desk = CreateStaffClient(gymId: _gymId);
        const string newPhone = "01099990001";

        var found = await (await desk.GetAsync($"api/v1/identity/users/staff-lookup?phone={newPhone}&email={Uri.EscapeDataString(member.Email.Value)}")).DataAsync();
        found.GetProperty("phone").GetString().Should().StartWith("***", "it is not the number the desk typed");

        var added = await (await desk.PostAsync("api/v1/identity/users/staff-link-existing", new { phone = newPhone, email = member.Email.Value })).DataAsync(HttpStatusCode.Created);
        added.GetProperty("userId").GetGuid().Should().Be(member.Id);
    }

    [Fact]
    public async Task An_owner_account_whose_gym_was_approved_can_open_the_gym()
    {
        var owner = await AccountSeed.CreateAsync(Factory.Services, UserRole.GymOwner);
        var gymId = (await (await CreateAdminClient().PostAsync("api/v1/gyms", new
        {
            ownerId = owner.Id,
            name = $"Owner's Gym {Guid.NewGuid():N}",
            address = new { street = "1", city = "Cairo", state = "Cairo", country = "Egypt", zipCode = "11511" },
            contact = new { phone = "+201234567890", email = "gym@test.com" }
        })).DataAsync(HttpStatusCode.Created)).GetGuid();
        await GymSeed.RegisterAsync(Factory.Services, owner.Id, gymId);

        await ApiCalls.EventuallyAsync(async () => (await AccountSeed.FindAsync(Factory.Services, owner.Id))!.OwnerId.HasValue,
            "the account becomes an owner's account");

        var signIn = await (await HttpClient.PostAsync("api/v1/identity/login", new { email = owner.Email.Value, AccountSeed.Password })).DataAsync();
        signIn.GetProperty("user").GetProperty("ownedGyms").EnumerateArray().Select(g => g.GetProperty("gymId").GetGuid()).Should().Equal(gymId);
        using var scope = Factory.Services.CreateScope();
        (await scope.ServiceProvider.GetRequiredService<IdentityDbContext>().Owners.SingleAsync(o => o.UserId == owner.Id))
            .CompanyName.Should().Be("Mona Adel");
    }

    [Fact]
    public async Task Nobody_gets_into_a_gym_with_its_code_alone()
    {
        var code = Guid.NewGuid().ToString("N")[..6].ToUpperInvariant();
        await GymSeed.RegisterAsync(Factory.Services, Guid.NewGuid(), _gymId, code);
        var coach = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainer);

        (await JoinAsync(coach, "NOCODE").ErrorCodeAsync()).Should().Be("Gyms.GymCodeNotFound");
        await JoinAsync(coach, "").ShouldBeAsync(HttpStatusCode.BadRequest);

        // Every member can see the code, anyone can open a coach account, and a coach of the gym reads its member list.
        await JoinShouldBeRefusedAsync(UserRole.Trainer, code.ToLowerInvariant(), "User.MustBeAddedByGym.Forbidden");
        await JoinShouldBeRefusedAsync(UserRole.GymStaff, code, "User.MustBeAddedByGym.Forbidden");
        await JoinShouldBeRefusedAsync(UserRole.GymOwner, code, "User.MustBeAddedByGym.Forbidden");
        await JoinShouldBeRefusedAsync(UserRole.Trainee, code, "User.TraineeMustUseStaffCreate");
    }

    private async Task JoinShouldBeRefusedAsync(UserRole role, string code, string reason)
    {
        var account = await AccountSeed.CreateAsync(Factory.Services, role);
        (await JoinAsync(account, code).ErrorCodeAsync()).Should().Be(reason);
        (await MembershipsAsync(account)).Should().BeEmpty();
    }

    private Task<HttpResponseMessage> JoinAsync(User user, string gymCode) =>
        CreateAuthenticatedClient(new TestPrincipal("any") { UserId = user.Id }).PostAsync("api/v1/identity/link-gym", new { gymCode });
}
