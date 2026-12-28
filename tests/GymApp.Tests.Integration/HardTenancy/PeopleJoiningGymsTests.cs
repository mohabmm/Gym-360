using System.IdentityModel.Tokens.Jwt;
using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Common.Application.Tenancy;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Domain.Repositories;
using GymApp.Modules.Identity.Domain.ValueObjects;
using GymApp.Tests.Integration.Abstractions;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.HardTenancy;

/// <summary>Adding people to a gym at the desk, and that they then sign in to that gym and to no other.</summary>
public sealed class PeopleJoiningGymsTests : HardTenancyTest
{
    public PeopleJoiningGymsTests(HardTenancyWebAppFactory factory) : base(factory) { }

    private sealed record Person(string Phone, string Email)
    {
        /// <summary>What they sign in with: for a new member, the one reception was told.</summary>
        public string Password { get; init; } = string.Empty;

        public static Person New() => new($"+2010{Random.Shared.Next(10_000_000, 99_999_999)}", $"p-{Guid.NewGuid():N}@test.com");
    }

    private async Task<(Guid Id, Person Person)> AddMemberAsync(GymRegistration gym, Person person)
    {
        var added = await StaffClient(gym).PostAsJsonAsync("api/v1/identity/users/staff-create", new
        {
            firstName = "Sara", lastName = "Member", phone = person.Phone, email = person.Email,
        });
        var member = await DataAsync(added);
        return (member.GetProperty("userId").GetGuid(), person with { Password = member.GetProperty("initialPassword").GetString()! });
    }

    private Task<HttpResponseMessage> AddReturningAsync(GymRegistration gym, Person person, string? section = null) =>
        StaffClient(gym).PostAsJsonAsync("api/v1/identity/users/staff-link-existing", new { phone = person.Phone, section });

    private async Task<HttpClient> SignInAsync(Person person, GymRegistration expectedGym)
    {
        var client = Factory.CreateClient();
        var signedIn = await DataAsync(await client.PostAsJsonAsync("api/v1/identity/login", new { email = person.Email, password = person.Password }));
        var token = signedIn.GetProperty("accessToken").GetString();
        var claims = new JwtSecurityTokenHandler().ReadJwtToken(token).Claims.ToDictionary(c => c.Type, c => c.Value);
        claims["gymId"].Should().Be(expectedGym.GymId.ToString());
        claims["schemaPrefix"].Should().Be(expectedGym.SchemaPrefix);
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", token);
        return client;
    }

    private async Task<List<Guid>> MembersAsync(GymRegistration gym) =>
        (await GetDataAsync(StaffClient(gym), $"api/v1/gyms/{gym.GymId}/members?page=1&pageSize=50"))
            .GetProperty("items").EnumerateArray().Select(m => m.GetProperty("memberId").GetGuid()).ToList();

    [Fact]
    public async Task A_member_who_left_one_gym_joins_another_with_the_same_account_and_password()
    {
        var oldOwner = Guid.NewGuid();
        var (old, current) = (await OpenGymAsync("Old", oldOwner), await OpenGymAsync("New"));
        var (member, person) = await AddMemberAsync(old, Person.New());
        await SignInAsync(person, old);

        var tooEarly = await AddReturningAsync(current, person);
        tooEarly.StatusCode.Should().Be(HttpStatusCode.Conflict, "they are still a member of the old gym");
        (await MembersAsync(current)).Should().BeEmpty();

        (await OwnerClient(oldOwner).DeleteAsync($"api/v1/gyms/{old.GymId}/members/{member}")).EnsureSuccessStatusCode();
        await RunJobAsync("ProcessOutboxMessagesJob");
        var joined = await DataAsync(await AddReturningAsync(current, person));

        joined.GetProperty("userId").GetGuid().Should().Be(member);
        joined.GetProperty("memberNumber").GetString().Should().NotBeNullOrEmpty();
        (await MembersAsync(current)).Should().Equal(member);
        (await MembersAsync(old)).Should().BeEmpty();
        await SignInAsync(person, current);
    }

    // Their membership was frozen before they left, and stayed so: the door refused them on their first day back.
    [Fact]
    public async Task A_member_who_comes_back_to_the_same_gym_starts_fresh_with_their_old_number()
    {
        var owner = Guid.NewGuid();
        var gym = await OpenGymAsync(ownerUserId: owner);
        var (member, person) = await AddMemberAsync(gym, Person.New());
        var url = $"api/v1/gyms/{gym.GymId}/members";
        var before = (await GetDataAsync(StaffClient(gym), $"{url}?page=1&pageSize=50")).GetProperty("items")[0];
        (await StaffClient(gym).PostAsync($"{url}/{member}/freeze", null)).EnsureSuccessStatusCode();
        (await OwnerClient(owner).DeleteAsync($"{url}/{member}")).EnsureSuccessStatusCode();
        await RunJobAsync("ProcessOutboxMessagesJob");

        await DataAsync(await AddReturningAsync(gym, person, section: "Ladies"));

        var back = (await GetDataAsync(StaffClient(gym), $"{url}?page=1&pageSize=50")).GetProperty("items").EnumerateArray().Single();
        back.GetProperty("memberNumber").GetString().Should().Be(before.GetProperty("memberNumber").GetString());
        back.GetProperty("section").GetString().Should().Be("Ladies");
        back.GetProperty("isFrozen").GetBoolean().Should().BeFalse();
        await DataAsync(await StaffClient(gym).PostAsJsonAsync(
            $"api/v1/gyms/{gym.GymId}/check-in", new { method = "MemberNumber", memberNumber = back.GetProperty("memberNumber").GetString() }));
    }

    [Fact]
    public async Task A_phone_nobody_has_is_said_to_be_unknown() =>
        (await AddReturningAsync(await OpenGymAsync(), Person.New())).StatusCode.Should().Be(HttpStatusCode.NotFound);

    [Theory]
    [InlineData(null, "Receptionist")]
    [InlineData("Manager", "Manager")]
    public async Task The_owner_adds_staff_who_sign_in_to_that_gym_with_their_role(string? role, string expectedRole)
    {
        var owner = Guid.NewGuid();
        var (gym, someoneElses) = (await OpenGymAsync(ownerUserId: owner), await OpenGymAsync());
        var person = Person.New() with { Password = "Desk1234!" };
        object Body(Person staff) => new
        {
            email = staff.Email, password = staff.Password, firstName = "Mona", lastName = "Desk", phone = staff.Phone, staffSubRole = role,
        };

        (await OwnerClient(owner).PostAsJsonAsync($"api/v1/gyms/{someoneElses.GymId}/staff/create", Body(Person.New() with { Password = "Desk1234!" })))
            .StatusCode.Should().Be(HttpStatusCode.NotFound);
        (await OwnerClient(owner).PostAsJsonAsync($"api/v1/gyms/{gym.GymId}/staff/create", Body(person))).EnsureSuccessStatusCode();
        (await OwnerClient(owner).PostAsJsonAsync($"api/v1/gyms/{gym.GymId}/staff/create", Body(person)))
            .IsSuccessStatusCode.Should().BeFalse("the email is taken");

        var desk = await SignInAsync(person, gym);
        var staff = await GetDataAsync(desk, $"api/v1/gyms/{gym.GymId}/staff");
        staff.ToString().Should().Contain(expectedRole);
        (await desk.GetAsync($"api/v1/gyms/{someoneElses.GymId}/staff")).StatusCode.Should().Be(HttpStatusCode.Forbidden);
    }

    /// <summary>A gym that goes by its own plan, on Free: one coach, one desk account, 25 members.</summary>
    private async Task<GymRegistration> OpenFreeGymAsync(Guid owner)
    {
        var gym = await OpenGymAsync("Free", owner);
        await RunJobAsync("ProcessOutboxMessagesJob");
        var free = (await GetDataAsync(AdminClient(), "api/v1/admin/plans")).EnumerateArray()
            .Single(p => p.GetProperty("code").GetString() == "free").GetProperty("id").GetGuid();
        (await AdminClient().PutAsJsonAsync($"api/v1/admin/feature-flags/gyms/{gym.GymId}/preset", new { presetCode = "business" })).EnsureSuccessStatusCode();
        (await AdminClient().PutAsJsonAsync($"api/v1/admin/gyms/{gym.GymId}/subscription/plan", new { planId = free, reason = "Small gym" })).EnsureSuccessStatusCode();
        return gym;
    }

    private Task<HttpResponseMessage> AddDeskAsync(GymRegistration gym, Guid owner, Person person) =>
        OwnerClient(owner).PostAsJsonAsync($"api/v1/gyms/{gym.GymId}/staff/create", new
        {
            email = person.Email, password = AccountSeed.Password, firstName = "Mona", lastName = "Desk", phone = person.Phone,
        });

    private Task<HttpResponseMessage> CreateCoachAsync(GymRegistration gym, Person person) =>
        StaffClient(gym).PostAsJsonAsync("api/v1/identity/users/staff-create-trainer", new
        {
            firstName = "Omar", lastName = "Coach", phone = person.Phone, email = person.Email,
        });

    private async Task AssertPlanIsFullAsync(HttpResponseMessage refused, Person person)
    {
        refused.StatusCode.Should().Be(HttpStatusCode.Forbidden);
        (await refused.Content.ReadAsStringAsync()).Should().Contain("PLAN.LIMIT_EXCEEDED");
        using var scope = Factory.Services.CreateScope();
        (await scope.ServiceProvider.GetRequiredService<IUserRepository>().GetByEmailAsync(Email.Create(person.Email).Value))
            .Should().BeNull("somebody the plan has no room for gets no way into the gym");
    }

    // The refusal came after the account was made: a desk account nobody could see in the staff list
    // signed in and read every member of the gym.
    [Fact]
    public async Task Somebody_the_plan_has_no_room_for_gets_no_account_in_the_gym()
    {
        var owner = Guid.NewGuid();
        var gym = await OpenFreeGymAsync(owner);
        var (coach, desk) = (Person.New(), Person.New());
        var coachId = (await DataAsync(await CreateCoachAsync(gym, Person.New()))).GetProperty("userId").GetGuid();
        (await StaffClient(gym).PostAsJsonAsync($"api/v1/gyms/{gym.GymId}/trainers", new { trainerId = coachId })).EnsureSuccessStatusCode();
        (await AddDeskAsync(gym, owner, Person.New())).EnsureSuccessStatusCode();

        await AssertPlanIsFullAsync(await CreateCoachAsync(gym, coach), coach);
        await AssertPlanIsFullAsync(await AddDeskAsync(gym, owner, desk), desk);

        for (var i = 0; i < 25; i++)
            await AddMemberAsync(gym, Person.New());
        var member = Person.New();
        await AssertPlanIsFullAsync(await StaffClient(gym).PostAsJsonAsync("api/v1/identity/users/staff-create", new
        {
            firstName = "Sara", lastName = "Member", phone = member.Phone, email = member.Email,
        }), member);
    }

    [Fact]
    public async Task Staff_of_a_gym_that_is_gone_can_still_sign_in_and_see_nothing()
    {
        await OpenGymAsync();
        var gone = Guid.NewGuid();
        var staff = await AccountSeed.CreateAsync(Factory.Services, UserRole.GymStaff, user => user.LinkToGym(new() { GymId = gone, Role = UserRole.GymStaff }));
        var client = Factory.CreateClient();

        var signedIn = await DataAsync(await client.PostAsJsonAsync("api/v1/identity/login", new { email = staff.Email.Value, password = AccountSeed.Password }));
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", signedIn.GetProperty("accessToken").GetString());

        (await client.GetAsync($"api/v1/gyms/{gone}/members?page=1&pageSize=20")).StatusCode.Should().Be(HttpStatusCode.NotFound);
    }

    private Task<HttpClient> SignInAsync(User user) => SignInAsync(user.Email.Value);

    private async Task<HttpClient> SignInAsync(string email)
    {
        var client = Factory.CreateClient();
        var signedIn = await DataAsync(await client.PostAsJsonAsync("api/v1/identity/login", new { email, password = AccountSeed.Password }));
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", signedIn.GetProperty("accessToken").GetString());
        return client;
    }

    // The coach belongs to no gym yet, so their own request has no gym's tables to write to.
    [Fact]
    public async Task A_new_owner_signs_in_and_finds_their_first_gym_and_only_one()
    {
        await OpenGymAsync("Someone else's");
        var email = $"owner-{Guid.NewGuid():N}@test.com";
        await DataAsync(await AdminClient().PostAsJsonAsync("api/v1/admin/owners", new
        {
            email, password = AccountSeed.Password, firstName = "Hany", lastName = "Owner", companyName = " Hany Fitness ", billingEmail = email,
        }));
        await RunJobAsync("ProcessOutboxMessagesJob");
        await RunJobAsync("ProcessOutboxMessagesJob");

        var me = await GetDataAsync(await SignInAsync(email), "api/v1/identity/me");

        me.GetProperty("ownedGyms").EnumerateArray().Select(g => g.GetProperty("name").GetString()).Should().Equal("Hany Fitness");
    }
}
