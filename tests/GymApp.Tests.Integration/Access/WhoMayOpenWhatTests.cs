using System.Net.Http.Json;
using System.Text.Json.Nodes;
using System.Text.RegularExpressions;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Application.Tenancy;
using GymApp.Common.Infrastructure.Authentication;
using GymApp.Tests.Architecture.Forms;
using GymApp.Tests.Integration.HardTenancy;
using Microsoft.AspNetCore.Http.Metadata;
using Microsoft.AspNetCore.Routing;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.Access;

/// <summary>
/// Every address of the server, tried by everybody: someone not signed in, the member it is about, another
/// member, their coach, another coach, the desk, the manager, the owner, all of these from another gym, and
/// the platform's own analyst, support and super admin. The answers are agreed in the files in Approved: a page
/// that opens for one more kind of person, or stops opening for one, changes a line there.
/// </summary>
public sealed class WhoMayOpenWhatTests : HardTenancyTest
{
    private const string HowToApprove =
        "someone may now open more, or less, than was agreed. If it is meant, run this test with APPROVE_ACCESS=1 and commit the file";

    // Being rebuilt by their own team, or ends the account that asks.
    private static readonly Regex LeftOut = new("/nutrition/|/progress/(photos|stories)|owners?/stories|^DELETE /api/v1/identity/account|/ci/");

    public WhoMayOpenWhatTests(HardTenancyWebAppFactory factory) : base(factory) { }

    private sealed record Address(string Method, string Path, IReadOnlyList<string> Questions, Type? Form)
    {
        public override string ToString() => $"{Method} {Path}";
    }

    /// <summary>* = the answer names the member (their id or phone).</summary>
    [Fact]
    public Task Reading() => AgreedAsync("reading.txt", address => address.Method == "GET");

    /// <summary>With a form filled in about the member. What is said no to is one thing; who is let in is what counts.</summary>
    [Fact]
    public Task Changing() => AgreedAsync("changing.txt", address => address.Method != "GET");

    private async Task AgreedAsync(string name, Func<Address, bool> chosen)
    {
        var gym = await GymWithEverythingOnAsync();
        var people = PeopleAround(gym, await OpenGymAsync("Another Gym"));
        var lines = new List<string> { "address: " + string.Join(", ", people.Select(person => person.Name)) };
        foreach (var address in Addresses().Where(chosen))
        {
            var answers = new List<string>();
            foreach (var person in people)
                answers.Add(await AskAsync(person.Client, address, gym));
            lines.Add($"{address}: {string.Join(' ', answers)}");
        }

        lines.Where(line => Regex.IsMatch(line, ": .*\\b5\\d\\d")).Should().BeEmpty("a wrong or empty question is answered, never a server error");
        Agreed(name, string.Join('\n', lines) + "\n");
    }

    private static void Agreed(string name, string answers)
    {
        var folder = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(folder.FullName, "GymApp.sln")))
            folder = folder.Parent!;
        var file = Path.Combine(folder.FullName, "tests/GymApp.Tests.Integration/Access/Approved", name);
        if (Environment.GetEnvironmentVariable("APPROVE_ACCESS") == "1")
            File.WriteAllText(file, answers);
        answers.Split('\n').Should().Equal(File.Exists(file) ? File.ReadAllText(file).ReplaceLineEndings("\n").Split('\n') : [], HowToApprove);
    }

    /// <summary>A page that is switched off refuses everybody, and would hide whom it lets in.</summary>
    private async Task<BusyGym> GymWithEverythingOnAsync()
    {
        // The platform's people are given the first gym's tables when an address names no gym; as in
        // real life, and whatever test ran before this one, that is not the gym asked about.
        await OpenGymAsync("The first gym");
        var gym = await BusyGym.FillAsync(Factory, await OpenGymAsync("Busy Gym"));
        await RunJobAsync("ProcessOutboxMessagesJob"); // puts the gym on its plan
        using var scope = Factory.Services.CreateScope();
        var flags = scope.ServiceProvider.GetRequiredService<IFeatureFlagAdminService>();
        foreach (var flag in (await flags.GetGymAsync(gym.Id)).Value.Flags.Where(flag => !flag.Enabled))
            await flags.SetOverrideAsync(gym.Id, new FlagOverrideChange(flag.Feature.Key, true, null), new AdminActor(Guid.NewGuid(), "test"));
        return gym;
    }

    private (string Name, HttpClient Client)[] PeopleAround(BusyGym gym, GymRegistration other) =>
    [
        ("nobody", Factory.CreateClient()),
        ("the member", InGym(gym.Gym, "trainee", gym.Member)),
        ("another member", InGym(gym.Gym, "trainee", gym.OtherMember)),
        ("their coach", InGym(gym.Gym, "trainer", gym.Coach)),
        ("another coach", InGym(gym.Gym, "trainer", gym.OtherCoach)),
        ("other gym: member", InGym(other, "trainee", Guid.NewGuid())),
        ("other gym: coach", InGym(other, "trainer", Guid.NewGuid())),
        ("other gym: desk", Desk(other, "Receptionist")),
        ("other gym: owner", Owner(other)),
        ("the desk", Desk(gym.Gym, "Receptionist")),
        ("the manager", Desk(gym.Gym, "Manager")),
        ("the owner", Owner(gym.Gym)),
        ("analyst", Platform("analyst")),
        ("support", Platform("support")),
        ("super admin", AdminClient()),
    ];

    private HttpClient InGym(GymRegistration gym, string role, Guid person) =>
        ClientFor(new AccessTokenClaims(person, $"{role}@test.com", role) { GymId = gym.GymId, SchemaPrefix = gym.SchemaPrefix });

    private HttpClient Desk(GymRegistration gym, string subRole) =>
        ClientFor(new AccessTokenClaims(Guid.NewGuid(), "desk@test.com", "gym_staff")
        {
            GymId = gym.GymId, SchemaPrefix = gym.SchemaPrefix, StaffRole = "staff", StaffSubRole = subRole, PrincipalType = "GymStaff",
        });

    /// <summary>An owner who has picked the gym, as both the site and the app make them do.</summary>
    private HttpClient Owner(GymRegistration gym) =>
        ClientFor(new AccessTokenClaims(gym.OwnerId, "owner@test.com", "gym_owner")
        {
            GymId = gym.GymId, SchemaPrefix = gym.SchemaPrefix, StaffRole = "owner", PrincipalType = "Owner",
        });

    private HttpClient Platform(string role) =>
        ClientFor(new AccessTokenClaims(Guid.NewGuid(), $"{role}@test.com", "admin") { AdminRole = role, PrincipalType = "PlatformAdmin" });

    private List<Address> Addresses() =>
        (from endpoint in Factory.Services.GetRequiredService<EndpointDataSource>().Endpoints.OfType<RouteEndpoint>()
         from method in endpoint.Metadata.GetMetadata<HttpMethodMetadata>()?.HttpMethods ?? []
         let handler = endpoint.Metadata.GetMetadata<System.Reflection.MethodInfo>()
         select new Address(method, "/" + endpoint.RoutePattern.RawText!.Trim('/'), handler?.GetParameters().Select(p => p.Name!).ToList() ?? [],
             endpoint.Metadata.GetMetadata<IAcceptsMetadata>()?.RequestType))
        .Where(address => address.Path.StartsWith("/api/v1") && !LeftOut.IsMatch(address.ToString()))
        .OrderBy(address => address.Path, StringComparer.Ordinal).ThenBy(address => address.Method, StringComparer.Ordinal).ToList();

    private static async Task<string> AskAsync(HttpClient client, Address address, BusyGym gym)
    {
        // What the platform does to a whole gym (close it, switch its plan) is asked about a gym that is not
        // there, and taking a member off the list about somebody who is not on it: the rest needs both.
        var isAboutTheGymItself = address.Method != "GET" && address.Path.Contains("/admin/");
        Guid? Known(string name) => isAboutTheGymItself || (address.Method == "DELETE" && name == "memberId") ? null : IdOf(name, gym);

        var path = Regex.Replace(address.Path, @"\{(?<name>\w+)[^{}]*(\{[^}]*\}[^{}]*)*\}", part => Known(part.Groups["name"].Value) is { } id ? id.ToString() : Other(part.Value));
        var questions = address.Questions.Where(name => !address.Path.Contains($"{{{name}"))
            .Select(name => (name, answer: IdOf(name, gym)?.ToString() ?? AnswerTo(name))).Where(question => question.answer is not null);
        var request = new HttpRequestMessage(
            new HttpMethod(address.Method), $"{path}?{string.Join('&', questions.Select(question => $"{question.name}={question.answer}"))}");
        request.Headers.Add("X-Gym-Id", gym.Id.ToString());
        if (address.Method != "GET")
            request.Content = JsonContent.Create(FormAbout(address.Form, gym));
        using var response = await client.SendAsync(request);
        return $"{(int)response.StatusCode}{(address.Method == "GET" && await NamesTheMemberAsync(response, gym) ? "*" : "")}";
    }

    private static async Task<bool> NamesTheMemberAsync(HttpResponseMessage response, BusyGym gym)
    {
        var answer = await response.Content.ReadAsStringAsync();
        return response.IsSuccessStatusCode && (answer.Contains(gym.Member.ToString()) || answer.Contains(gym.MemberPhone.TrimStart('+')));
    }

    private static JsonObject FormAbout(Type? form, BusyGym gym)
    {
        if (form is null || !form.IsClass || form.Namespace?.StartsWith("GymApp") != true)
            return [];
        var answers = FormSamples.Of(form);
        foreach (var question in answers.Select(answer => answer.Key).Where(name => IdOf(name, gym) is not null).ToList())
            answers[question] = IdOf(question, gym).ToString();
        // The session must have begun already, at whatever hour of the day this runs.
        if (form.DeclaringType?.Name == "QuickLogSessionEndpoint")
            answers["StartTime"] = "00:00:00";
        return answers;
    }

    private static Guid? IdOf(string name, BusyGym gym) => name.ToLowerInvariant() switch
    {
        "gymid" or "querygymid" => gym.Id,
        "participant2" or "memberid" or "clientid" or "traineeid" or "userid" => gym.Member,
        "trainerid" or "coachid" => gym.Coach,
        "sessionid" => gym.SessionId,
        "ownerid" => gym.Owner,
        _ => null
    };

    private static string? AnswerTo(string question) => question.ToLowerInvariant() switch
    {
        "page" or "month" => "1",
        "pagesize" => "20",
        "year" => "2026",
        "from" or "startdate" or "date" or "weekstart" => "2026-12-01",
        "to" or "enddate" => "2026-12-31",
        "phone" => "%2B201001234567",
        _ => null
    };

    private static string Other(string part) =>
        part.Contains(":guid") ? "99999999-9999-9999-9999-999999999999" : part.Contains("type") ? "sessions" : part.Contains("scope") ? "all" : "before";
}
