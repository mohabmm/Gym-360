using System.IdentityModel.Tokens.Jwt;
using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Common.Application.Tenancy;

namespace GymApp.Tests.Integration.HardTenancy;

/// <summary>Adding people to a gym at the desk, and that they then sign in to that gym and to no other.</summary>
public sealed class PeopleJoiningGymsTests : HardTenancyTest
{
    private const string FirstPassword = "12345678";

    public PeopleJoiningGymsTests(HardTenancyWebAppFactory factory) : base(factory) { }

    private sealed record Person(string Phone, string Email)
    {
        public static Person New() => new($"+2010{Random.Shared.Next(10_000_000, 99_999_999)}", $"p-{Guid.NewGuid():N}@test.com");
    }

    private async Task<Guid> AddMemberAsync(GymRegistration gym, Person person)
    {
        var added = await StaffClient(gym).PostAsJsonAsync("api/v1/identity/users/staff-create", new
        {
            firstName = "Sara", lastName = "Member", phone = person.Phone, email = person.Email,
        });
        return (await DataAsync(added)).GetProperty("userId").GetGuid();
    }

    private Task<HttpResponseMessage> AddReturningAsync(GymRegistration gym, string phone) =>
        StaffClient(gym).PostAsJsonAsync("api/v1/identity/users/staff-link-existing", new { phone });

    private async Task<HttpClient> SignInAsync(string email, string password, GymRegistration expectedGym)
    {
        var client = Factory.CreateClient();
        var signedIn = await DataAsync(await client.PostAsJsonAsync("api/v1/identity/login", new { email, password }));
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
        var person = Person.New();
        var member = await AddMemberAsync(old, person);
        await SignInAsync(person.Email, FirstPassword, old);

        var tooEarly = await AddReturningAsync(current, person.Phone);
        tooEarly.StatusCode.Should().Be(HttpStatusCode.Conflict, "they are still a member of the old gym");
        (await MembersAsync(current)).Should().BeEmpty();

        (await OwnerClient(oldOwner).DeleteAsync($"api/v1/gyms/{old.GymId}/members/{member}")).EnsureSuccessStatusCode();
        // Closing the account's place in the old gym is the Identity module's job (tested there).
        await ExecuteSqlAsync($"UPDATE [identity].user_gym_memberships SET is_active = 0 WHERE UserId = '{member}'");
        var joined = await DataAsync(await AddReturningAsync(current, person.Phone));

        joined.GetProperty("userId").GetGuid().Should().Be(member);
        joined.GetProperty("memberNumber").GetString().Should().NotBeNullOrEmpty();
        (await MembersAsync(current)).Should().Equal(member);
        (await MembersAsync(old)).Should().BeEmpty();
        await SignInAsync(person.Email, FirstPassword, current);
    }

    [Fact]
    public async Task A_phone_nobody_has_is_said_to_be_unknown() =>
        (await AddReturningAsync(await OpenGymAsync(), Person.New().Phone)).StatusCode.Should().Be(HttpStatusCode.NotFound);

    [Theory]
    [InlineData(null, "Receptionist")]
    [InlineData("Manager", "Manager")]
    public async Task The_owner_adds_staff_who_sign_in_to_that_gym_with_their_role(string? role, string expectedRole)
    {
        var owner = Guid.NewGuid();
        var (gym, someoneElses) = (await OpenGymAsync(ownerUserId: owner), await OpenGymAsync());
        var person = Person.New();
        object Body(string email) => new
        {
            email, password = "Desk1234!", firstName = "Mona", lastName = "Desk", phone = person.Phone, staffSubRole = role,
        };

        (await OwnerClient(owner).PostAsJsonAsync($"api/v1/gyms/{someoneElses.GymId}/staff/create", Body(Person.New().Email)))
            .StatusCode.Should().Be(HttpStatusCode.NotFound);
        (await OwnerClient(owner).PostAsJsonAsync($"api/v1/gyms/{gym.GymId}/staff/create", Body(person.Email))).EnsureSuccessStatusCode();
        (await OwnerClient(owner).PostAsJsonAsync($"api/v1/gyms/{gym.GymId}/staff/create", Body(person.Email)))
            .IsSuccessStatusCode.Should().BeFalse("the email is taken");

        var desk = await SignInAsync(person.Email, "Desk1234!", gym);
        var staff = await GetDataAsync(desk, $"api/v1/gyms/{gym.GymId}/staff");
        staff.ToString().Should().Contain(expectedRole);
        (await desk.GetAsync($"api/v1/gyms/{someoneElses.GymId}/staff")).StatusCode.Should().Be(HttpStatusCode.Forbidden);
    }
}
