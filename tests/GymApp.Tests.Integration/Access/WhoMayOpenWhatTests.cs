using System.Text.RegularExpressions;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Application.Tenancy;
using GymApp.Common.Infrastructure.Authentication;
using GymApp.Tests.Integration.HardTenancy;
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

    /// <summary>* = the answer names the member (their id or phone).</summary>
    [Fact]
    public Task Reading() => AgreedAsync("reading.txt", address => address.Method == "GET");

    /// <summary>With a form filled in about the member. What is said no to is one thing; who is let in is what counts.</summary>
    [Fact]
    public Task Changing() => AgreedAsync("changing.txt", address => address.Method != "GET");

    private async Task AgreedAsync(string name, Func<ServerAddress, bool> chosen)
    {
        var gym = await GymWithEverythingOnAsync();
        var people = PeopleAround(gym, await OpenGymAsync("Another Gym"));
        var lines = new List<string> { "address: " + string.Join(", ", people.Select(person => person.Name)) };
        foreach (var address in ServerAddress.AllOf(Factory.Services).Where(address => !LeftOut.IsMatch(address.ToString())).Where(chosen))
        {
            var answers = new List<string>();
            foreach (var person in people)
                answers.Add(await address.AskAsync(person.Client, gym));
            lines.Add($"{address}: {string.Join(' ', answers)}");
        }

        lines.Where(line => Regex.IsMatch(line, ": .*\\b5\\d\\d")).Should().BeEmpty("a wrong or empty question is answered, never a server error");
        Agreed(name, lines);
    }

    private static void Agreed(string name, IEnumerable<string> lines)
    {
        var answers = string.Join('\n', lines) + "\n";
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
        ("the member", In(gym.Gym, SignedIn.Member(gym.Member))),
        ("another member", In(gym.Gym, SignedIn.Member(gym.OtherMember))),
        ("their coach", In(gym.Gym, SignedIn.Coach(gym.Coach))),
        ("another coach", In(gym.Gym, SignedIn.Coach(gym.OtherCoach))),
        ("other gym: member", In(other, SignedIn.Member(Guid.NewGuid()))),
        ("other gym: coach", In(other, SignedIn.Coach(Guid.NewGuid()))),
        ("other gym: desk", In(other, SignedIn.Desk("Receptionist"))),
        ("other gym: owner", In(other, SignedIn.Owner(other.OwnerId))),
        ("the desk", In(gym.Gym, SignedIn.Desk("Receptionist"))),
        ("the manager", In(gym.Gym, SignedIn.Desk("Manager"))),
        ("the owner", In(gym.Gym, SignedIn.Owner(gym.Owner))),
        ("analyst", ClientFor(SignedIn.Platform("analyst"))),
        ("support", ClientFor(SignedIn.Platform("support"))),
        ("super admin", AdminClient()),
    ];

    /// <summary>Signed in to one gym; the owner has picked it, as both the site and the app make them do.</summary>
    private HttpClient In(GymRegistration gym, AccessTokenClaims person) =>
        ClientFor(person with { GymId = gym.GymId, SchemaPrefix = gym.SchemaPrefix });
}
