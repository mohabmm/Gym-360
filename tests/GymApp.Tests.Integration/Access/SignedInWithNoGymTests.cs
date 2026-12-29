using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.RegularExpressions;
using GymApp.Common.Application.Tenancy;
using GymApp.Modules.Gyms.Domain.ValueObjects;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Tests.Integration.Abstractions;
using GymApp.Tests.Integration.HardTenancy;

namespace GymApp.Tests.Integration.Access;

/// <summary>
/// Somebody the gym took off its list signs in, and their sign-in names no gym any more; an owner who has not
/// picked a gym yet is the same. The pages of a gym then looked in tables that do not exist, and the member
/// read "something went wrong" on their packages and notices.
/// </summary>
public sealed class SignedInWithNoGymTests : HardTenancyTest
{
    private static readonly Regex ChangesTheAccount = new("^(POST|PUT|PATCH|DELETE) /api/v1/(identity|admin|owners?)/|/ci/");

    public SignedInWithNoGymTests(HardTenancyWebAppFactory factory) : base(factory) { }

    [Theory]
    [InlineData("member")]
    [InlineData("coach")]
    [InlineData("desk")]
    [InlineData("owner")]
    public async Task No_page_answers_with_a_server_error(string who)
    {
        var gym = await BusyGym.FillAsync(Factory, await OpenGymAsync("Busy Gym"));
        var person = ClientFor(who switch
        {
            "member" => SignedIn.Member(gym.Member),
            "coach" => SignedIn.Coach(gym.Coach),
            "desk" => SignedIn.Desk("Receptionist"),
            _ => SignedIn.Owner(gym.Owner),
        });

        var answers = new List<string>();
        foreach (var address in ServerAddress.AllOf(Factory.Services).Where(address => !ChangesTheAccount.IsMatch(address.ToString())))
            answers.Add($"{address}: {await address.AskAsync(person, gym)}");

        answers.Should().HaveCountGreaterThan(100);
        string.Join('\n', answers.Where(answer => Regex.IsMatch(answer, @": .*\b5\d\d"))).Should().BeEmpty();
    }

    // As it really happens: the gym takes them off its list, and the phone signs in again.
    [Fact]
    public async Task A_member_the_gym_took_off_its_list_reads_their_notices_and_is_told_why_the_rest_is_closed()
    {
        var gym = await OpenGymAsync("Their Gym");
        await RunJobAsync("ProcessOutboxMessagesJob");
        var member = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainee, u => u.LinkToGym(new() { GymId = gym.GymId, Role = UserRole.Trainee, MemberNumber = "M-1" }));
        await ChangeGymAsync(gym, row => row.AddMember(new MemberId(member.Id)));
        var owner = ClientFor(SignedIn.Owner(gym.OwnerId) with { GymId = gym.GymId, SchemaPrefix = gym.SchemaPrefix });
        (await owner.DeleteAsync($"api/v1/gyms/{gym.GymId}/members/{member.Id}")).EnsureSuccessStatusCode();
        await RunJobAsync("ProcessOutboxMessagesJob");

        var phone = await SignInAsync(member, gym);

        await GetDataAsync(phone, "api/v1/communication/notifications?page=1&pageSize=5");
        await GetDataAsync(phone, $"api/v1/progress/body-metrics?gymId={gym.GymId}");
        var packages = await phone.GetAsync("api/v1/billing/me/packages?status=All");
        (packages.StatusCode, await packages.ErrorCodeAsync()).Should().Be((HttpStatusCode.Forbidden, "NOT_A_MEMBER_OF_GYM"));
        (await phone.GetAsync($"api/v1/gyms/{gym.GymId}/announcements")).StatusCode.Should().Be(HttpStatusCode.NotFound, "the gym's own pages are for its members");
        (await phone.PutAsJsonAsync("api/v1/communication/notifications/read-all", new { })).StatusCode.Should().Be(HttpStatusCode.Forbidden);
    }

    private async Task<HttpClient> SignInAsync(User member, GymRegistration gym)
    {
        var phone = Factory.CreateClient();
        var session = await DataAsync(await phone.PostAsJsonAsync("api/v1/identity/login", new { email = member.Email.Value, password = AccountSeed.Password }));
        phone.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", session.GetProperty("accessToken").GetString());
        phone.DefaultRequestHeaders.Add("X-Gym-Id", gym.GymId.ToString());
        return phone;
    }

    [Fact]
    public async Task An_owner_who_did_not_pick_a_gym_yet_reads_the_one_the_page_names_when_it_is_theirs()
    {
        var (mine, someoneElses) = (await OpenGymAsync("Mine"), await OpenGymAsync("Not mine"));
        await RunJobAsync("ProcessOutboxMessagesJob");
        async Task<HttpStatusCode> NoticesOfAsync(GymRegistration gym)
        {
            var site = ClientFor(SignedIn.Owner(mine.OwnerId));
            site.DefaultRequestHeaders.Add("X-Gym-Id", gym.GymId.ToString());
            return (await site.GetAsync("api/v1/communication/notifications?page=1&pageSize=5")).StatusCode;
        }

        (await NoticesOfAsync(mine)).Should().Be(HttpStatusCode.OK);
        (await NoticesOfAsync(someoneElses)).Should().Be(HttpStatusCode.Forbidden);
    }
}
