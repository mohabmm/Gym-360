using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.RegularExpressions;
using GymApp.Common.Application.Tenancy;
using GymApp.Modules.Communication.Domain.Entities;
using GymApp.Modules.Communication.Domain.Enums;
using GymApp.Modules.Communication.Domain.ValueObjects;
using GymApp.Modules.Communication.Infrastructure.Data;
using GymApp.Modules.Gyms.Domain.ValueObjects;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Tests.Integration.Abstractions;
using GymApp.Tests.Integration.HardTenancy;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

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

        await NoticeAsync(gym, member.Id, "Your coach wrote to you");
        (await NoticesOfAsync(phone)).Should().Contain("Your coach wrote to you");
        await GetDataAsync(phone, $"api/v1/progress/body-metrics?gymId={gym.GymId}");
        var packages = await phone.GetAsync("api/v1/billing/me/packages?status=All");
        (packages.StatusCode, await packages.ErrorCodeAsync()).Should().Be((HttpStatusCode.Forbidden, "NOT_A_MEMBER_OF_GYM"));
        (await phone.GetAsync($"api/v1/gyms/{gym.GymId}/announcements")).StatusCode.Should().Be(HttpStatusCode.NotFound, "the gym's own pages are for its members");
        (await phone.PutAsJsonAsync("api/v1/communication/notifications/read-all", new { })).StatusCode.Should().NotBe(HttpStatusCode.InternalServerError);
        (await UnreadAsync(gym, member.Id)).Should().BeGreaterThan(0, "somebody who left reads the gym's tables and changes nothing in them");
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
        await NoticeAsync(mine, mine.OwnerId, "From my gym");
        await NoticeAsync(someoneElses, mine.OwnerId, "From somebody else's gym");
        HttpClient SiteOf(GymRegistration gym)
        {
            var site = ClientFor(SignedIn.Owner(mine.OwnerId));
            site.DefaultRequestHeaders.Add("X-Gym-Id", gym.GymId.ToString());
            return site;
        }

        (await NoticesOfAsync(SiteOf(mine))).Should().Contain("From my gym");
        (await NoticesOfAsync(SiteOf(someoneElses))).Should().NotContain("From");
    }

    /// <summary>The bell's answer as it is, a refusal too; never a fault of the server.</summary>
    private static async Task<string> NoticesOfAsync(HttpClient client)
    {
        var answer = await client.GetAsync("api/v1/communication/notifications?page=1&pageSize=5");
        answer.StatusCode.Should().BeOneOf(HttpStatusCode.OK, HttpStatusCode.Forbidden);
        return await answer.Content.ReadAsStringAsync();
    }

    private async Task NoticeAsync(GymRegistration gym, Guid person, string title)
    {
        using var scope = Factory.ScopeFor(gym);
        var communication = scope.ServiceProvider.GetRequiredService<CommunicationDbContext>();
        communication.Notifications.Add(Notification.Create(
            new NotificationDetails { UserId = person, Type = NotificationType.General, GymId = gym.GymId }, title, "…"));
        await communication.SaveChangesAsync();
    }

    private async Task<int> UnreadAsync(GymRegistration gym, Guid person)
    {
        using var scope = Factory.ScopeFor(gym);
        return await scope.ServiceProvider.GetRequiredService<CommunicationDbContext>().Notifications.CountAsync(n => n.UserId == person && !n.IsRead);
    }
}
